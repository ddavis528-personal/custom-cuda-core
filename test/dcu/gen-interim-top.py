#!/usr/bin/env python3
"""gen-interim-top.py: DI's interim ccv_dcu generator (OA 522 form, DI-270).

Writes rtl/dcu/ccv_dcu.sv and rtl/dcu/ccv_dcu.tp.txt from the connection
table test/dcu/interim_top_conn.py and the children's port lists, which it
reads from Verilator's JSON tree of each module at its default parameters
(the units' parameters: test/dcu/cg-units.json gives every unit params {}).

The top holds the children, wires between them, the block's clock gate and
CSR header as the stub has them, and nothing else: no logic in the parent
(docs/rtl-coding-style.md). Every child input the table marks "tp" becomes
a test port tp_<inst>_<port> of ccv_dcu, listed in ccv_dcu.tp.txt, which
only shrinks; while it lists any, the top is interim (tools/ccv_links.py,
interim_top) and out of rtl_tops and the block sums. Block outputs nothing
drives yet are tied low. Inside a concatenation, "tp:<n>" is an n-bit test
port tp_<inst>_<port>_<k> and "0:<n>" n zero bits. Once the pieces land,
edit the top by hand.

Usage: test/dcu/gen-interim-top.py [--ports DIR] [--conn FILE] [--check]
  --ports DIR  read <module>.txt ("name dir width" lines) from DIR instead
               of running Verilator
  --conn FILE  the connection table (default test/dcu/interim_top_conn.py)
  --check      exit 1 if the checked-in files differ from what it writes
"""
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# name: (module, count, the bank: a strap port tied to the instance index (MA 645 (c),
# IN-138), or an index parameter (upper case; rtl-coding-style.md, Per-instance
# constants, step 4; none since MA 649: nothing folds through a port, and every
# bank's module meets its stage unfolded))
INST = [
    ("cap", "dcu_cap", 4, None),
    ("btag", "dcu_btag", 8, "bank_cr00h"),
    ("bctl", "dcu_bctl", 8, "bank_cr00h"),
    ("bdat", "dcu_bdat", 8, None),
    ("bord", "dcu_bord", 8, "bank_cr00h"),
    ("bstd", "dcu_bstd", 8, "bank_cr00h"),
    ("bstm", "dcu_bstm", 8, None),
    ("mshr", "dcu_mshr", 8, "bank_cr00h"),
    ("park", "dcu_park", 8, None),
    ("fill", "dcu_fill", 1, None),
    ("fix", "dcu_fix", 1, None),
    ("rarb", "dcu_rarb", 1, None),
    ("rslot", "dcu_rslot", 4, None),
    ("wb", "dcu_wb", 1, None),
    ("prb", "dcu_prb", 1, None),
    ("mon", "dcu_mon", 1, None),
    ("wake", "dcu_wake", 1, None),
    ("cred", "dcu_cred", 1, None),
    ("pfcfg", "dcu_pfcfg", 1, None),
    ("pf_tin", "dcu_pf_tin", 1, None),
    ("pf_st", "dcu_pf_st", 1, None),
    ("pf_seq", "dcu_pf_seq", 1, None),
    ("pf_bq", "dcu_pf_bq", 1, None),
]
CNT = {n: c for n, _, c, _ in INST}

# The block's reset stage (AR 598: CCV_RST_LAT = 2): kept copies of one flop
# of rst_n, each feeding a group of children, which flop it again before any
# use (RST-1), so every endpoint leaves reset at cycle 2 (RST-2). Six copies,
# under the module's allowance of fewer than 8 ungated flops (CG): the banks
# by pairs (16 children each), the four caps and four slots, and the rest
# (the singles, the clock gate and the CSR header).
BANKED = ("btag", "bctl", "bdat", "bord", "bstd", "bstm", "mshr", "park")
RST_COPIES = ["b01", "b23", "b45", "b67", "cr", "co"]


