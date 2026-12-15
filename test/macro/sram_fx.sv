// Hard-macro fixture (AR register rev 344, DA tab rev 123, MA-16;
// docs/rtl-coding-style.md, "Hard macros"): one module that instantiates
// each array macro, the 1RW SRAM and the 1R1W register file, at a realistic
// size, for tools/check-ngd.py's and tools/check-cg.py's selftests, whose
// controls are this same module at other parameters.
//
// A command arrives as the bench's in_v, and its word in_d the cycle after
// (tb_sram_fx.sv), so the flopped valid v_q is the enable that captures it
// (CG-5), and c_q, a cycle later, is the command's valid beside the captured
// op_q. Each command is one access to the register file and, on every
// other command, one to the SRAM:
//   1rw  (W x D, 64 Kibit by default: 512 words of 128 bits, 120 data and
//        8 SECDED (DW; DA ruling TI-474 (6)), within an SRAM's shape and,
//        at 60 Kibit of data, its size; MACRO-1, Daniel, 2026-11-17), on a command whose ptr_q is odd, so
//        never two cycles running (consecutive commands count ptr_q up by
//        one; DA tab rev 123): op_q[15] writes a whole word (an SRAM has no
//        byte enables; Daniel, 2026-11-17), else reads, at op_q[AW-1:0] +
//        ptr_q -- the index through an adder. Its read data comes back two
//        cycles after (rv1_q, rv_q).
//   rf   (W2 x D2), the register file with byte enables
//        (ccv_common_rf_1r1w_be): writes op_q[14] at waddr op_q's low bits ^ ptr_q, and
//        reads at op_q's low bits every command, so a read can meet the
//        write to its own word (read before write); its data the cycle
//        after (rv2_q).
// Read data folds into acc_q and acc2_q: the rf's through an XOR tree of
// the whole word; the 1rw's, whose data launches later, its low slice
// alone (FOLD_RD, below); out_q, its own register (NGD-7), carries the two out.
//
// The parameters that make the controls, each 0 in the compliant fixture:
//   MACRO = 0     every macro replaced by the same array inferred here, as
//                 flops: check-ngd's flop-array control
//   EN_IN bit 0   the 1rw's ce from input in_v, not a flop; bit 1, the
//                 rf's re; bit 2, the 1rw's we: check-cg's CG-5 controls
//   DEEP_IDX = 1  the 1rw's index through a 16 x 16 multiply: an input
//                 pin is an endpoint, so check-ngd counts the logic to it
//   DEEP_RD = 1   the 1rw's read data through a multiply into acc_q:
//                 what follows rdata counts
//   FOLD_RD = 1   the 1rw's read data through the XOR fold of the whole
//                 word (12 NGD) into acc_q: within the stage from a flop,
//                 over it from rdata, which launches late (its read mux;
//                 Daniel, 2026-11-17). The compliant fixture takes one
//                 slice of it, through one XOR, as a design must; the flop
//                 array (MACRO = 0) takes the fold, so no column is unread.
//   RST_CE = 1    the 1rw's ce gated by the flopped reset: check-cg's RST-2
//                 then sees the reset reach the macro's pin, as it would a
//                 flop's D (a macro has no reset, so it is otherwise none)
//   GROUP = n     both macros in BIST broadcast group n (BIST_GROUP):
//                 check-ngd's MACRO-3 reads it from the netlist
// and, for MACRO-4 (Daniel, 2026-11-28), ACG, 1 in the compliant fixture:
//   ACG = 1       both macros on one array gate (ccv_common_array_cg),
//                 enabled by c_q | rv1_q, the edges they need (a command's
//                 access, the SRAM read's data edge): DCGE 100%
//   ACG = 0       both on the raw clock: MACRO-4 fails
//   ACG = 2       the gate always open: in idle nothing needs an edge, so
//                 its DCGE is 0, under CCV_DCGE_ARRAY_MIN_PCT (CG-3)
// Both macros leave their BIST and repair pins off: the tie-off.
module sram_fx #(
  parameter int MACRO = 1,
  parameter int EN_IN = 0,
  parameter int DEEP_IDX = 0,
  parameter int DEEP_RD = 0,
  parameter int RST_CE = 0,
  parameter int FOLD_RD = 0,
  parameter int GROUP = 0,
  parameter int ACG = 1,
  parameter int W = 128,
  parameter int DW = 120,      // the SRAM's data bits: 120 and SECDED's 8 make W
  parameter int D = 512,
  parameter int W2 = 64,
  parameter int D2 = 128
) (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  localparam int AW = $clog2(D);
  localparam int AW2 = $clog2(D2);

  logic        rst_q, v_q, c_q, rv1_q, rv_q, rv2_q, o_v_q;
  logic [AW-1:0] ptr_q;
  logic         c1;   // the 1rw's command: every other at most
  assign c1 = c_q & ptr_q[0];
  logic [15:0] op_q;
  logic [15:0] acc_q, acc2_q, out_q;
  logic         ld_en;
  assign ld_en = v_q;

  always_ff @(posedge clk) begin
    rst_q <= rst;
    v_q   <= in_v;
    c_q   <= v_q;
    rv1_q <= c1 & ~op_q[15];
    rv_q  <= rv1_q;
    rv2_q <= c_q;
    o_v_q <= rv_q | rv2_q;
  end

  always_ff @(posedge clk) begin
    if (ld_en) op_q <= in_d;
  end

  always_ff @(posedge clk) begin
    if (rst_q)      ptr_q <= '0;
    else if (ld_en) ptr_q <= ptr_q + 1'b1;
  end

  // -- the 1rw: index, controls and write data ---------------------------
  logic [AW-1:0]  addr;
  logic [31:0]    prod;
  assign prod = {op_q, ptr_q[AW-1:0], op_q[AW-1:0], 2'b01} * {op_q[7:0], op_q[15:8], ~op_q};
  assign addr = DEEP_IDX != 0 ? prod[16 +: AW] : op_q[AW-1:0] + ptr_q;
  logic            ce;
  assign ce = EN_IN[0] ? in_v : RST_CE != 0 ? c1 & ~rst_q : c1;
  logic            we;
  assign we = EN_IN[2] ? in_v : op_q[15];
  logic [W-1:0]   wdata;
  logic [W-1:0]   rdata;

  // -- the register file ------------------------------------------------------------
  logic            re2;
  assign re2 = EN_IN[1] ? in_v : c_q;
  logic            we2;
  assign we2 = c_q & op_q[14];
  logic [AW2-1:0]  raddr2;
  assign raddr2 = op_q[AW2-1:0];
  logic [AW2-1:0]  waddr2;
  assign waddr2 = op_q[AW2-1:0] ^ ptr_q[AW2-1:0];
  logic [W2-1:0]  wdata2;
  logic [W2/8-1:0] wmask2;
  assign wmask2 = {(W2 / 8){1'b1}} ^ {{(W2 / 8 - 1){1'b0}}, op_q[13]};
  logic [W2-1:0]  rdata2;

  // Write data: every bit its own parity of the command and the pointer,
  // by a fixed hash of its position, so no two columns of a flop array
  // hold the same function and synthesis merges none of them (an array of
  // repeated slices would shrink to a few columns and prove nothing).
  function automatic logic [22:0] mix(input int i);
    logic [31:0] h;
    h = 32'(i) * 32'h9e3779b1;
    h = h ^ (h >> 15);
    h = h * 32'h85ebca6b;
    h = h ^ (h >> 13);
    mix = h[22:0] | 23'h1;
  endfunction
  logic [22:0] din;
  assign din = 23'({ptr_q, op_q});
  for (genvar i = 0; i < W; i++) begin : g_wd
    assign wdata[i] = ^(din & mix(i));
  end
  for (genvar i = 0; i < W2; i++) begin : g_wd2
    assign wdata2[i] = ^(din & mix(W + i));
  end

  // The arrays' clock (MACRO-4): an array gate's, open on the edges the
  // macros need, every one from this module's flops (CG-5).
  logic mclk;
  if (ACG != 0) begin : g_acg
    logic acg_en;
    assign acg_en = ACG == 2 ? 1'b1 : c_q | rv1_q;
    ccv_common_array_cg u_acg (.clk, .en(acg_en), .test_en(1'b0), .gclk(mclk));
  end else begin : g_raw
    assign mclk = clk;
  end

  if (MACRO != 0) begin : g_macro
    ccv_common_sram_1rw #(.W(W), .D(D), .DATA_W(DW), .BIST_GROUP(GROUP)) u_sram (
      .clk(mclk), .ce, .we, .addr, .wdata, .rdata);
    ccv_common_rf_1r1w_be #(.W(W2), .D(D2), .BIST_GROUP(GROUP)) u_rf (
      .clk(mclk), .re(re2), .raddr(raddr2), .rdata(rdata2),
      .we(we2), .waddr(waddr2), .wdata(wdata2), .wmask(wmask2));
  end else begin : g_flops
    // The same arrays as flops: ccv_common_sram_1rw's and _rf_1r1w_be's bodies.
    logic [W-1:0]  mem_q [D];
    logic [W-1:0]  rdata_q;
    logic [AW-1:0] raddr_q;
    logic          rd_pend_q;
    logic [W2-1:0] mem2_q [D2];
    logic [W2-1:0] rdata2_q;
    logic           wr_en, rd_en, rd_done_en;
    assign wr_en = ce & we;
    assign rd_en = ce & ~we;
    assign rd_done_en = rd_pend_q;
    logic           wr2_en, rd2_en;
    assign wr2_en = we2;
    assign rd2_en = re2;
    always_ff @(posedge clk) begin
      if (wr_en) mem_q[addr] <= wdata;
    end
    always_ff @(posedge clk) begin
      rd_pend_q <= rd_en;
    end
    always_ff @(posedge clk) begin
      if (rd_en) raddr_q <= addr;
    end
    always_ff @(posedge clk) begin
      if (rd_done_en) rdata_q <= mem_q[raddr_q];
    end
    always_ff @(posedge clk) begin
      if (wr2_en) begin
        for (int b = 0; b < W2 / 8; b++) begin
          if (wmask2[b]) mem2_q[waddr2][b*8 +: 8] <= wdata2[b*8 +: 8];
        end
      end
    end
    always_ff @(posedge clk) begin
      if (rd2_en) rdata2_q <= mem2_q[raddr2];
    end
    assign rdata = rdata_q;
    assign rdata2 = rdata2_q;
  end

  // -- read data into logic, into a flop -----------------------------------
  // Each bit j of a fold is the XOR of bit j of every 16-bit slice, a
  // reduction (a balanced tree), not a chain.
  logic [15:0] rd, rd2, rmul;
  for (genvar j = 0; j < 16; j++) begin : g_fold
    logic [W/16-1:0]  col;
    logic [W2/16-1:0] col2;
    for (genvar k = 0; k < W / 16; k++) begin : g_k
      assign col[k] = rdata[k*16 + j];
    end
    for (genvar k = 0; k < W2 / 16; k++) begin : g_k2
      assign col2[k] = rdata2[k*16 + j];
    end
    assign rd[j]  = ^col;
    assign rd2[j] = ^col2;
  end
  assign rmul = rd * rdata[W-1 -: 16];
  logic  [15:0] rd_use;
  assign rd_use = DEEP_RD != 0 ? rmul :
                        FOLD_RD != 0 || MACRO == 0 ? rd : rdata[15:0];
  logic         acc_en, acc2_en, out_en;
  assign acc_en = rv_q;
  assign acc2_en = rv2_q;
  assign out_en = o_v_q;

  always_ff @(posedge clk) begin
    if (acc_en) acc_q <= {acc_q[14:0], ~acc_q[15]} ^ rd_use;
  end
  always_ff @(posedge clk) begin
    if (acc2_en) acc2_q <= {acc2_q[14:0], ~acc2_q[15]} ^ rd2;
  end
  always_ff @(posedge clk) begin
    if (out_en) out_q <= acc_q ^ acc2_q;
  end

  assign out_v = o_v_q;
  assign out_d = out_q;
endmodule
