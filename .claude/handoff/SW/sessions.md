# SW: sessions and branch owners (moved from SW.md word for word, 2026-12-15)

## Sessions (roster.json is the source; this is a convenience copy)

AR session_01FnGhxke3r33MeArLeQJRcD, OA session_01TbX2MyX6quhjarDR7J2bMR,
TI session_01J4Yp3xeV6DJtgCtcoqVsAq, OI session_01DMw4FtFbGoVboMGxWpLBuv,
RA session_01QPk2jzLmjd3MWXjayVUy9d, RI session_01QPk2jvvXPLs4m8ZQbSk1g6,
MA session_01QPk2jyUbWA7fW9YpUwqdxk, MI session_01QPk2jzH1Gd3DcxK4F4pwCC,
DI session_01QPk2jz5TVESyWMKVKjqqEA, WA session_01QPk2jwgezMjVsZNHdwoLwG,
WI session_01QPk2jzTVJ6n7VNnoinY5Md, PI session_01QPk2jwn2SMZaq2ZEqkeg8m,
IS session_01989HiTNh4Gx7XMSsdvdE7Z, CP session_019cSebQ45AT3pSnPU71torg,
SA session_01QPk2jvevmidPpWNa6941w1, FA session_01QPk2jxMKvAaEL9GZtTCYRW
(SA and FA from their branches' trailers, 12-17; the roster has null),
FI session_01QPk2jy4whnqUopUEDf9P7d (roster), EI session_01QPk2jxdcwgxmjTki7d4e5s
and SI session_01QPk2jzUf11xe4Q52fzmYta (trailers, 12-18; EI null in the
roster, SI not in it, so the route cannot ring them),
(CP works in custom-cuda-complier; it pulls the compiler pin, not release).


## Branch owners (from commits' Claude-Session trailers, 12-03)

RA ccr-126afa13-clcw9s, TI ccr-183cc441-doowtf, IS ccr-3868632d-p8esoz,
WA ccr-564baaef-1wyjsz, OI ccr-57eff422-5tdecg, MI ccr-58815650-0ch1hh,
DI ccr-5e4d6c70-n6402z, WI ccr-5f99894c-6m6fgl, AR ccr-80102643-4n8bv4,
RI ccr-888218a3-20cauz, OA ccr-9eb50716-lecnjf, RH ccr-c22116ce-1vzyjg,
PI ccr-d7928e6a-vw8cq0, MA claude/miu-dcu-microarch-spec-664pgr, IN
ccr-3b6f25a5-rzr9cy, SA ccr-13f59c41-m4vsz5, FA ccr-6ab7d45c-wdow9c,
FI ccr-d8c9ccc9-oxwyls, EI ccr-f0003c42-ae1cos, SI ccr-7261ed1e-8hpg29; the
default branch claude/custom-cuda-core-infra-6msg93 carries TI's commits.
Re-derive for a new branch: `git log --first-parent -15
--format='%(trailers:key=Claude-Session,valueonly)' <branch>` against the roster.
