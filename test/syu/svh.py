#!/usr/bin/env python3
"""SYU's RTL in the SV top (CCV_SYU_RTL; TI-958): the build-time half of
test/syu/ccv_syu_svh.sv, written from the port list so nothing of it is
checked in, and the run's compare. PCA's (test/pca/svh.py) is the pattern.

    svh.py prep --out DIR [--shim]
        DIR/ccv_syu_rtl.sv       SYU's block top (rtl/syu/ccv_syu.sv, or the
                                 copy staged in test/syu/top/ until TI's swap)
                                 as module ccv_syu_rtl, so the wrapper can
                                 take the name the top instantiates (ccv_syu)
        DIR/ccv_syu_svh_gen.svh  the wrapper's generated body: the RTL's
                                 instance, the shadow's outputs and its
                                 instance, the per-cycle writer
        DIR/ccv_syu_svh_ports.svh  the wrapper's BIST ports: gen-top's
                                 ccv_syu_bist_ports.svh where params/bist.json
                                 lists SYU's, else none, and the body ties
                                 the RTL's BIST, repair and DFT inputs to 0
                                 (the stand-in test/syu/top/ccv_syu_bist_ports.svh,
                                 copied into DIR for the RTL's include)
        DIR/syu_dpi.sv           --shim only: a local stand-in for gen-top's
                                 shadow shim (rtl/top/dpi/ccv_syu.sv renamed,
                                 registering as its parent), until TI's lands
      and prints the sources in compile order, one a line, ccv_csr_pkg first,
      then "-I<DIR>": in place of rtl/top/dpi/ccv_syu.sv in the SV top's list.

    svh.py compare BASE [--control msg]
        BASE.vcd (the inputs and the shadow's outputs, as ccv-skel's
        --port-dump writes them) against BASE.obs (the RTL's outputs), every
        cycle, under the care masks below, then one line,
        "syu=rtl divergences=N". Exit 0 only for N = 0.

The care masks, as the RCU lock-step's (test/rcu/lockstep.py care_masks):
a payload's lead fields in its valid cycle and the rest in the cycle after;
kill_ack_epoch while the model's kill_ack is high; a wake
output only one way, the RTL's high wherever the model's is (the dump's
wake is the latest legal one, earlier is legal); a receiving end's credit
against the model's a cycle later (the RTL drives it as logic into the
wrapper's boundary flop, the shadow registers its own: ccv_common_rpt's
boundary flop); every other output always.
Not compared: csr_* (in this top the shim's common ports sit inactive and the
model has no CSR file; SYU's CSR slot is ccv_common_csr_hdr's, held by its
own unit and bench), and the `ifdef ports (clk_gated, the trace ids).

The shadow is the C++ SYU the host's CCV_SYU_IMPL selects: run it as model
(test/syu/run-svh.sh does), since the stub is not cycle-exact to the RTL.

Control msg: the first compared payload bit of the model's record flipped;
the compare must diverge.
"""
import argparse
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RTL = os.path.join(ROOT, "rtl/syu")
STAGED = os.path.join(ROOT, "test/syu/top")
PORTS = os.path.join(ROOT, "rtl/top/ports/ccv_syu_ports.svh")
BIST = os.path.join(ROOT, "rtl/top/ports/ccv_syu_bist_ports.svh")
BIST_STANDIN = os.path.join(STAGED, "ccv_syu_bist_ports.svh")
SCOPE = "u_syu"
CLOCK = "core_clk"
# The RTL's outputs the wrapper redirects before the top's nets: the trace
# ids (the shadow's go out) and, for the flip control, syu_ooe_rel_payload.
FLIP_PORT = "syu_ooe_rel_payload"


def top_src():
    """SYU's block top: rtl/syu/ccv_syu.sv once TI's swap lands, else the
    copy staged in test/syu/top/."""
    p = os.path.join(RTL, "ccv_syu.sv")
    return p if os.path.exists(p) else os.path.join(STAGED, "ccv_syu.sv")


def bist_ports():
    """[(type, name)]: the RTL's BIST, repair and DFT inputs while the top
    carries none (gen-top writes no ccv_syu_bist_ports.svh). The wrapper
    ties them to 0, as ccv_syu_w will. Empty once the top carries them."""
    if os.path.exists(BIST) or not os.path.exists(BIST_STANDIN):
        return []
    out = []
    for line in open(BIST_STANDIN):
        m = re.match(r"\s*,\s*input\s+(.*?)\s*(\w+)\s*$", line)
        if m:
            out.append((m.group(1), m.group(2)))
    return out


