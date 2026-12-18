//===-- bad_table4.sv - lint fixture for one-hot row selects ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 (declared table; OA 717 (c))
//
// Every violation is intentional. tools/check-1d.sh fails if any stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// reference_ohn's declaration names no "onehot"; reference_oha's assertion
// is no $onehot0; reference_ohc's declared control is named nowhere;
// reference_ohx selects by "rh_cy01h[r] & rv_cy01h", no single-bit select,
// so its index stays the row number.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_ohn (
  input  logic        reference_core_clk,
  input  logic        ref_rst_r00h,
  input  logic        we_in_cy02h,
  input  logic [4:0]  wi_in_cy02h,
  input  logic [5:0]  wd_in_cy02h,
  input  logic [4:0]  ri_in_cy00h,
  output logic [5:0]  rd_out_cy02h
);
  logic       we_cy03h;
  logic [4:0] wi_cy03h;
  logic [5:0] wd_cy03h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy03h <= 1'b0;
    else              we_cy03h <= we_in_cy02h;
    wi_cy03h <= wi_in_cy02h;
    wd_cy03h <= wd_in_cy02h;
  end

  logic [5:0] park_cy04h [32];
  always_ff @(posedge reference_core_clk) begin
    if (we_cy03h) park_cy04h[wi_cy03h] <= wd_cy03h;
  end

  // The read's row, one-hot: rh_cy01h[r] selects row r.
  logic [31:0] rh_cy01h;
  logic        rv_cy01h;
  always_ff @(posedge reference_core_clk) begin
    rh_cy01h <= 32'(1) << ri_in_cy00h;
    rv_cy01h <= |ri_in_cy00h;
  end
  logic [5:0] rd_cy01h;
  always_comb begin
    rd_cy01h = 6'd0;
    for (int r = 0; r < 32; r++) begin
      if (rh_cy01h[r]) rd_cy01h = rd_cy01h | park_cy04h[r];
    end
  end
  always_ff @(posedge reference_core_clk) rd_out_cy02h <= rd_cy01h;

  logic       we_cy04h;
  logic [4:0] wi_cy04h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy04h <= 1'b0;
    else              we_cy04h <= we_cy03h;
    wi_cy04h <= wi_cy03h;
  end
  `CCV_ASSERT(park_no_rd_at_wr, !((we_cy03h && rh_cy01h[wi_cy03h]) || (we_cy04h && rh_cy01h[wi_cy04h])))
  `CCV_ASSERT(rh_onehot, $onehot0(rh_cy01h))
endmodule

