# Wrong-path fetch in the skeleton (FI-7 (1), TI-860; docs/coverage.md item 1)

Goal: FET fetches past a branch it mispredicts; those instructions flow
(decode, rename, maybe issue/execute) until the redirect squashes them, and
none retires or writes memory. Today the FET stub stops at such a branch
(Warp::await_redirect) because no oracle record exists for the wrong path.

Plan, in stages (each builds and passes every kernel before the next):
1. Identity: schema/events.json uid_layout class "wrong": 3 (2-bit class,
   value 3 free). seq = warpSeq(orc, wrong-path counter), so lookups never
   alias a real record. Stub::rec() (stub.h ~1022) returns nullptr WITHOUT
   failing for class wrong; recOrWrong() helper; every interface channel that
   carries "instr" also allows "wrong" (id_classes; gen-skel's class map).
2. FET stub: on a mispredicted branch, instead of await_redirect, keep
   fetching the predicted (not-taken) path from memory, stamping class-wrong
   ids, deducting slots from ops.json slotsOf via kOpEnc decode of the bytes
   (no record), until the redirect lands; bin wrong_path_fetched.
3. DEC stub: for class wrong, decode the word with encOfWord/encField (TI-855)
   into the uop fields (operands from field masks), crack to slots, no oracle
   compare; no row -> F-ILLEGAL fault uop.
4. Every lookup site (kernel.cpp ~15, miu_block 5, rcu_block 3, dcu_block 1;
   the last three are MI/RI/DI's files: ask each owner, or have rec() return
   null and confirm each site tolerates it). A wrong uop that executes must
   still complete (done) or be drained by the kill; checked: lanes compute
   nothing checked, MIU sends no store to memory, RCU writes only its pdst.
5. Checks/controls: retire-order check names a wrong uop that retires
   (--break wrong-path-retire); final memory compare names a wrong store
   (--break wrong-path-store). Bins wrong_path_fetched/_renamed/_discarded.
   FI's interim no-wrong-path mode (FA F15 (13)) is deleted after this.
Risk: OOE model (OI) and RCU model (RI) see wrong uops for the first time:
run every kernel on models and stubs; ring OI/RI/MI/DI with the identity rule.
