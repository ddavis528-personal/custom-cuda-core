// C13 in two search cycles. Stage 1 (cycle k): per 8-context group, each
// context's count of free contexts below it in its group (0..7) and the
// group's total (0..8). Stage 2 (k + 1): the groups' offsets and the compare.
module est_ctx_s1 (input logic [31:0] free, output logic [32*3-1:0] local_cnt, output logic [4*4-1:0] tot);
  always_comb for (int g = 0; g < 4; g++) begin
    logic [3:0] c;
    c = '0;
    for (int i = 0; i < 8; i++) begin
      local_cnt[(g*8+i)*3 +: 3] = c[2:0];
      c = c + 4'(free[g*8+i]);
    end
    tot[g*4 +: 4] = c;
  end
endmodule
module est_ctx_s2 (input logic [31:0] free, input logic [32*3-1:0] local_cnt, input logic [4*4-1:0] tot,
                   input logic [5:0] n, output logic ok, output logic [31:0] pick);
  logic [5:0] off [4];
  always_comb begin
    off[0] = '0;
    off[1] = 6'(tot[3:0]);
    off[2] = 6'(tot[3:0]) + 6'(tot[7:4]);
    off[3] = 6'(tot[3:0]) + 6'(tot[7:4]) + 6'(tot[11:8]);
    for (int i = 0; i < 32; i++) pick[i] = free[i] & (off[i/8] + 6'(local_cnt[i*3 +: 3]) < n);
    ok = off[3] + 6'(tot[15:12]) >= n;
  end
endmodule
