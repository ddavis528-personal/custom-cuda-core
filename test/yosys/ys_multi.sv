// Provokes: multiple conflicting drivers
// Slang: multiple conflicting drivers
// Two drivers on one net: the netlist keeps both and resolves neither.
// ccv-lint: exempt CCV-L31 -- a shim fixture: the fault it provokes is two drivers on one net, which needs a net type (IN, 2026-12-12)
module ys_multi (
  input  logic a,
  input  logic b,
  output logic y
);
  wire w;
  assign w = a;
  assign w = b;
  assign y = w;
endmodule