def ports():
    """[(dir, type, name, guard)] in declaration order; guard is the `ifdef
    macro a port sits under, or None."""
    out, guard = [], None
    for line in open(PORTS):
        s = line.strip()
        m = re.match(r"`ifdef\s+(\w+)", s)
        if m:
            guard = m.group(1)
            continue
        if s.startswith("`endif"):
            guard = None
            continue
        m = re.match(r",?\s*(input|output)\s+(.*?)\s*(\w+)\s*,?\s*$", s)
        if m:
            out.append((m.group(1), m.group(2), m.group(3), guard))
    return out


def gen_body():
    ps = ports()
    plain = [p for p in ps if p[3] is None]
    outs = [p for p in ps if p[0] == "output"]
    s = ["// Generated by test/syu/svh.py from rtl/top/ports/ccv_syu_ports.svh: the",
         "// body of test/syu/ccv_syu_svh.sv. Not checked in; rebuilt with the top.", ""]

    def guarded(g, lines):
        if g:
            s.append("`ifdef %s" % g)
        s.extend(lines)
        if g:
            s.append("`endif")

    # ---- the RTL ------------------------------------------------------------
    # It drives every output but the trace ids. The RTL carries none (its
    # _tid outputs are 0: ccv_syu.sv), and the host's checks look a
    # message's oracle record up by its id, so the top's _tid nets take the
    # shadow's: trace-only sideband, never a decision. syu_ooe_rel_payload
    # passes through the flip control's XOR (0 but under +ccv_syu_svh_flip).
    # The BIST, repair and DFT inputs, while the top carries none, are tied
    # to 0 here, as ccv_syu_w ties them once it does.
    redir = [p for p in outs if p[2].endswith("_tid")] + [p for p in outs if p[2] == FLIP_PORT]
    s.append("  // The RTL's redirected outputs: its trace ids (all 0) go nowhere.")
    for d, t, n, g in redir:
        guarded(g, ["  %s rtl_%s;" % (t, n)])
    for t, n in bist_ports():
        s.append("  %s %s;" % (t, n))
        s.append("  assign %s = '0;" % n)
    s.append("  ccv_syu_rtl u_rtl (.*")
    for d, t, n, g in redir:
        guarded(g, ["    , .%s(rtl_%s)" % (n, n)])
    s.append("  );")
    for d, t, n, g in redir:
        if n == FLIP_PORT:
            continue
        guarded(g, ["  assign %s = sh_%s;" % (n, n)])
    s.append("  // Control +ccv_syu_svh_flip: bit 0 of every release to OOE, on the")
    s.append("  // top's net only (the record keeps the RTL's own value). The KERNEL")
    s.append("  // compare must then fail: the machine runs on the RTL.")
    s.append("  bit sv_flip;")
    s.append("  initial sv_flip = $test$plusargs(\"ccv_syu_svh_flip\");")
    s.append("  assign %s = %s'({$bits(rtl_%s)}'(rtl_%s) ^ {$bits(rtl_%s)}'(sv_flip));"
             % (FLIP_PORT, next(t for d, t, n, g in outs if n == FLIP_PORT), FLIP_PORT, FLIP_PORT, FLIP_PORT))
    s.append("")
    # ---- the shadow --------------------------------------------------------
    s.append("  // The shadow's outputs: compared, never driven onto the top's nets.")
    for d, t, n, g in outs:
        guarded(g, ["  %s sh_%s;" % (t, n)])
    s.append("  syu_dpi u_shadow (")
    first = True
    for d, t, n, g in ps:
        conn = "%s.%s(%s)" % ("" if first else ", ", n, ("sh_" + n) if d == "output" else n)
        first = False
        guarded(g, ["    " + conn])
    s.append("  );")
    s.append("")
    # ---- the per-cycle writer ----------------------------------------------
    # BASE.vcd: every port outside an `ifdef, inputs as they arrive and
    # outputs as the shadow drives them, under scope u_syu, the form
    # ccv-skel's --port-dump writes. BASE.obs: the RTL's outputs one line a
    # cycle, sorted by name, the first at bit 0.
    ids = {n: "p%d" % i for i, (d, t, n, g) in enumerate(plain)}
    rn = {n for d, t, n, g in redir}
    s.append("  int sv_fv = 0, sv_fo = 0, sv_t = 0;")
    s.append("  string sv_base;")
    for d, t, n, g in plain:
        if n != CLOCK:
            s.append("  %s sv_q_%s;" % (t, n))
    s.append("  initial if ($value$plusargs(\"ccv_syu_svh=%s\", sv_base)) begin")
    s.append("    sv_fv = $fopen({sv_base, \".vcd\"}, \"w\");")
    s.append("    sv_fo = $fopen({sv_base, \".obs\"}, \"w\");")
    s.append("    $fdisplay(sv_fv, \"$timescale 1ns $end\");")
    s.append("    $fdisplay(sv_fv, \"$scope module %s $end\");" % SCOPE)
    for d, t, n, g in plain:
        s.append("    $fdisplay(sv_fv, \"$var wire %%0d %s %s $end\", $bits(%s));" % (ids[n], n, n))
    s.append("    $fdisplay(sv_fv, \"$upscope $end\");")
    s.append("    $fdisplay(sv_fv, \"$enddefinitions $end\");")
    s.append("  end")
    souts = sorted(n for d, t, n, g in plain if d == "output")
    s.append("  // The cycle's values, sampled at its rising edge before it updates")
    s.append("  // anything: what a register would take.")
    s.append("  always @(posedge core_clk) if (sv_fv != 0) begin")
    s.append("    $fdisplay(sv_fv, \"#%0d\", 2 * sv_t);")
    for d, t, n, g in plain:
        if n == CLOCK:
            continue
        v = ("sh_" + n) if d == "output" else n
        s.append("    if (sv_t == 0 || %s !== sv_q_%s) begin $fdisplay(sv_fv, \"b%%b %s\", %s); sv_q_%s = %s; end"
                 % (v, n, ids[n], v, n, v))
    s.append("    $fdisplay(sv_fv, \"0%s\");" % ids[CLOCK])
    s.append("    $fdisplay(sv_fv, \"#%0d\", 2 * sv_t + 1);")
    s.append("    $fdisplay(sv_fv, \"1%s\");" % ids[CLOCK])
    s.append("    $fdisplay(sv_fo, \"%%h\", {%s});"
             % ", ".join(("rtl_" + n) if n in rn else n for n in reversed(souts)))
    s.append("    sv_t = sv_t + 1;")
    s.append("  end")
    s.append("  final if (sv_fv != 0) begin")
    s.append("    $fclose(sv_fv);")
    s.append("    $fclose(sv_fo);")
    s.append("  end")
    return "\n".join(s) + "\n"


