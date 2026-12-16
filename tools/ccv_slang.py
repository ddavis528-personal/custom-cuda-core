"""The one SystemVerilog read every Yosys flow here makes: read_slang
(Daniel, 2026-12-06: every flow on Yosys's slang front end, for one
elaboration instead of read_verilog's two).

A library cell or a leaf read for its ports alone (read_verilog -lib before)
is a shell here: the module's header, parameters and ports, with an empty
body and (* blackbox *). slang elaborates a module it is told to black-box
all the same, so a body that names a module outside the read, or one that
refuses synthesis on purpose (rtl/ctech/sim), would fail it; a shell has no
body to elaborate. Its cell then carries every parameter of the instance,
defaults evaluated, which read_verilog's -lib cells did not."""
import hashlib
import importlib.util
import os
import re
import threading

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location("lint_rtl", os.path.join(ROOT, "tools", "lint-rtl.py"))
lint = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(lint)

INCLUDES = ["rtl/include", "rtl/generated", "rtl/top/ports"]
# ooe_rs's unrolled loops pass slang's default of 4000 steps; the limit only
# guards against a runaway generate, which Verilator's lint catches first.
UNROLL = 1 << 30
# No compatibility flag: CCV-L30's list emptied (IN-44, 2026-12-13), so the
# slang flag that let a name be used before its declaration went (Daniel,
# 2026-12-07), and such a use now fails the read itself.
COMPAT = []
# The strict shim's patterns (tools/shim/yosys, OI-44) are read_verilog's
# and synthesis's warnings; slang refuses an out-of-bounds select itself, and
# these close the two it lets through. An implicit net (a misspelt name
# made a 1-bit wire) is an error. A variable used and never assigned is
# driven by its default, 'x, through a $buf, where read_verilog left it
# undriven and warned: GUARD fails the read on any such buffer, on a copy of
# the design (slang's own 'x, in a mux's untouched bits, is in no $buf;
# a formal harness's own (* anyseq *) inputs were there before and are not
# counted). As read_verilog's "is used but has no driver", only a used one:
# opt_clean drops first a buffer that nothing reads (a variable declared for
# an `ifdef that is off) with the $anyseq setundef gave it.
STRICT = ["-Werror=implicit-net"]
GUARD = ["design -save ccv_read", "select -set ccv_anyseq_read t:$anyseq",
         "setundef -anyseq t:$buf", "opt_clean",
         "select -set ccv_used_but_never_assigned t:$anyseq @ccv_anyseq_read %d",
         "select -assert-none @ccv_used_but_never_assigned", "design -load ccv_read"]
# One compilation unit, as Verilator and read_verilog read a file list: a
# macro (an include guard) defined in one file holds in the next.
UNIT = ["--single-unit"]
# read_slang's default reads a register array whose elements are reset and
# then enabled as a memory: each element's write port is enabled on
# rst | en, the reset in the clock gate's enable, as a gated flop needs it
# (Daniel, 2026-12-07: do not turn this off with --no-implicit-memories).
# check-cg times every gate's enable with its reset either way.


# Shells and probes are written once per content, shared by check-cg and
# check-ngd (so one netlist serves both through the synthesis cache, whose
# key names each file by its path from the repo root and hashes its bytes).
SHELLS = os.path.join("build", "slang-shells")


def shell_text(text, keep=()):
    """`text` with the body of every module but those in `keep` emptied,
    each so emptied marked a black box; packages and the rest kept."""
    flat = lint.strip_comments(text)      # same length, comments blanked
    out, at = [], 0
    for a, b, name, _ in lint.module_spans(flat):
        if name in keep:
            continue
        m = re.compile(r"\bmodule\s+%s\b" % re.escape(name)).search(flat, a)
        j = m.end()
        k = re.match(r"\s*import\b[^;]*;", flat[j:])
        while k:
            j += k.end()
            k = re.match(r"\s*import\b[^;]*;", flat[j:])
        k = re.match(r"\s*#\s*\(", flat[j:])
        if k:
            _, j = lint.balanced(flat, j + k.end() - 1)
        k = re.match(r"\s*\(", flat[j:])
        if k:
            _, j = lint.balanced(flat, j + k.end() - 1)
        semi = flat.index(";", j)
        out += [text[at:a], "(* blackbox *)\n", text[a:semi + 1], "\nendmodule\n"]
        at = b
    out.append(text[at:])
    return "".join(out)


def _write(stem, text):
    """`text` at SHELLS/<stem>.<hash>.sv, once; its path from the root."""
    h = hashlib.sha256(text.encode()).hexdigest()[:16]
    rel = os.path.join(SHELLS, "%s.%s.sv" % (stem, h))
    dst = os.path.join(ROOT, rel)
    if not os.path.exists(dst):
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        # A writer's own name: check-cg and check-ngd measure units in threads
        # of one process, so the pid alone is shared (two threads writing
        # the same shell renamed one temp file twice; IN, 2026-12-11).
        tmp = "%s.%d.%d.tmp" % (dst, os.getpid(), threading.get_ident())
        with open(tmp, "w") as f:
            f.write(text)
        os.replace(tmp, dst)
    return rel


