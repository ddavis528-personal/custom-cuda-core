// v2: log-depth prefix structures, as RTL would build them.
// Prefix OR of the bits below each position (Kogge-Stone), exclusive.
module est_pfx_or #(parameter int N = 64) (input logic [N-1:0] x, output logic [N-1:0] below);
  localparam int L = $clog2(N);
  logic [N-1:0] p [L+1];
  always_comb begin
    p[0] = x;
    for (int l = 0; l < L; l++)
      for (int i = 0; i < N; i++) p[l+1][i] = p[l][i] | (i >= (1 << l) ? p[l][i - (1 << l)] : 1'b0);
    below = {p[L][N-2:0], 1'b0};
  end
endmodule
module est_run_find2 (input logic [63:0] free, input logic [4:0] n,
                      output logic found, output logic [5:0] base);
  logic [15:0] need;
  always_comb for (int i = 0; i < 16; i++) need[i] = (5'(i) < n);
  logic [63:0] ok, lower, first;
  always_comb for (int b = 0; b < 64; b++) begin
    ok[b] = 1'b1;
    for (int i = 0; i < 16; i++) ok[b] &= (b + i < 64 ? free[b + i] : 1'b0) | ~need[i];
  end
  est_pfx_or #(64) u_p (.x(ok), .below(lower));
  always_comb begin
    first = ok & ~lower;
    found = |ok;
    for (int k = 0; k < 6; k++) begin
      base[k] = 1'b0;
      for (int b = 0; b < 64; b++) if ((b >> k) & 1) base[k] |= first[b];
    end
  end
endmodule
// Context pick by thermometer counts: t[i][j] = at least j+1 free contexts
// at or below i (a unary prefix count); pick[i] = free[i] & !t[i-1][n-1].
// Unary merge of two halves: t = OR over a+b = j of ta[a] & tb[b] (a sorting
// network would be cheaper; this is the plain form).
module est_ctx_pick2 (input logic [31:0] free, input logic [31:0] n_th, // n as a thermometer, flopped
                      output logic ok, output logic [31:0] pick);
  // Odd-even style: count below i in unary, built by a prefix of unary adds.
  logic [32:0] cnt [32];   // cnt[i][j]: at least j free among bits < i
  always_comb begin
    for (int i = 0; i < 32; i++) begin
      cnt[i] = '0;
      cnt[i][0] = 1'b1;
    end
    // Brute force unary popcount of each prefix: for each i, j, OR of ANDs is
    // too big; use the recurrence over i with a log structure left to ABC.
    for (int i = 1; i < 32; i++)
      for (int j = 1; j <= 32; j++) cnt[i][j] = cnt[i-1][j] | (cnt[i-1][j-1] & free[i-1]);
    for (int i = 0; i < 32; i++) pick[i] = free[i] & ~(|(cnt[i][32:1] & n_th));
    ok = 1'b1;
  end
endmodule