def prep(a):
    out = os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)
    top = top_src()
    src = open(top).read()
    n = len(re.findall(r"^module ccv_syu\b", src, re.M))
    if n != 1:
        sys.exit("svh.py: %s has %d 'module ccv_syu' headers, not 1" % (os.path.relpath(top, ROOT), n))
    rtl = re.sub(r"^module ccv_syu\b", "module ccv_syu_rtl", src, flags=re.M)

    def put(name, text):
        p = os.path.join(out, name)
        if not os.path.exists(p) or open(p).read() != text:
            open(p, "w").write(text)
        return p

    put("ccv_syu_rtl.sv", "// Generated by test/syu/svh.py: %s as ccv_syu_rtl.\n"
        % os.path.relpath(top, ROOT) + rtl)
    put("ccv_syu_svh_gen.svh", gen_body())
    # The wrapper's port list carries the BIST ports only where the top does;
    # until then the RTL's include finds the stand-in, copied here.
    have = os.path.exists(BIST)
    put("ccv_syu_svh_ports.svh", "// Generated by test/syu/svh.py: the wrapper's BIST ports.\n"
        + ("  `include \"ccv_syu_bist_ports.svh\"\n" if have else ""))
    if not have and os.path.exists(BIST_STANDIN):
        put("ccv_syu_bist_ports.svh", open(BIST_STANDIN).read())
    # The CSR package, which the top's list does not carry; then the common
    # and macro modules SYU's RTL instantiates (ccv_common_clk and the ctech
    # ICG are already in the top's list), then SYU's own.
    files = [os.path.join(ROOT, "rtl/generated/ccv_csr_pkg.sv")]
    files += [os.path.join(ROOT, "rtl/common", "ccv_common_%s.sv" % m)
              for m in ("array_scan", "cr_cnt", "cr_dst", "cr_nxt", "csr_hdr")]
    files += [os.path.join(ROOT, "rtl/clk/ccv_common_array_cg.sv"),
              os.path.join(ROOT, "rtl/macro/ccv_common_rf_1r1w.sv")]
    files += sorted(os.path.join(RTL, f) for f in os.listdir(RTL)
                    if f.endswith(".sv") and f != "ccv_syu.sv")
    files += [os.path.join(out, "ccv_syu_rtl.sv"), os.path.join(HERE, "ccv_syu_svh.sv")]
    if a.shim:
        shim = open(os.path.join(ROOT, "rtl/top/dpi/ccv_syu.sv")).read()
        shim = re.sub(r"^module ccv_syu\b", "module syu_dpi", shim, flags=re.M)
        # Register as the wrapper: the host binds a shim to its block by the
        # last name of its path (sim/skel/dpi_host.cpp, ccv_dpi_register).
        reg = 'ccv_dpi_register($sformatf("%m"))'
        if reg not in shim or "  int h;\n" not in shim:
            sys.exit("svh.py --shim: rtl/top/dpi/ccv_syu.sv no longer registers as %s" % reg)
        shim = shim.replace(reg, 'ccv_dpi_register(svh_parent($sformatf("%m")))')
        shim = shim.replace("  int h;\n", "  int h;\n  function automatic string svh_parent(input string p);\n"
                            "    for (int i = p.len() - 1; i >= 0; i--) if (p[i] == \".\") return p.substr(0, i - 1);\n"
                            "    return p;\n  endfunction\n", 1)
        files.append(put("syu_dpi.sv", "// Generated by test/syu/svh.py --shim: a local stand-in for "
                         "gen-top's syu_dpi.\n" + shim))
    for f in files:
        print(f)
    print("-I" + out)


