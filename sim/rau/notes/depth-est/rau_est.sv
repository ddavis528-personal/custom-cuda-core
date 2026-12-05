// Exploratory depth estimates for WA's C7, C13 and O1 (WI). Not design RTL.
// C7: first fit of n (0..16) contiguous free barrier entries in 64.
module est_run_find (input logic [63:0] free, input logic [4:0] n,
                     output logic found, output logic [5:0] base);
  logic [15:0] need;
  always_comb for (int i = 0; i < 16; i++) need[i] = (i < n);
  logic [63:0] ok;
  always_comb for (int b = 0; b < 64; b++) begin
    ok[b] = 1'b1;
    for (int i = 0; i < 16; i++)
      if (b + i < 64) ok[b] &= free[b + i] | ~need[i];
      else ok[b] &= ~need[i];
  end
  always_comb begin
    found = |ok; base = '0;
    for (int b = 63; b >= 0; b--) if (ok[b]) base = 6'(b);
  end
endmodule
// C13: the lowest n (1..32) free contexts of 32, and whether n are free.
module est_ctx_pick (input logic [31:0] free, input logic [5:0] n,
                     output logic ok, output logic [31:0] pick);
  logic [5:0] below [33];
  always_comb begin
    below[0] = '0;
    for (int i = 0; i < 32; i++) below[i + 1] = below[i] + 6'(free[i]);
    for (int i = 0; i < 32; i++) pick[i] = free[i] & (below[i] < n);
    ok = below[32] >= n;
  end
endmodule
// The SPM search's one candidate a cycle: [cand, cand+g) against 8 intervals.
module est_spm_fit (input logic [9:0] cand, input logic [10:0] g,
                    input logic [7:0] live, input logic [8*10-1:0] lo, input logic [8*11-1:0] hi,
                    output logic fit);
  logic [11:0] end_;
  always_comb begin
    end_ = 12'(cand) + 12'(g);
    fit = end_ <= 12'd1024;
    for (int s = 0; s < 8; s++)
      if (live[s] && 11'(cand) < hi[s*11 +: 11] && 12'(lo[s*10 +: 10]) < end_) fit = 1'b0;
  end
endmodule
// A host kill's mask: the grid entry whose tag matches, its live slots, and
// each context of those slots.
module est_kill_mask (input logic [7:0] kill_tag, input logic [63:0] tag, input logic [7:0] gv,
                      input logic [7:0] slot_live, input logic [23:0] slot_grid,
                      input logic [31:0] ctx_live, input logic [95:0] ctx_cta,
                      output logic [31:0] mask);
  logic [7:0] ghit, shit;
  always_comb begin
    for (int g = 0; g < 8; g++) ghit[g] = gv[g] & (tag[g*8 +: 8] == kill_tag);
    for (int s = 0; s < 8; s++) shit[s] = slot_live[s] & ghit[slot_grid[s*3 +: 3]];
    for (int c = 0; c < 32; c++) mask[c] = ctx_live[c] & shit[ctx_cta[c*3 +: 3]];
  end
endmodule
// The grid payload read: a launching context's grid fields (start PC, code
// range, const and local bases), by its CTA slot's grid index.
module est_grid_read #(parameter int W = 64 * 6)
  (input logic [8*W-1:0] pay, input logic [23:0] slot_grid, input logic [2:0] cta,
   output logic [W-1:0] out);
  logic [2:0] gi;
  always_comb begin gi = slot_grid[cta*3 +: 3]; out = pay[gi*W +: W]; end
endmodule
