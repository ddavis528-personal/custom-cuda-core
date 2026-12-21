//===-- bad_copy.sv - lint fixture for a declared copy (EI-43) ----------===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 (declared feedback)
//
// Every violation is intentional. tools/check-1d.sh fails if any stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// o_cy02h reads g_cy03h back through a declared, verified loop. Each c*
// register is declared a copy of a loop register, and each is refused, one
// condition each: cd's next value is not o_cy02h's; ce is written under an
// if that o_cy02h is not; cf lists reads of its own; cu's declaration is
// not an architect's; cs carries another stage; cn copies nl_cy02h, whose
// own declared read closes no loop; cx copies g_cy03h, which declares no
// reads; ck is written twice, its original once. The refused copies' stage
// skips stay reported (cd's is checked).
//===----------------------------------------------------------------------===//

module reference_cpy (
  input  logic       reference_core_clk,
  input  logic       in_cy01h,
  input  logic       en_cy01h,
  output logic [9:0] out_cy03h
);
  logic o_cy02h, g_cy03h, s_cy03h, nl_cy02h;
  logic cd_cy02h, ce_cy02h, cf_cy02h, cu_cy02h, cn_cy02h, cx_cy02h, ck_cy02h;
  logic cs_cy03h;
  always_ff @(posedge reference_core_clk) begin
    o_cy02h  <= in_cy01h & ~g_cy03h;
    cd_cy02h <= in_cy01h | ~g_cy03h;
    cf_cy02h <= in_cy01h & ~g_cy03h;
    cu_cy02h <= in_cy01h & ~g_cy03h;
    cs_cy03h <= in_cy01h & ~g_cy03h;
    if (en_cy01h) ce_cy02h <= in_cy01h & ~g_cy03h;
  end
  always_ff @(posedge reference_core_clk) begin
    g_cy03h  <= o_cy02h;
    cx_cy02h <= o_cy02h;
  end
  always_ff @(posedge reference_core_clk) begin
    s_cy03h  <= in_cy01h;
  end
  always_ff @(posedge reference_core_clk) begin
    nl_cy02h <= in_cy01h & s_cy03h;
    cn_cy02h <= in_cy01h & s_cy03h;
  end
  always_ff @(posedge reference_core_clk) begin
    ck_cy02h <= in_cy01h & ~g_cy03h;
    ck_cy02h <= in_cy01h & ~g_cy03h;
  end
  assign out_cy03h = {g_cy03h, cd_cy02h, ce_cy02h, cf_cy02h, cu_cy02h, cs_cy03h,
                      cn_cy02h, cx_cy02h, ck_cy02h, nl_cy02h};
endmodule
