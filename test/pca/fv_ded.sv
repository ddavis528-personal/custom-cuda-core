// pca_eng's code check (test/pca/run-formal.sh, the ded target): the
// double-error stop that pca_eng takes from the word's parity is one the
// SECDED fix also calls ded (docs/pca-rtl-partition.md, Q12).
//
// pca_eng drops a restore (ue_now, F4) on its own early term, a nonzero
// syndrome with the word's parity even (pden in pca_eng.sv, a stage before
// the fix), and raises the ECC event from the fix's ded a stage later. The
// decode miter (fv_eng, FV_READ) proves each equal to a one-stage decode of
// the macro's word; this proves that the two agree, so a read dropped is
// always one counted as uncorrectable. It is a fact of the code alone, for
// every 137-bit word: one slice, since every slice of pca_eng instantiates
// the same two modules at the same K. Proved combinationally (no flops).
//
// FV_DED_NO_PARITY drops the parity term: the claim is then false (a single
// error has a nonzero syndrome and is sec, not ded), and the check must find
// the word that shows it.
module fv_ded #(
  localparam int K = 128, R = 9, SW = K + R
) (
  input logic [SW-1:0] w        // the word, free
);
  logic [R-1:0] syn;
  logic [K-1:0] q;
  logic sec, ded;
  ccv_common_secded_syn #(.K(K)) u_syn (
    .data (w[K-1:0]),
    .chk  (w[K +: R]),
    .syn  (syn)
  );
  ccv_common_secded_fix #(.K(K)) u_fix (
    .data (w[K-1:0]),
    .syn  (syn),
    .q    (q),
    .sec  (sec),
    .ded  (ded)
  );
  logic pde;                    // pca_eng's term, as pden_cp02h writes it
`ifdef FV_DED_NO_PARITY
  assign pde = syn != '0;
`else
  assign pde = (syn != '0) & !(^w);
`endif
  always_comb begin
    ded_code: assert (!pde || ded);
  end
endmodule
