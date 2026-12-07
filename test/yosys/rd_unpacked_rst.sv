// The read keeps a register array a register array (tools/ccv_slang.py,
// NOMEM): each element of an unpacked array, written under a synchronous
// reset and then an enable, must be a reset enable flop, as read_verilog
// made it, and as a packed vector's element is. read_slang's implicit
// memories made it a memory write port, the reset folded into the enable:
// tools/check-yosys-strict.sh counts the flops both ways, and without the
// flag the count must fall (its control).
module rd_unpacked_rst (
  input  logic       clk,
  input  logic       rst,
  input  logic [3:0] en,
  input  logic [3:0] d,
  output logic [3:0] q
);
  logic v [4];
  for (genvar j = 0; j < 4; j++) begin : g
    always_ff @(posedge clk) begin
      if (rst)        v[j] <= 1'b0;
      else if (en[j]) v[j] <= d[j];
    end
    assign q[j] = v[j];
  end
endmodule
