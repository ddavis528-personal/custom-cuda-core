// Provokes: Drivers conflicting with a constant
// Slang: multiple conflicting drivers (slang folds the tie-off into one net)
// A net tied off and driven as well: the same fault as two drivers.
// ccv-lint: exempt CCV-L31 -- a shim fixture: the fault it provokes is a net tied off and driven, which needs a net type (IN, 2026-12-12)
module ys_const (
  input  logic a,
  output logic y
);
  wire w;
  assign w = a;
  assign w = 1'b0;
  assign y = w;
endmodule