module reference_oha (
  input  logic        reference_core_clk,
  input  logic        ref_rst_r00h,
  input  logic        we_in_cy02h,
  input  logic [4:0]  wi_in_cy02h,
  input  logic [5:0]  wd_in_cy02h,
  input  logic [4:0]  ri_in_cy00h,
  output logic [5:0]  rd_out_cy02h
);
  logic       we_cy03h;
  logic [4:0] wi_cy03h;
  logic [5:0] wd_cy03h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy03h <= 1'b0;
    else              we_cy03h <= we_in_cy02h;
    wi_cy03h <= wi_in_cy02h;
    wd_cy03h <= wd_in_cy02h;
  end

  logic [5:0] park_cy04h [32];
  always_ff @(posedge reference_core_clk) begin
    if (we_cy03h) park_cy04h[wi_cy03h] <= wd_cy03h;
  end

  // The read's row, one-hot: rh_cy01h[r] selects row r.
  logic [31:0] rh_cy01h;
  logic        rv_cy01h;
  always_ff @(posedge reference_core_clk) begin
    rh_cy01h <= 32'(1) << ri_in_cy00h;
    rv_cy01h <= |ri_in_cy00h;
  end
  logic [5:0] rd_cy01h;
  always_comb begin
    rd_cy01h = 6'd0;
    for (int r = 0; r < 32; r++) begin
      if (rh_cy01h[r]) rd_cy01h = rd_cy01h | park_cy04h[r];
    end
  end
  always_ff @(posedge reference_core_clk) rd_out_cy02h <= rd_cy01h;

  logic       we_cy04h;
  logic [4:0] wi_cy04h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy04h <= 1'b0;
    else              we_cy04h <= we_cy03h;
    wi_cy04h <= wi_cy03h;
  end
  `CCV_ASSERT(park_no_rd_at_wr, !((we_cy03h && rh_cy01h[wi_cy03h]) || (we_cy04h && rh_cy01h[wi_cy04h])))
  `CCV_ASSERT(rh_onehot, $onehot(rh_cy01h) || rh_cy01h == '0)
endmodule

module reference_ohc (
  input  logic        reference_core_clk,
  input  logic        ref_rst_r00h,
  input  logic        we_in_cy02h,
  input  logic [4:0]  wi_in_cy02h,
  input  logic [5:0]  wd_in_cy02h,
  input  logic [4:0]  ri_in_cy00h,
  output logic [5:0]  rd_out_cy02h
);
  logic       we_cy03h;
  logic [4:0] wi_cy03h;
  logic [5:0] wd_cy03h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy03h <= 1'b0;
    else              we_cy03h <= we_in_cy02h;
    wi_cy03h <= wi_in_cy02h;
    wd_cy03h <= wd_in_cy02h;
  end

  logic [5:0] park_cy04h [32];
  always_ff @(posedge reference_core_clk) begin
    if (we_cy03h) park_cy04h[wi_cy03h] <= wd_cy03h;
  end

  // The read's row, one-hot: rh_cy01h[r] selects row r.
  logic [31:0] rh_cy01h;
  logic        rv_cy01h;
  always_ff @(posedge reference_core_clk) begin
    rh_cy01h <= 32'(1) << ri_in_cy00h;
    rv_cy01h <= |ri_in_cy00h;
  end
  logic [5:0] rd_cy01h;
  always_comb begin
    rd_cy01h = 6'd0;
    for (int r = 0; r < 32; r++) begin
      if (rh_cy01h[r]) rd_cy01h = rd_cy01h | park_cy04h[r];
    end
  end
  always_ff @(posedge reference_core_clk) rd_out_cy02h <= rd_cy01h;

  logic       we_cy04h;
  logic [4:0] wi_cy04h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy04h <= 1'b0;
    else              we_cy04h <= we_cy03h;
    wi_cy04h <= wi_cy03h;
  end
  `CCV_ASSERT(park_no_rd_at_wr, !((we_cy03h && rh_cy01h[wi_cy03h]) || (we_cy04h && rh_cy01h[wi_cy04h])))
  `CCV_ASSERT(rh_onehot, $onehot0(rh_cy01h))
endmodule

module reference_ohx (
  input  logic        reference_core_clk,
  input  logic        ref_rst_r00h,
  input  logic        we_in_cy02h,
  input  logic [4:0]  wi_in_cy02h,
  input  logic [5:0]  wd_in_cy02h,
  input  logic [4:0]  ri_in_cy00h,
  output logic [5:0]  rd_out_cy02h
);
  logic       we_cy03h;
  logic [4:0] wi_cy03h;
  logic [5:0] wd_cy03h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy03h <= 1'b0;
    else              we_cy03h <= we_in_cy02h;
    wi_cy03h <= wi_in_cy02h;
    wd_cy03h <= wd_in_cy02h;
  end

  logic [5:0] park_cy04h [32];
  always_ff @(posedge reference_core_clk) begin
    if (we_cy03h) park_cy04h[wi_cy03h] <= wd_cy03h;
  end

  // The read's row, one-hot: rh_cy01h[r] selects row r.
  logic [31:0] rh_cy01h;
  logic        rv_cy01h;
  always_ff @(posedge reference_core_clk) begin
    rh_cy01h <= 32'(1) << ri_in_cy00h;
    rv_cy01h <= |ri_in_cy00h;
  end
  logic [5:0] rd_cy01h;
  always_comb begin
    rd_cy01h = 6'd0;
    for (int r = 0; r < 32; r++) begin
      if (rh_cy01h[r] & rv_cy01h) rd_cy01h = rd_cy01h | park_cy04h[r];
    end
  end
  always_ff @(posedge reference_core_clk) rd_out_cy02h <= rd_cy01h;

  logic       we_cy04h;
  logic [4:0] wi_cy04h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) we_cy04h <= 1'b0;
    else              we_cy04h <= we_cy03h;
    wi_cy04h <= wi_cy03h;
  end
  `CCV_ASSERT(park_no_rd_at_wr, !((we_cy03h && rh_cy01h[wi_cy03h]) || (we_cy04h && rh_cy01h[wi_cy04h])))
  `CCV_ASSERT(rh_onehot, $onehot0(rh_cy01h))
endmodule

`undef CCV_CLK
`undef CCV_RST
