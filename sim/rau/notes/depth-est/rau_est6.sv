// The ready order as a 32 x 32 age matrix (WA-33 (14), option (b)).
// older[w*32+j]: j joined before w. Joins J (any number a cycle, lowest
// context first within J); a leave clears only the ready bit.
module est_ready_head (input logic [31:0] ready, input logic [32*32-1:0] older, output logic [31:0] head, output logic any);
  always_comb begin
    for (int w = 0; w < 32; w++) head[w] = ready[w] & ~|(older[w*32 +: 32] & ready);
    any = |ready;
  end
endmodule
module est_ready_row (input logic [31:0] ready, join_m, leave_m, input logic [32*32-1:0] older,
                      output logic [31:0] ready_n, output logic [32*32-1:0] older_n);
  always_comb begin
    ready_n = (ready & ~leave_m) | join_m;
    for (int w = 0; w < 32; w++)
      for (int j = 0; j < 32; j++)
        older_n[w*32+j] = (w == j) ? 1'b0 :
                          join_m[w] ? ((ready[j] & ~leave_m[j] & ~join_m[j]) | (join_m[j] & (j < w))) :
                          older[w*32+j];
  end
endmodule
// The fallback's first waiter as the model reads it (firstWaiter): the
// head, with its 5-bit index for the count's compare.
module est_ready_first (input logic [31:0] ready, input logic [32*32-1:0] older, output logic [4:0] idx, output logic any);
  logic [31:0] head;
  est_ready_head u (.ready, .older, .head, .any);
  always_comb begin idx = '0; for (int w = 0; w < 32; w++) if (head[w]) idx = 5'(w); end
endmodule
// The head is one-hot (exactly one ready context has no older ready one),
// so its index is an OR-encode, not a priority chain.
module est_ready_first2 (input logic [31:0] ready, input logic [32*32-1:0] older, output logic [4:0] idx, output logic any);
  logic [31:0] head;
  est_ready_head u (.ready, .older, .head, .any);
  always_comb for (int b = 0; b < 5; b++) begin
    idx[b] = 1'b0;
    for (int w = 0; w < 32; w++) if ((w >> b) & 1) idx[b] = idx[b] | head[w];
  end
endmodule
