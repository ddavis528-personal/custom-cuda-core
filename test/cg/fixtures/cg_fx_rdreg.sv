// check-cg fixture (selftest 19c): a register array that is reset and then
// enabled, which read_slang reads as a memory, read at a gated address
// flop. synth's own memory_dff merges h_q into the read port and
// memory_map builds it again as a copy, its enable a mux that holds from
// h_q, ungated: 4 flops the RTL never had. The measurements' synthesis
// (memory -nordff) keeps the read combinational: 151 flops, each the RTL's.
module cg_fx_rdreg (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       we,
  input  logic [3:0] wa,
  input  logic [7:0] wd,
  input  logic       ae,
  input  logic [3:0] an,
  output logic [7:0] o
);
  logic       rst_q, e_q, a_q;
  logic [3:0] wa_q, an_q, h_q;
  logic [7:0] wd_q;
  logic [7:0] m_q [16];
  always_ff @(posedge clk) begin
    rst_q <= !rst_n;
    e_q   <= we;
    a_q   <= ae;
    wa_q  <= wa;
    an_q  <= an;
    wd_q  <= wd;
  end
  logic m_en, h_en;
  assign m_en = e_q;
  assign h_en = a_q | rst_q;
  always_ff @(posedge clk)
    for (int i = 0; i < 16; i++)
      if (rst_q) m_q[i] <= '0;
      else if (m_en && wa_q == 4'(i)) m_q[i] <= wd_q;
  always_ff @(posedge clk)
    if (h_en) begin
      if (rst_q) h_q <= '0;
      else       h_q <= an_q;
    end
  assign o = m_q[h_q];
endmodule
