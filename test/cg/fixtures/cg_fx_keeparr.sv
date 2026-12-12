// check-cg fixture (selftest 19d): two (* keep *) register arrays written
// alike, each reset and then enabled, which read_slang reads as memories.
// Their flops must stay apart (22 in all), as a kept copy for an output
// (check-ngd's NGD-7) needs: memory_map's flops carry no attribute of the
// array, so without KEEP_FLOPS' own mapping they merge (11 flops).
module cg_fx_keeparr (
  input  logic       clk,
  input  logic       rst_n,
  input  logic [3:0] d,
  input  logic       ev,
  output logic [3:0] o0,
  output logic [3:0] o1,
  output logic       z
);
  logic       rst_q, e_q;
  logic [3:0] d_q;
  always_ff @(posedge clk) begin
    rst_q <= !rst_n;
    e_q   <= ev;
    d_q   <= d;
  end
  logic a_en;
  assign a_en = e_q | rst_q;
  (* keep *) logic [3:0] a_q [2];
  (* keep *) logic [3:0] b_q [2];
  always_ff @(posedge clk)
    if (a_en) begin
      if (rst_q) begin
        for (int i = 0; i < 2; i++) begin
          a_q[i] <= '0;
          b_q[i] <= '0;
        end
      end else begin
        for (int i = 0; i < 2; i++) begin
          a_q[i] <= d_q ^ 4'(i);
          b_q[i] <= d_q ^ 4'(i);
        end
      end
    end
  assign o0 = a_q[0];
  assign o1 = a_q[1];
  assign z  = b_q[0] == '0 && b_q[1] == '0;
endmodule