# ---- the compare -------------------------------------------------------------

def port_dirs():
    """name -> 'input'/'output' for the ports outside `ifdef."""
    return {n: d for d, t, n, g in ports() if g is None}


def read_dump(path, names):
    """(widths, samples): each port's value just before every rising edge."""
    ids, widths = {}, {}
    stack, snaps, cur, start = [], [], {}, None
    header = True
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            if header:
                if line.startswith("$scope"):
                    stack.append(line.split()[2])
                elif line.startswith("$upscope"):
                    stack.pop()
                elif line.startswith("$var"):
                    p = line.split()
                    if stack and stack[-1] == SCOPE and (p[4] in names or p[4] == CLOCK):
                        ids.setdefault(p[3], []).append(p[4])
                        widths[p[4]] = int(p[2])
                elif line.startswith("$enddefinitions"):
                    header = False
                continue
            c = line[0]
            if c == "#":
                start = dict(cur)
                continue
            if c == "$":
                continue
            if c in "bB":
                val, vid = line[1:].split()
            elif c in "01xXzZ":
                val, vid = c, line[1:]
            else:
                continue
            v = int(re.sub(r"[xXzZ]", "0", val), 2)
            for n in ids.get(vid, ()):
                if n == CLOCK and v == 1 and cur.get(CLOCK, 0) == 0 and start is not None:
                    snaps.append(start)
                cur[n] = v
    return widths, snaps


def chan_fields():
    """channel (ccv_ dropped) -> [(field, lsb, width, lead)], from the
    skeleton's generated layout (sim/generated/ccv_skel_wiring.h)."""
    out, cur = {}, None
    for line in open(os.path.join(ROOT, "sim/generated/ccv_skel_wiring.h")):
        m = re.match(r"inline constexpr FieldDesc kF_ccv_(\w+)\[\]", line)
        if m:
            cur = out.setdefault(m.group(1), [])
            continue
        m = re.match(r'\s*\{"(\w+)", (\d+), (\d+), (true|false)', line)
        if m and cur is not None:
            cur.append((m.group(1), int(m.group(2)), int(m.group(3)), m.group(4) == "true"))
        elif line.startswith("};"):
            cur = None
    return out


def pack(snap, names, widths):
    v, off = 0, 0
    for n in names:
        v |= (snap.get(n, 0) & ((1 << widths[n]) - 1)) << off
        off += widths[n]
    return v


def care_masks(outs, widths, chans, snaps):
    layout, off = [], 0
    for n in outs:
        w = widths[n]
        full = (1 << w) - 1
        if n.endswith("_payload"):
            lm = 0
            for _, lsb, fw, lead in chans.get(n[:-len("_payload")], ()):
                if lead:
                    lm |= ((1 << fw) - 1) << lsb
            layout.append((off, n[:-len("_payload")] + "_valid", lm & full, full & ~lm, False))
        elif n == "kill_ack_epoch":
            layout.append((off, "kill_ack", full, 0, True))
        else:
            layout.append((off, None, full, 0, False))
        off += w
    out, prev = [], {}
    for s in snaps:
        m = 0
        for o, v, now, nxt, level in layout:
            if v is None:
                m |= now << o
            elif level:
                if s.get(v):
                    m |= now << o
            else:
                if s.get(v):
                    m |= now << o
                if prev.get(v):
                    m |= nxt << o
        out.append(m)
        prev = s
    return out


