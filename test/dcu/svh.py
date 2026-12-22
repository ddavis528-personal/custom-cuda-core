#!/usr/bin/env python3
"""DCU's RTL in the SV top (CCV_DCU_RTL; DI-276, MA 630's 2d exit): the
build-time half of test/dcu/ccv_dcu_svh.sv, written from the port list so
nothing of it is checked in, the warm-line file, and the run's compare.
PCA's (test/pca/svh.py) is the pattern.

    svh.py prep --out DIR [--shim]
        DIR/ccv_dcu_rtl.sv       rtl/dcu/ccv_dcu.sv as module ccv_dcu_rtl, so
                                 the wrapper can take the name the top
                                 instantiates (ccv_dcu)
        DIR/ccv_dcu_svh_gen.svh  the wrapper's generated body: the RTL's
                                 instance (every test port tied 0), the warm
                                 backdoor, the shadow's outputs and its
                                 instance, the per-cycle writer
        DIR/dcu_dpi.sv           --shim only: a local stand-in for gen-top's
                                 shadow shim (rtl/top/dpi/ccv_dcu.sv renamed,
                                 registering as its parent), until TI's lands
      and prints the sources in compile order, one a line, then "-I<DIR>":
      in place of rtl/top/dpi/ccv_dcu.sv in the SV top's list.

    svh.py warm ORACLE LINES OUT
        The lines CCV_DCU_WARM names (LINES, its comma list of PAs), as the
        model preloads them (sim/dcu/dcu_block.cpp warm(), MA 635): each
        line's bytes from the kernel's initial memory (ORACLE's init record;
        missing bytes 0), in its set's first free way. One line of OUT a
        line: "bank row way entry fold d0 .. d7", hex but bank, row and way.
        The wrapper (+ccv_dcu_svh_warm=OUT) writes dcu_btag's entry and
        dcu_bctl's eight code words (check bits from ccv_secded_row, the
        RTL's own) at time 0, and dcu_bctl's fold-table entry once the bank's
        reset has fallen (reset clears the table). PLRU, park, monitor and
        prefetch state stay at reset, as in the model.

    svh.py compare BASE [--control msg]
        BASE.vcd (the inputs and the shadow's outputs) against BASE.obs (the
        RTL's outputs), every cycle, under PCA's care masks, then one line,
        "dcu=rtl divergences=N". Exit 0 only for N = 0.

The interim top's test ports (rtl/dcu/ccv_dcu.tp.txt, DI-270) are all tied 0
here: the run is the L1-hit path only (MA 630). The wrapper checks it every
cycle (MA 637): the shadow's events of each test port's class (TP_CLASSES,
the model's D::TpClass, through ccv_dcu_svh_tp()) must stay 0, and the first
one prints "tp-idle: <class> (<its ports>) cycle N" and fails the run. A
kernel that misses (the cold and one-warm controls) fails on that line first.

The care masks, as PCA's: a payload's lead fields in its valid cycle and the
rest in the cycle after; a wake output only one way; every other output
always; a per-slot port (dcu_miu_rsp_s0) takes its channel's fields.
Not compared: csr_* and the `ifdef ports (clk_gated, the trace ids).
Control msg: the first compared payload bit of the model's record flipped.
"""
import argparse
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RTL = os.path.join(ROOT, "rtl/dcu")
PORTS = os.path.join(ROOT, "rtl/top/ports/ccv_dcu_ports.svh")
SCOPE = "u_dcu"
CLOCK = "core_clk"
# The flip control's output: slot 0's responses.
FLIP_PORT = "dcu_miu_rsp_s0_payload"
# The tp-idle check (MA 637): D::TpClass's bits (sim/dcu/dcu_core.h), each
# with the test ports (rtl/dcu/ccv_dcu.tp.txt) its events would drive.
TP_CLASSES = [
    ("miss", "tp_btag*_tw*, tp_bctl*_fw*, tp_wake_ms"),
    ("fill", "tp_btag*_me/mpf, tp_bord*, tp_wake_fb/lq"),
    ("store", "tp_bstd*, tp_bstm*, tp_rslot*_ssel, tp_wake_sd"),
    ("wb", "tp_wb_snt, tp_wake_wb"),
    ("prb", "tp_prb_*"),
    ("mon", "tp_mon_*"),
    ("pf", "tp_pf_*, tp_pfcfg_*"),
    ("err", "tp_wake_fx, tp_wake_pk"),
]
# The geometry the backdoor writes (the dcu_btag.sv and dcu_bctl.sv headers):
# 8 banks of 64 sets (set index PA[15:7], its low 3 bits the bank), 8 ways;
# a tag entry {dirty, state[1:0], tag PA[47:16]}, four a register-file word;
# a line's 8 (137,128) code words, one a data SRAM, row {set, way}.
BANKS, ROWS, WAYS, LINE = 8, 64, 8, 128
WT, WE, WPR, NI, KD, RC = 32, 35, 4, 8, 128, 9
# CCV_DCU_WAYPRED_BITS, the fold's width, from the source of truth (a
# hardcoded width truncated the backdoor's valid bit when it moved to 3).
WP_BITS = {p["name"]: p["value"] for p in json.load(
    open(os.path.join(ROOT, "params/ccv_params.json")))["params"]}["CCV_DCU_WAYPRED_BITS"]