def modules_of(path):
    return [n for _, _, n, _ in lint.module_spans(
        lint.strip_comments(open(os.path.join(ROOT, path)).read()))]


def shell(path, keep=()):
    """`path` (from the root) with every module but `keep` a shell: the path
    itself when nothing in it is emptied."""
    mods = modules_of(path)
    if not mods or set(mods) <= set(keep):
        return path
    stem = os.path.basename(path).rsplit(".", 1)[0]
    return _write(stem, shell_text(open(os.path.join(ROOT, path)).read(), keep))


def shells(files, blackbox):
    """The shells of `blackbox` (files read -lib before) for a read of
    `files`: a file already read whole is not read twice, and one with no
    module (a package) is read as it is."""
    out = []
    for f in blackbox:
        sh = shell(f)
        if f not in files and sh not in files and sh not in out:
            out.append(sh)
    return out


def sv_value(v):
    """A parameter value as a Yosys JSON netlist writes it (a bit string, or
    a string, a bit-like one with a space after it), as an SV literal for
    -G: 32 bits as a signed decimal, as an int parameter's."""
    v = str(v)
    if re.fullmatch(r"[01xz]+", v):
        if len(v) == 32 and re.fullmatch(r"[01]+", v):
            n = int(v, 2)
            return str(n - (1 << 32) if n >> 31 else n)
        return "%d'b%s" % (len(v), v)
    if re.fullmatch(r"[01xz]+ ", v):
        v = v[:-1]
    return '"%s"' % v.replace("\\", "\\\\").replace('"', '\\"')


def probe(module, files, params=None, defines=(), extra_files=()):
    """Commands whose netlist holds one cell, `u`, of `module` at `params`,
    every parameter's value on it as the module's elaboration evaluates it.
    A read_slang netlist records no parameter values of its own (read_verilog's
    parameter_default_values), so a unit's key and a level's come from this."""
    inst = "%s #(%s) u ();" % (module, ", ".join(
        ".%s(%s)" % (k, v) for k, v in sorted((params or {}).items())))
    w = _write("probe_" + module, "module ccv_slang_probe;\n  %s\nendmodule\n" % inst)
    fs = [shell(f) for f in files] + shells(files, extra_files)
    return [read_cmd(fs + [w], "ccv_slang_probe", None, defines)]


def probe_params(netlist):
    """The parameters on a probe's cell, from its netlist (a dict)."""
    return netlist["modules"]["ccv_slang_probe"]["cells"]["u"].get("parameters", {})


def read_cmd(files, top, params=None, defines=(), shells=(), formal=True, extra=()):
    """read_slang of `files`, with `shells` (already shell paths) as black
    boxes, `top` elaborated at `params`. FORMAL is defined as read_verilog
    -formal's flows had it, SYNTHESIS undefined as there; a synthesis read
    (formal=False) keeps SYNTHESIS, slang's default as read_verilog's."""
    args = (["read_slang", "--unroll-limit=%d" % UNROLL] + UNIT + COMPAT + STRICT
            + list(extra))
    if formal:
        # As read_verilog -formal: FORMAL in place of SYNTHESIS (the sim view
        # of the ICG, a latch, is what a formal harness reads).
        args += ["-D", "FORMAL", "-U", "SYNTHESIS"]
    for d in defines:
        args += ["-D", d]
    for i in INCLUDES:
        args += ["-I", i]
    for t in ([top] if isinstance(top, str) else list(top or ())):
        args += ["--top", t]
    for k, v in sorted((params or {}).items()):
        args += ["-G", "%s=%s" % (k, v)]
    return "; ".join([" ".join(args + list(shells) + list(files))] + GUARD)


def main(argv):
    """The one read, for the shell flows (check-yosys-strict, check-formal,
    check-pca-formal, check-clockgate, check-1d): prints the Yosys command."""
    import argparse
    ap = argparse.ArgumentParser(prog="ccv_slang.py")
    ap.add_argument("--top", action="append", required=True,
                    help="repeat for several (a library cell read beside the design)")
    ap.add_argument("--synth", action="store_true", help="no FORMAL define")
    ap.add_argument("-D", dest="defines", action="append", default=[])
    ap.add_argument("-I", dest="includes", action="append", default=[])
    ap.add_argument("-G", dest="params", action="append", default=[])
    ap.add_argument("--blackbox", action="append", default=[],
                    help="a file read as empty (* blackbox *) shells")
    ap.add_argument("files", nargs="+")
    a = ap.parse_args(argv)
    params = dict(kv.split("=", 1) for kv in a.params)
    extra = []
    for i in a.includes:
        extra += ["-I", i]
    return read_cmd(a.files, a.top, params, a.defines, shells(a.files, a.blackbox) if a.blackbox else (),
                    formal=not a.synth, extra=extra)


if __name__ == "__main__":
    import sys
    print(main(sys.argv[1:]))
