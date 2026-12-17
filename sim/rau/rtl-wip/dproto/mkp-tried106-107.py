# Dropped (task #23): steps 106-107, sdm and ifv's next Shannon-expanded on tad.
# 106 took flop-flop 25.9 -> 27.2 (ifv[2] new top) and 107 -> 28.7: ABC folds
# the copies of act's chain back behind tad. Append to mkp.py's end to retry,
# with 'sdm_ca02h tkp_ca02h ifvn_ca02h tkp_ca02h' on build.sh's tad line.

# ---- step 106: the demote's CTA slot as an assign (task #23), so build.sh
# can Shannon-expand it on tad (dmdt picks the trigger's slot or the
# fallback victim's).
for _a, _b in (
    ("""  logic [WSL-1:0] sdm_ca02h, sac_ca02h;
  always_comb begin
    sdm_ca02h = '0;
    sac_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      if (apk1_ca02h[c]) sac_ca02h = sac_ca02h | ccta_q_ca02h[c];
    end
    if (dmdt_ca02h) sdm_ca02h = ccta_q_ca02h[tgw_q_ca02h];
    else for (int u = 0; u < NT; u++) if (fbv1_ca02h[u]) sdm_ca02h = sdm_ca02h | ctu_ca02h[u];
  end
""",
     """  logic [WSL-1:0] sdmf_ca02h, sac_ca02h;   // the fallback victim's slot; the activate's
  always_comb begin
    sdmf_ca02h = '0;
    sac_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      if (apk1_ca02h[c]) sac_ca02h = sac_ca02h | ccta_q_ca02h[c];
    end
    for (int u = 0; u < NT; u++) if (fbv1_ca02h[u]) sdmf_ca02h = sdmf_ca02h | ctu_ca02h[u];
  end
  wire [WSL-1:0]  sdm_ca02h = dmdt_ca02h ? ccta_q_ca02h[tgw_q_ca02h] : sdmf_ca02h;   // the demote's slot
"""),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 107: the decisions in flight, as one net (task #23), so build.sh
# can Shannon-expand it on tad (dmd and act read dmdt).
for _a, _b in (
    ("ifv_q_ca02h <= {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, act_ca02h, afr_ca02h, dmd_ca02h};",
     "ifv_q_ca02h <= ifvn_ca02h;"),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)
_a = "  always_ff @(posedge rau_core_clk) begin\n    if (rst_r02h) begin ifv_q_ca02h <= '0; ifk_q_ca02h <= '0; end"
assert s.count(_a) == 1, _a
s = s.replace(_a, "  wire [5:0] ifvn_ca02h = {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, act_ca02h, afr_ca02h, dmd_ca02h};   // ifv's next\n" + _a)