SET_BITS = 9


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


def tps():
    """The interim top's test ports (rtl/dcu/ccv_dcu.tp.txt)."""
    return [l.strip() for l in open(os.path.join(RTL, "ccv_dcu.tp.txt"))
            if l.strip() and not l.startswith("#")]


def backdoor():
    """The warm backdoor's SV."""
    s = ["  // ---- the warm backdoor (+ccv_dcu_svh_warm=FILE, svh.py warm) ----",
         "  `include \"ccv_secded.svh\"",
         "  function automatic logic [%d:0] sv_cw(input logic [%d:0] d);" % (KD + RC - 1, KD - 1),
         "    logic [%d:0] c;" % (RC - 1),
         "    logic [1023:0] r;",
         "    for (int j = 0; j < %d; j++) begin" % RC,
         "      r = ccv_secded_row(%d, %d, j);" % (KD, RC),
         "      c[j] = ^(d & r[%d:0]);" % (KD - 1),
         "    end",
         "    return {c, d};",
         "  endfunction",
         "  localparam int SV_NW = 64;",
         "  int sv_nw = 0;",
         "  int sv_wb[SV_NW], sv_wr[SV_NW], sv_ww[SV_NW];",
         "  logic [%d:0] sv_wf[SV_NW];" % WP_BITS,
         "  initial begin",
         "    string fn;",
         "    int fd, b, r, w;",
         "    logic [%d:0] te;" % (WE - 1),
         "    logic [%d:0] f;" % (WP_BITS - 1),
         "    logic [%d:0] d[%d];" % (KD - 1, NI),
         "    if ($value$plusargs(\"ccv_dcu_svh_warm=%s\", fn)) begin",
         "      fd = $fopen(fn, \"r\");",
         "      if (fd == 0) $fatal(1, \"ccv_dcu_svh: cannot read %s\", fn);",
         "      while ($fscanf(fd, \"%d %d %d %h %h " + " ".join(["%h"] * NI) + "\", b, r, w, te, f, "
         + ", ".join("d[%d]" % i for i in range(NI)) + ") == %d) begin" % (5 + NI),
         "        if (sv_nw == SV_NW) $fatal(1, \"ccv_dcu_svh: more than %0d warm lines\", SV_NW);",
         "        sv_wb[sv_nw] = b; sv_wr[sv_nw] = r; sv_ww[sv_nw] = w; sv_wf[sv_nw] = {1'b1, f};",
         "        sv_nw = sv_nw + 1;",
         "        case (b)"]
    for b in range(BANKS):
        s.append("          %d: begin" % b)
        for rf in range(WAYS // WPR):
            s.append("            if (w / %d == %d) u_rtl.u_btag%d.g_rf[%d].u_rf.mem_q[r][(w %% %d) * %d +: %d] = te;"
                     % (WPR, rf, b, rf, WPR, WE, WE))
        for i in range(NI):
            s.append("            u_rtl.u_bctl%d.g_dat[%d].u_dat.mem_q[r * %d + w] = sv_cw(d[%d]);"
                     % (b, i, WAYS, i))
        s.append("          end")
    s += ["          default: $fatal(1, \"ccv_dcu_svh: bank %0d\", b);",
          "        endcase",
          "      end",
          "      $fclose(fd);",
          "      $display(\"DCU-SVH warm lines=%0d\", sv_nw);",
          "    end",
          "  end",
          "  // Reset clears the fold table: a bank's entries go in at the first",
          "  // edge after its reset flop has been high and fallen.",
          "  bit [%d:0] sv_rs = '0, sv_fd = '0;" % (BANKS - 1)]
    for b in range(BANKS):
        s += ["  always @(posedge core_clk) if (!sv_fd[%d]) begin" % b,
              "    if (u_rtl.u_bctl%d.rst_r01h) sv_rs[%d] <= 1'b1;" % (b, b),
              "    else if (sv_rs[%d]) begin" % b,
              "      for (int k = 0; k < sv_nw; k++)",
              "        if (sv_wb[k] == %d) u_rtl.u_bctl%d.ft_q_cc03h[sv_wr[k]][sv_ww[k] * %d +: %d] <= sv_wf[k];"
              % (b, b, WP_BITS + 1, WP_BITS + 1),
              "      sv_fd[%d] <= 1'b1;" % b,
              "    end",
              "  end"]
    return s


def gen_body():
    ps = ports()
    plain = [p for p in ps if p[3] is None]
    outs = [p for p in ps if p[0] == "output"]
    s = ["// Generated by test/dcu/svh.py from rtl/top/ports/ccv_dcu_ports.svh: the",
         "// body of test/dcu/ccv_dcu_svh.sv. Not checked in; rebuilt with the top.", ""]

    def guarded(g, lines):
        if g:
            s.append("`ifdef %s" % g)
        s.extend(lines)
        if g:
            s.append("`endif")

    # ---- the RTL ------------------------------------------------------------
    # It drives every output but the trace ids, by which the host's checks
    # look a message's oracle record up: the shadow's go out (trace-only
    # sideband, never a decision). dcu_miu_rsp_s0_payload passes through the
    # flip control's XOR (0 but under +ccv_dcu_svh_flip). Every test port is 0.
    redir = [p for p in outs if p[2].endswith("_tid")] + [p for p in outs if p[2] == FLIP_PORT]
    s.append("  // The RTL's redirected outputs: its trace ids go nowhere.")
    for d, t, n, g in redir:
        guarded(g, ["  %s rtl_%s;" % (t, n)])
    s.append("  ccv_dcu_rtl u_rtl (.*")
    for d, t, n, g in redir:
        guarded(g, ["    , .%s(rtl_%s)" % (n, n)])
    for n in tps():
        s.append("    , .%s('0)" % n)
    s.append("  );")
    for d, t, n, g in redir:
        if n == FLIP_PORT:
            continue
        guarded(g, ["  assign %s = sh_%s;" % (n, n)])
    s.append("  // Control +ccv_dcu_svh_flip: bit 0 of slot 0's responses on the top's")
    s.append("  // net only (the record keeps the RTL's own value). The KERNEL compare")
    s.append("  // must then fail: the machine runs on the RTL.")
    s.append("  bit sv_flip;")
    s.append("  initial sv_flip = $test$plusargs(\"ccv_dcu_svh_flip\");")
    s.append("  assign %s = %s'({$bits(rtl_%s)}'(rtl_%s) ^ {$bits(rtl_%s)}'(sv_flip));"
             % (FLIP_PORT, next(t for d, t, n, g in outs if n == FLIP_PORT), FLIP_PORT, FLIP_PORT, FLIP_PORT))
    s.append("")
    s += backdoor()
    s.append("")
    # ---- the shadow --------------------------------------------------------
    s.append("  // The shadow's outputs: compared, never driven onto the top's nets.")
    for d, t, n, g in outs:
        guarded(g, ["  %s sh_%s;" % (t, n)])
    s.append("  dcu_dpi u_shadow (")
    first = True
    for d, t, n, g in ps:
        conn = "%s.%s(%s)" % ("" if first else ", ", n, ("sh_" + n) if d == "output" else n)
        first = False
        guarded(g, ["    " + conn])
    s.append("  );")
    s.append("")
    # ---- the tp-idle check (MA 637) -----------------------------------------
    # Every tp_* input is tied 0, so the run is valid only while the shadow
    # fires no event of any test port's class. Checked every cycle, after the
    # rising edge's step: the first event prints its class and ports and
    # fails the run, before any end-of-run compare.
    s.append("  // The tp-idle check (MA 637): no shadow event of a tied test port's class.")
    s.append("  import \"DPI-C\" function int ccv_dcu_svh_tp();")
    s.append("  int sv_cyc = 0;")
    s.append("  always @(negedge core_clk) begin")
    s.append("    automatic int m = ccv_dcu_svh_tp();")
    for i, (n, tp) in enumerate(TP_CLASSES):
        s.append("    if (m[%d]) $display(\"tp-idle: %s (%s) cycle %%0d\", sv_cyc);" % (i, n, tp))
    s.append("    if (m != 0) $fatal(1, \"tp-idle: a tied test port's class fired; the run left the L1-hit path\");")
    s.append("    sv_cyc = sv_cyc + 1;")
    s.append("  end")
    s.append("")
    # ---- the per-cycle writer ----------------------------------------------
    # BASE.vcd: every port outside an `ifdef, inputs as they arrive and
    # outputs as the shadow drives them, under scope u_dcu, the form
    # ccv-skel's --port-dump writes. BASE.obs: the RTL's outputs one line a
    # cycle, sorted by name, the first at bit 0.
    ids = {n: "p%d" % i for i, (d, t, n, g) in enumerate(plain)}
    rn = {n for d, t, n, g in redir}
    s.append("  int sv_fv = 0, sv_fo = 0, sv_t = 0;")
    s.append("  string sv_base;")
    for d, t, n, g in plain:
        if n != CLOCK:
            s.append("  %s sv_q_%s;" % (t, n))
    s.append("  initial if ($value$plusargs(\"ccv_dcu_svh=%s\", sv_base)) begin")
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




def warm_lines(oracle, lines):
    """[(bank, row, way, entry, fold, [d0..d7])], as the model preloads."""
    with open(oracle) as f:
        init = json.loads(f.readline())["init"]
    mem = {}
    cb = init.get("code_base")
    if cb is not None:
        for k, byte in enumerate(bytes.fromhex(init.get("code", ""))):
            mem[cb + k] = byte
    for a, v in init.get("mem", ()):
        for k in range(4):
            mem[a + k] = (v >> (8 * k)) & 0xff
    used, out = {}, []
    for pa in lines:
        pa &= ~(LINE - 1)
        st = (pa // LINE) % (BANKS * ROWS)
        bank, row = st % BANKS, st // BANKS
        way = used.get(st, 0)
        if way == WAYS:
            sys.exit("svh.py warm: set %d is full" % st)
        used[st] = way + 1
        tag = (pa >> 16) & ((1 << WT) - 1)
        entry = (1 << WT) | tag   # {dirty 0, state 1: valid, clean, not owned; tag}
        # sim/skel/wayfold.h: the tag's k-bit chunks XORed, and PA[15:7+sets]'s
        # (empty at 512 sets).
        fold = 0
        for i in range(0, WT, WP_BITS):
            fold ^= (tag >> i) & ((1 << WP_BITS) - 1)
        lo = 7 + SET_BITS
        if lo < 16:
            x = (pa >> lo) & ((1 << (16 - lo)) - 1)
            for i in range(0, 16 - lo, WP_BITS):
                fold ^= (x >> i) & ((1 << WP_BITS) - 1)
        ds = [sum(mem.get(pa + 16 * i + k, 0) << (8 * k) for k in range(16)) for i in range(NI)]
        out.append((bank, row, way, entry, fold, ds))
    return out


def warm(a):
    lines = [int(x, 0) for x in a.lines.split(",") if x.strip()]
    with open(a.out, "w") as f:
        for b, r, w, e, fo, ds in warm_lines(a.oracle, lines):
            f.write("%d %d %d %x %x %s\n" % (b, r, w, e, fo, " ".join("%x" % d for d in ds)))
    return 0


def prep(a):
    out = os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)
    src = open(os.path.join(RTL, "ccv_dcu.sv")).read()
    n = len(re.findall(r"^module ccv_dcu\b", src, re.M))
    if n != 1:
        sys.exit("svh.py: rtl/dcu/ccv_dcu.sv has %d 'module ccv_dcu' headers, not 1" % n)
    rtl = re.sub(r"^module ccv_dcu\b", "module ccv_dcu_rtl", src, flags=re.M)

    def put(name, text):
        p = os.path.join(out, name)
        if not os.path.exists(p) or open(p).read() != text:
            open(p, "w").write(text)
        return p

    put("ccv_dcu_rtl.sv", "// Generated by test/dcu/svh.py: rtl/dcu/ccv_dcu.sv as ccv_dcu_rtl.\n" + rtl)
    put("ccv_dcu_svh_gen.svh", gen_body())
    # The CSR package, which the top's list does not carry; then the common
    # and macro modules DCU's RTL instantiates (ccv_common_clk and the ctech
    # ICG are already in the top's list), then DCU's own.
    files = [os.path.join(ROOT, "rtl/generated/ccv_csr_pkg.sv")]
    files += [os.path.join(ROOT, "rtl/common", "ccv_common_%s.sv" % m)
              for m in ("csr_hdr", "secded_enc", "secded_fix", "secded_syn", "wayfold", "array_scan")]
    files += [os.path.join(ROOT, "rtl/clk/ccv_common_array_cg.sv"),
              os.path.join(ROOT, "rtl/macro/ccv_common_rf_1r1w.sv"),
              os.path.join(ROOT, "rtl/macro/ccv_common_sram_1rw.sv")]
    files += sorted(os.path.join(RTL, f) for f in os.listdir(RTL)
                    if f.endswith(".sv") and f != "ccv_dcu.sv")
    files += [os.path.join(out, "ccv_dcu_rtl.sv"), os.path.join(HERE, "ccv_dcu_svh.sv")]
    if a.shim:
        shim = open(os.path.join(ROOT, "rtl/top/dpi/ccv_dcu.sv")).read()
        shim = re.sub(r"^module ccv_dcu\b", "module dcu_dpi", shim, flags=re.M)
        # Register as the wrapper: the host binds a shim to its block by the
        # last name of its path (sim/skel/dpi_host.cpp, ccv_dpi_register).
        reg = 'ccv_dpi_register($sformatf("%m"))'
        if reg not in shim or "  int h;\n" not in shim:
            sys.exit("svh.py --shim: rtl/top/dpi/ccv_dcu.sv no longer registers as %s" % reg)
        shim = shim.replace(reg, 'ccv_dpi_register(svh_parent($sformatf("%m")))')
        shim = shim.replace("  int h;\n", "  int h;\n  function automatic string svh_parent(input string p);\n"
                            "    for (int i = p.len() - 1; i >= 0; i--) if (p[i] == \".\") return p.substr(0, i - 1);\n"
                            "    return p;\n  endfunction\n", 1)
        files.append(put("dcu_dpi.sv", "// Generated by test/dcu/svh.py --shim: a local stand-in for "
                         "gen-top's dcu_dpi.\n" + shim))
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


def chan_of(chans, port):
    """A payload port's channel fields: a per-slot port (dcu_miu_rsp_s0)
    is its channel's (dcu_miu_rsp)."""
    base = port[:-len("_payload")]
    if base in chans:
        return chans[base]
    m = re.match(r"(\w+)_s\d+$", base)
    return chans.get(m.group(1), ()) if m else ()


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
            for _, lsb, fw, lead in chan_of(chans, n):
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
    for name, lsb, w, _ in chan_of(chans, port):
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
    # A tp-idle assertion stops the RTL and the shadow on the same cycle, so the
    # records end together; the run left the L1-hit path the RTL holds, which
    # the C++ model handled. That is a divergence, not an identical run.
    try:
        idle = [l.rstrip() for l in open(base + ".log") if l.startswith("tp-idle:")]
    except OSError:
        idle = []
    if idle:
        print("%s: %s" % (base, idle[0]))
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
    print("dcu=rtl divergences=%d" % ndiv)
    return 0 if ndiv == 0 else 1


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("prep")
    p.add_argument("--out", required=True)
    p.add_argument("--shim", action="store_true")
    w = sub.add_parser("warm")
    w.add_argument("oracle")
    w.add_argument("lines")
    w.add_argument("out")
    c = sub.add_parser("compare")
    c.add_argument("base")
    c.add_argument("--control", choices=("msg",))
    a = ap.parse_args()
    return {"prep": prep, "warm": warm, "compare": compare}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