def fields_diff(port, a, b, chans):
    diffs = []
    for name, lsb, w, _ in chans.get(port[:-len("_payload")], ()):
        fa, fb = (a >> lsb) & ((1 << w) - 1), (b >> lsb) & ((1 << w) - 1)
        if fa != fb:
            if w > 64:
                x = fa ^ fb
                lo = (x & -x).bit_length() - 1
                diffs.append("%s differs in %d bits, first at bit %d (rtl %d model %d)"
                             % (name, bin(x).count("1"), lo, (fa >> lo) & 1, (fb >> lo) & 1))
            else:
                diffs.append("%s rtl %x model %x" % (name, fa, fb))
    return "; ".join(diffs)


def compare(a):
    base = a.base[:-4] if a.base.endswith(".vcd") else a.base
    dirs = port_dirs()
    keep = {n for n in dirs if not n.startswith("csr_")}
    chans = chan_fields()
    widths, snaps = read_dump(base + ".vcd", set(dirs))
    missing = sorted(n for n in dirs if n not in widths)
    if missing:
        sys.exit("svh.py compare: %s.vcd lacks %s" % (base, ", ".join(missing[:8])))
    # The record packs every plain output, csr_* included; the compare drops them.
    allouts = sorted(n for n, k in dirs.items() if k == "output")
    outs = [n for n in allouts if n in keep]
    obs_raw = [int(l, 16) for l in open(base + ".obs") if l.strip()]
    # Re-pack the RTL's record without csr_*.
    obs = []
    for v in obs_raw:
        snap, off = {}, 0
        for n in allouts:
            snap[n] = (v >> off) & ((1 << widths[n]) - 1)
            off += widths[n]
        obs.append(pack(snap, outs, widths))
    # SYU's receiving ends' credits (ooe_syu_bar, rau_syu_alloc): the RTL
    # drives each as logic into the wrapper's boundary flop, never a register
    # of its own (rtl/phys/ccv_common_rpt.sv, the boundary flop; AR 285/287),
    # while the shadow, a DPI host, registers its credit, a stage more each
    # way (docs/physical.md): the RTL's credit at t is the model's at t + 1.
    crs = [n for n in outs if n.endswith("_credit")]
    snaps = [dict(s, **{n: (snaps[t + 1].get(n, 0) if t + 1 < len(snaps) else 0) for n in crs})
             for t, s in enumerate(snaps)]
    care = care_masks(outs, widths, chans, snaps)
    wmask = pack({n: -1 for n in outs if n.endswith("_wake")}, outs, widths)
    want = [pack(s, outs, widths) for s in snaps]
    if a.control == "msg":
        pm = pack({n: -1 for n in outs if n.endswith("_payload")}, outs, widths)
        t = next((t for t, c in enumerate(care) if c & pm), None)
        if t is None:
            sys.exit("svh.py compare: control msg: no compared payload in %s" % base)
        b = care[t] & pm
        want[t] ^= b & -b
    nmsg = sum(1 for t, s in enumerate(snaps) for n in outs
               if n.endswith("_valid") and s.get(n))
    first, ndiv = None, 0
    for t in range(min(len(obs), len(snaps))):
        if (obs[t] ^ want[t]) & care[t] & ~wmask or want[t] & wmask & ~obs[t]:
            ndiv += 1
            if first is None:
                first = t
    if len(obs) < len(snaps) - 1:
        print("%s: the RTL's record stops at cycle %d of %d" % (base, len(obs), len(snaps)))
        ndiv = max(ndiv, 1)
    if first is None:
        if not ndiv:
            print("%s: IDENTICAL, %d outputs over %d cycles, %d messages" % (base, len(outs), len(snaps), nmsg))
    else:
        got, exp, off = obs[first] & care[first], want[first] & care[first], 0
        print("%s: DIVERGES at cycle %d of %d (%d cycles differ)" % (base, first, len(snaps), ndiv))
        for n in outs:
            w = widths[n]
            gv, wv = (got >> off) & ((1 << w) - 1), (exp >> off) & ((1 << w) - 1)
            off += w
            bad = (wv & ~gv) if n.endswith("_wake") else (gv != wv)
            if bad:
                fd = fields_diff(n, gv, wv, chans) if n.endswith("_payload") else ""
                print("  %s: rtl %x model %x%s" % (n, gv, wv, (" (" + fd + ")") if fd else ""))
    print("syu=rtl divergences=%d" % ndiv)
    return 0 if ndiv == 0 else 1


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("prep")
    p.add_argument("--out", required=True)
    p.add_argument("--shim", action="store_true")
    c = sub.add_parser("compare")
    c.add_argument("base")
    c.add_argument("--control", choices=("msg",))
    a = ap.parse_args()
    return prep(a) if a.cmd == "prep" else compare(a)


if __name__ == "__main__":
    sys.exit(main())
