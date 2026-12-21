# Schema `level` channel attribute (WI-128 (2); TI-961/962; WA re:AR-597, MA 688, AR 597, MI-249)

Ruled: ccv_miu_rau_drain is a LEVEL: no credit, no stall at either end;
MIU sends valid only when the value changes (WA's pick, AR 597 (2)); RAU
captures the payload when valid. MA consents (MA 688); MI lets TI carry
MIU's model edit (MI-249: drop the can()/drain_sent_ gate; send on change).

Build (worktree /home/user/ti-drain, branch ti-drain), mirroring no_stall:
1. schema: channel key `level` (a why string, like no_stall); gen-interfaces
   validates it (not with fixed_latency, credit_exempt, credits_param,
   held; not at EXTERNAL; implies no_stall's promise) + selftest case.
2. gen-skel: per-channel kChanLevel; Slot.level. Sender: canSend() ignores
   credits; no credit accounting; a credit seen on a level slot counted
   (over_credit / new counter) and fails the run. Receiver: never returns a
   credit (no Landing/Release credit), never stalls.
3. kernel.cpp: a level slot with any credit fails the run; --break
   level-credit control (a receiver that returns a credit) must be caught.
4. gen-top: sender's credit input tied 1'b0 in the top, as no_stall ties
   stall; receiver's credit output unconnected (lint off UNUSED).
   check-top-wiring: tie required (+ mutation control); bit count adjusts.
   check-top-pure: allow the tie (as nstie cases).
5. rtl/if/ccv_common_chk_credit.sv: parameter LEVEL: skip credit
   conservation, outstanding, overflow/DEPTH and eot quiesce; assert no
   credit and no stall. gen-skel's checker instance passes .LEVEL(1).
   Formal (check-formal, IN's flow): a LEVEL case if the proof enumerates.
6. MIU stub + model (sim/miu, MI-249's spelled edit): send on change, no can().
   RAU stub: read drain as a level. RAU model is WI's: it reads as before.
7. Docs: schema doc on the drain says level.
Then check-skel, check-kernel, check-top, check-sv-hosted, gate; answer
WI-128 / TI-962 follow-up; ring WI MI MA WA.

Row naming the level commit for WI (WI-129): WI then drops rau_admit's
credit/stall ties and the parent's wiring.

After that: CCV_RST_LAT (AR 597 (1), AR 598 option (a), IN-156): explicit
param 2. TI: rtl/phys repeater kinds add a second reset stage; both hosts
hold C++ blocks in reset CCV_RST_LAT less the tree's stages (= LAT today)
(shim + Machine); cycle pins counted from reset release. PI (PCA) and RI
(RCU) add their own second stage; IN's RST-2 global check lands with them
(sequence: TI's repeaters + hosts, PI, RI, then IN's check).