def rst_copy(n, i):
    """The reset copy that child n's instance i takes."""
    if n in BANKED:
        return "%s_rst_r01h_n" % RST_COPIES[i // 2]
    if n in ("cap", "rslot"):
        return "cr_rst_r01h_n"
    return "co_rst_r01h_n"
CLK, RST = "dcu_core_clk", "rst_n"


# --- port lists -------------------------------------------------------------

def _width(addr, a):
    t = addr[a]
    ty = t["type"]
    if ty == "BASICDTYPE":
        r = t.get("range")
        if r:
            hi, lo = map(int, r.split(":"))
            return abs(hi - lo) + 1
        return {"logic": 1, "bit": 1, "int": 32, "integer": 32}.get(t.get("name"), 1)
    if ty in ("PACKARRAYDTYPE", "UNPACKARRAYDTYPE"):
        hi, lo = map(int, t["declRange"].strip("[]").split(":"))
        return (abs(hi - lo) + 1) * _width(addr, t["refDTypep"])
    if ty in ("REFDTYPE", "TYPEDEFDTYPE"):
        return _width(addr, t.get("refDTypep") or t.get("dtypep"))
    if ty in ("STRUCTDTYPE", "UNIONDTYPE"):
        w = [_width(addr, m["dtypep"]) for m in t["membersp"]]
        return sum(w) if ty == "STRUCTDTYPE" else max(w)
    if "width" in t:
        return t["width"]
    raise SystemExit("gen-interim-top: unknown dtype %s" % json.dumps(t)[:200])


def verilator_ports(mod):
    with tempfile.TemporaryDirectory() as md:
        cmd = ["verilator", "--json-only", "-Wno-fatal", "-Wno-lint", "-Wno-style",
               "--top-module", mod, "-Irtl/include", "-Irtl/generated",
               "-y", "rtl/common", "-y", "rtl/macro", "-y", "rtl/ctech/sim",
               "-y", "rtl/clk", "-y", "rtl/dcu",
               "rtl/generated/ccv_params_pkg.sv", "rtl/ccv_assert_pkg.sv",
               "rtl/dcu/%s.sv" % mod, "--Mdir", md]
        subprocess.run(cmd, cwd=ROOT, check=True, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL)
        tree = [f for f in os.listdir(md) if f.endswith(".tree.json")][0]
        d = json.load(open(os.path.join(md, tree)))
    addr = {}

    def idx(n):
        if isinstance(n, dict):
            if "addr" in n:
                addr[n["addr"]] = n
            for v in n.values():
                idx(v)
        elif isinstance(n, list):
            for v in n:
                idx(v)
    idx(d)
    for m in d["modulesp"]:
        if m.get("name") == mod or m.get("origName") == mod:
            return [(s["name"], s["direction"].lower(), _width(addr, s["dtypep"]))
                    for s in m["stmtsp"]
                    if s["type"] == "VAR" and s["direction"] in ("INPUT", "OUTPUT")]
    raise SystemExit("gen-interim-top: no module %s" % mod)


def load_ports(pdir):
    ports = {}
    for _, mod, _, _ in INST:
        if mod in ports:
            continue
        if pdir:
            ports[mod] = [(n, d, int(w)) for n, d, w in
                          (l.split() for l in open(os.path.join(pdir, mod + ".txt")) if l.strip())]
        else:
            ports[mod] = verilator_ports(mod)
    return ports


STAGE = re.compile(r"_([a-z]{2})(\d{2})h$")


# --- expressions ------------------------------------------------------------

class Gen:
    def __init__(self, ports, conn):
        self.ports = ports
        self.conn = conn
        self.out = {}      # (inst, port) -> width, for every child output
        self.inp = {}
        for n, mod, _, _ in INST:
            for p, d, w in ports[mod]:
                (self.out if d == "output" else self.inp)[(n, p)] = w
        self.used = set()  # (inst, i, port) outputs read
        self.tps = []      # (name, width)
        self.errs = []
        self.off = {}      # inst -> stage offset of its frame in ccv_dcu's
        self.edges = set() # (source inst, port, sink inst, port)
        self.sink = None

    def tag(self, inst, port):
        """A child port's name with its tag moved by the child's frame
        offset, so the tag reads in ccv_dcu's own frame (CCV-L23)."""
        m = STAGE.search(port)
        if m and self.off.get(inst):
            port = port[:m.start()] + "_%s%02dh" % (m.group(1), int(m.group(2)) + self.off[inst])
        return port

    def net(self, inst, i, port):
        """The parent's net for a child output, tagged in ccv_dcu's frame."""
        return "%s%s_%s" % (inst, "" if CNT[inst] == 1 else i, self.tag(inst, port))

    def oref(self, inst, i, port):
        if (inst, port) not in self.out:
            self.errs.append("no output %s.%s" % (inst, port))
            return "'0", None
        self.used.add((inst, i, port))
        if self.sink:
            self.edges.add((inst, port) + self.sink)
        return self.net(inst, i, port), self.out[(inst, port)]

    def resolve(self, e, sink, i, w, what):
        """Verilog for expression e feeding sink instance index i (width w,
        None if unknown); returns (text, width or None)."""
        e = e.strip()
        if e == "0":
            return "'0", w
        mm = re.fullmatch(r"(tp|0):(\d+)", e)
        if mm:      # a sized test port or zero, for a part of a concatenation
            n = int(mm.group(2))
            if mm.group(1) == "0":
                return "%d'b0" % n, n
            tn = "%s_%d" % (self.tpname, self.tpk)
            self.tpk += 1
            self.tps.append((tn, n))
            return tn, n
        if e.startswith("top:"):
            # {k} is the sink's copy of a fanout_copies field, j = i + 1 (one
            # a bank), {h} the copy of a 2-copy field, j = i // 4 + 1 (banks
            # 0-3, 4-7; mshr 0-3, 4-7) (schema fanout_copies_why, DI-294).
            return (e[4:].replace("{i}", str(i)).replace("{k}", str(i + 1))
                    .replace("{h}", str(i // 4 + 1))), None
        for pre, var, n in (("cats:", "{s}", 4), ("catb:", "{b}", 8)):
            if e.startswith(pre):
                parts = [self.resolve(e[len(pre):].replace(var, str(k)), sink, i, None, what)
                         for k in reversed(range(n))]
                return self._cat(parts)
        if e.startswith("cat:["):
            body = e[5:-1]
            items, depth, cur = [], 0, ""
            for ch in body:
                if ch == "," and depth == 0:
                    items.append(cur)
                    cur = ""
                    continue
                depth += ch in "[({"
                depth -= ch in "])}"
                cur += ch
            items.append(cur)
            return self._cat([self.resolve(x, sink, i, None, what) for x in items])
        m = re.fullmatch(r"(\w+)(?:\[(\d+)\])?\.(\w+)(\[[^\]]+\])?", e.replace("{i}", str(i)))
        if not m:
            self.errs.append("%s: cannot parse %r" % (what, e))
            return "'0", w
        src, sidx, port, sl = m.groups()
        if src not in CNT:
            self.errs.append("%s: no instance %s" % (what, src))
            return "'0", w
        ns, nd = CNT[src], (CNT[sink] if sink else 1)
        if sidx is not None:
            t, sw = self.oref(src, int(sidx), port)
        elif ns == 1:
            t, sw = self.oref(src, 0, port)
        elif ns == nd:
            t, sw = self.oref(src, i, port)
        else:   # every source instance, concatenated
            t, sw = self._cat([self.oref(src, k, port) for k in reversed(range(ns))])
        if sl:
            if t.startswith("{"):
                self.errs.append("%s: a slice of every instance of %s" % (what, src))
            inner = sl[1:-1]
            mm = re.fullmatch(r"(.+)\+:\s*(\d+)", inner)
            if mm:
                t, sw = "%s[%d +: %s]" % (t, eval(mm.group(1), {}), mm.group(2)), int(mm.group(2))
            elif re.fullmatch(r"(\d+):(\d+)", inner):
                hi, lo = map(int, inner.split(":"))
                t, sw = "%s[%s]" % (t, inner), hi - lo + 1
            else:
                t, sw = "%s[%d]" % (t, eval(inner, {})), 1
            if w is not None and sw != w:
                self.errs.append("%s: width %d from %r, wants %d" % (what, sw, e, w))
            return t, sw
        if w is not None and sw is not None and sw != w:
            if ns == 1 and nd > 1 and sw == nd * w:   # this sink's slice
                return "%s[%d +: %d]" % (t, i * w, w), w
            self.errs.append("%s: width %d from %r, wants %d" % (what, sw, e, w))
        return t, sw

    @staticmethod
    def _cat(parts):
        ws = [w for _, w in parts]
        return "{%s}" % ", ".join(t for t, _ in parts), (None if None in ws else sum(ws))


# --- emit -------------------------------------------------------------------

HEADER = """\
// ccv_dcu: the DCU block top, interim (DI-270; the OA 522 / OA 520 B form).
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, "MA's Phase 2": the module partition, slice 1, and
//       slice 2 parts 1-4) and docs/dcu-impl.md phase 2d; each child cites
//       its own rows.
// Every built child at its unit's parameters, wires between them, the
// block's reset stage (AR 598) and nothing else, and a test port tp_<child>_<port> for every child input no child
// drives yet; ccv_dcu.tp.txt lists them and only shrinks. While it lists
// any, this top is interim: not an RTL top (tools/ccv_links.py) and out of
// the block sums. Block outputs nothing drives yet are tied low. The clock
// gate and CSR header are the stub's, held open. dcu_cru_cfg_rsp_wake is
// one of the tied outputs: with the gate held open nothing needs waking, and
// it must be driven (dcu_wake) before the gate may close (MA 636 (4)).
// Generated by test/dcu/gen-interim-top.py from test/dcu/interim_top_conn.py;
// edit it by hand once the pieces land.
`include "ccv_interfaces.svh"
`include "ccv_csr_pkg.sv"
"""

CG_CSR = """\
  // ---- The block's reset stage (AR 598: CCV_RST_LAT = 2) -----------------
  // One flop of rst_n ahead of every child, which flops it again before any
  // use (RST-1), so reset reaches every endpoint at cycle 2 (RST-2). Six kept
  // copies, each a group of children: banks 0-1, 2-3, 4-5 and 6-7; the caps
  // and slots; the rest, the clock gate and CSR header among them. On
  // core_clk, the ungated clock, so the stage runs whatever the gate does.
  // Not gated: the module's allowance.
  (* keep *) logic b01_rst_r01h_n;   // banks 0 and 1
  (* keep *) logic b23_rst_r01h_n;   // banks 2 and 3
  (* keep *) logic b45_rst_r01h_n;   // banks 4 and 5
  (* keep *) logic b67_rst_r01h_n;   // banks 6 and 7
  (* keep *) logic cr_rst_r01h_n;    // cap 0-3, rslot 0-3
  (* keep *) logic co_rst_r01h_n;    // the singles, the gate, the CSR header
  always_ff @(posedge core_clk) begin
    b01_rst_r01h_n <= rst_n;
    b23_rst_r01h_n <= rst_n;
    b45_rst_r01h_n <= rst_n;
    b67_rst_r01h_n <= rst_n;
    cr_rst_r01h_n  <= rst_n;
    co_rst_r01h_n  <= rst_n;
  end

  // The block's clock gate, tied open as in the stub until the block has
  // its idle logic (quiesced, stalled, wake).
  localparam int CG_HW = ccv_prov_pkg::CCV_CG_HYST_W;
  logic dcu_core_clk, cg_gated_cc02h;
  ccv_common_clk u_cg (
    .clk         (core_clk),
    .rst_n       (co_rst_r01h_n),
    .quiesced    (1'b1),
    .stalled     (1'b0),
    .hyst_quiesce(CG_HW'(ccv_prov_pkg::CCV_CG_HYST_QUIESCE)),
    .hyst_stall  (CG_HW'(ccv_prov_pkg::CCV_CG_HYST_STALL)),
    .wake        (1'b0),
    .cg_override (1'b1),
    .te          (1'b0),
    .gclk        (dcu_core_clk),
    .gated       (cg_gated_cc02h)
  );
`ifdef CCV_CHECK
  assign clk_gated = cg_gated_cc02h;
`endif
  // The CSR header: words 0-3 of the slot, the rest an err (OWN = 0).
  localparam int HDR_HW = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_QUIESCE_W;
  logic hdr_own_v_cc02h, hdr_cg_ovr_cc01h;
  logic [ccv_prelim_pkg::CCV_L_W_CSR_WORD+ccv_params_pkg::CCV_W_CSR:0] hdr_own_req_cc02h;
  logic [HDR_HW-1:0] hdr_hyst_q_cc01h, hdr_hyst_s_cc01h;
  ccv_common_csr_hdr #(
    .BLK_TYPE(ccv_csr_pkg::CSR_TYPE_DCU),
    .INST    (0),
    .CG_LIVE (1'b1),
    .OWN     (1'b0)
  ) u_csr_hdr (
    .clk         (dcu_core_clk),
    .rst_n       (co_rst_r01h_n),
    .csr_valid   (csr_valid),
    .csr_req     (csr_req),
    .csr_rsp     (csr_rsp),
    .csr_credit  (csr_credit),
    .own_v       (hdr_own_v_cc02h),
    .own_req     (hdr_own_req_cc02h),
    .own_done    (1'b0),
    .own_rdata   ('0),
    .own_err     (1'b0),
    .idle        (1'b1),
    .cg_override (hdr_cg_ovr_cc01h),
    .hyst_quiesce(hdr_hyst_q_cc01h),
    .hyst_stall  (hdr_hyst_s_cc01h)
  );
"""


def block_outputs():
    """The block's outputs from the generated port list, with their ifdef."""
    outs, guard = [], None
    for l in open(os.path.join(ROOT, "rtl/top/ports/ccv_dcu_ports.svh")):
        s = l.strip()
        if s.startswith("`ifdef"):
            guard = s.split()[1]
        elif s.startswith("`endif"):
            guard = None
        m = re.match(r"output\s+\S+(?:\s+\[[^\]]+\])?\s+(\w+)", s)
        if m:
            outs.append((m.group(1), guard))
    return outs


def offsets(edges):
    """Each instance's frame offset: the least that puts every connection's
    source tag at or before its sink's (longest path from 0). A connection
    left behind is a cycle, a cross-module loop: (offsets, those edges)."""
    off, n = {}, len(INST) + 1
    for _ in range(n):
        ch = False
        for si, sp, di, dp in sorted(edges):
            a, b = STAGE.search(sp), STAGE.search(dp)
            if not a or not b:
                continue
            need = off.get(si, 0) + int(a.group(2)) - int(b.group(2))
            if need > off.get(di, 0):
                off[di], ch = need, True
        if not ch:
            return off, []
    return off, [e for e in sorted(edges) if STAGE.search(e[1]) and STAGE.search(e[3]) and
                 off.get(e[0], 0) + int(STAGE.search(e[1]).group(2)) >
                 off.get(e[2], 0) + int(STAGE.search(e[3]).group(2))]


def generate(ports, conn_mod, off=None):
    g = Gen(ports, conn_mod.CONN)
    g.off = getattr(conn_mod, "FRAME", {}) if off is None else off
    conn = conn_mod.CONN
    body = []
    for n, mod, c, par in INST:
        for i in range(c):
            pp = "#(.%s(%d)) " % (par, i) if par and par.isupper() else ""
            body.append("  %s %su_%s%s (" % (mod, pp, n, "" if c == 1 else i))
            lines = []
            for p, d, w in ports[mod]:
                if p == CLK:
                    lines.append("    .%s(dcu_core_clk)" % p)
                elif p == RST:
                    lines.append("    .%s(%s)" % (p, rst_copy(n, i)))
                elif p == par:
                    lines.append("    .%s(%d'd%d)" % (p, w, i))
                elif d == "output":
                    lines.append(("    .%s(%s)" % (p, g.net(n, i, p)), (n, i, p)))
                else:
                    key = "%s.%s" % (n, p)
                    if key not in conn:
                        g.errs.append("no entry for input %s" % key)
                        e = "tp"
                    else:
                        e = conn[key][0]
                    tn = "tp_%s%s_%s" % (n, "" if c == 1 else i, g.tag(n, p))
                    if e == "tp":
                        g.tps.append((tn, w))
                        t = tn
                    else:
                        g.tpname, g.tpk, g.sink = tn, 0, (n, p)
                        t, rw = g.resolve(e, n, i, w, key)
                        if rw is not None and rw != w:
                            g.errs.append("%s: width %d from %r, wants %d" % (key, rw, e, w))
                        g.sink = None
                    lines.append("    .%s(%s)" % (p, t))
            body.append(lines)
            body.append("  );")
    for k in conn:
        n, _, p = k.partition(".")
        if (n, p) not in g.inp:
            g.errs.append("table names %s, not a child input" % k)
    assigns = []
    for o, guard in block_outputs():
        if o in ("csr_rsp", "csr_credit", "clk_gated"):
            continue
        e = conn_mod.OUT.get(o, ("0", ""))[0]
        t, _ = g.resolve(e, None, 0, None, o)
        a = "  assign %s = %s;" % (o, t)
        assigns.append(a if not guard else "`ifdef %s\n%s\n`endif" % (guard, a))
    for k in conn_mod.OUT:
        if k not in [o for o, _ in block_outputs()]:
            g.errs.append("OUT names %s, not a block output" % k)
    # Wires: every child output read; the rest are left open.
    wires, inst_txt = [], []
    for n, mod, c, _ in INST:
        for i in range(c):
            for p, d, w in ports[mod]:
                if d == "output" and (n, i, p) in g.used:
                    wires.append("  logic [%d:0] %s;" % (w - 1, g.net(n, i, p)))
    for b in body:
        if isinstance(b, list):
            txt = []
            for x in b:
                if isinstance(x, tuple):
                    s, key = x
                    if key not in g.used:
                        s = s.split("(")[0] + "()"
                    txt.append(s)
                else:
                    txt.append(x)
            inst_txt.append(",\n".join(txt))
        else:
            inst_txt.append(b)
    sv = [HEADER, "module ccv_dcu (", "`include \"ccv_dcu_ports.svh\""]
    sv += ["  ,input  logic [%d:0] %s" % (w - 1, t) for t, w in g.tps]
    sv += [");", CG_CSR, "  // Child outputs read by another child or a block output."]
    sv += wires + [""] + inst_txt + [""] + assigns + ["endmodule", ""]
    tp = ["# ccv_dcu's test ports (DI-270): child inputs no child drives yet.",
          "# Only shrinks; empty, ccv_dcu is the block's RTL top."]
    tp += [t for t, _ in g.tps] + [""]
    return "\n".join(sv), "\n".join(tp), g


def main():
    args = sys.argv[1:]
    pdir = args[args.index("--ports") + 1] if "--ports" in args else None
    cpath = (args[args.index("--conn") + 1] if "--conn" in args
             else os.path.join(ROOT, "test/dcu/interim_top_conn.py"))
    spec = importlib.util.spec_from_file_location("interim_top_conn", cpath)
    conn_mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(conn_mod)
    sv, tp, g = generate(load_ports(pdir), conn_mod)
    if g.errs:
        for e in g.errs:
            print("gen-interim-top: " + e)
        sys.exit(1)
    files = {"rtl/dcu/ccv_dcu.sv": sv, "rtl/dcu/ccv_dcu.tp.txt": tp}
    if "--check" in args:
        bad = [f for f, t in files.items()
               if not os.path.exists(os.path.join(ROOT, f)) or open(os.path.join(ROOT, f)).read() != t]
        for f in bad:
            print("gen-interim-top: %s is stale" % f)
        sys.exit(1 if bad else 0)
    for f, t in files.items():
        open(os.path.join(ROOT, f), "w").write(t)
    print("gen-interim-top: %d instances, %d test ports" %
          (sum(c for _, _, c, _ in INST), len(g.tps)))


if __name__ == "__main__":
    main()
