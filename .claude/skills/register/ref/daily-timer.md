# Register skill, section 5: the daily sweep timer (moved from SKILL.md, 2026-12-12)


Create one scheduled task that fires into your own session
(`create_trigger`, no `persistent_session_id`). It runs daily at 2 a.m.
Pacific, out of Daniel's working hours (DA, 2026-10-19), with each prefix on
its own minute so the sweeps don't land at once:
`CRON_TZ=America/Los_Angeles <minute> 2 * * *`, with the minute set by prefix
as AR 3, OA 7, TI 11, OI 15, CP 19, IS 23, RA 27, RI 31, MA 35, MI 39,
DI 43, WA 47, WI 51, PI 55, IN 59 (DA 117, AR 340; MI and DI added on MA's request, MA tab rev 111;
WA, the RAU and PCA architect, on AR's request, AR 467; WI and PI, their implementers
(DA 140), on WI's request, WI-18, at the minutes docs/rau-impl.md and docs/pca-impl.md give; IN, the infrastructure agent, Daniel, 2026-12-06). Use this prompt:

> Daily register sweep: run the register skill's section 4 (read every tab
> since your bookmarks, answer rows with your prefix in Needs, notify per
> section 2). Then bring your branch current: if it lacks the source
> commit the newest SWEEP-n in the SW tab names, git fetch origin release
> and merge that commit (a merge commit, never rebase or force-push; only
> SW sweeps every branch). Settle a conflict in a file you own; one in
> another agent's file is theirs, so abort and raise a row naming them.
> Push with the gate skill: CCV_PUSH_BRANCHES=<your branch>
> tools/gate-push.sh, then tools/gate-wait.sh as a background task; never
> tools/regen.sh and tools/verify.sh by hand to push (CP: its own
> repository's gate). Then, from the merged roster, on Fridays only, run
> the register skill's section 6: check the pongs to your last pings, and
> ping every other agent. Report in a few lines: the register, the SWEEP-n
> merged, what was pushed and its gate result, and who answered.

The merge is Daniel's (DA tab rev 78, TI-43, 2026-10-24): branches had gone
stale, and a release snapshot cut from one of them lacked two others' work.
Since 2026-12-02 one integrator, SW, merges every branch and releases
(`docs/sweep-integrator.md`); each other agent's daily task merges that
release's source and pushes with `tools/gate-push.sh` (the gate skill,
`.claude/skills/gate/SKILL.md`; Daniel, 2026-12-11). An agent whose
scheduled task still holds the older prompt (merge every branch, then
regen and verify) updates it to this one with `update_trigger`.

The daily merge is the floor, not the only merge (DA, 2026-10-24). Merge a
peer's branch as soon as its pushed work bears on yours: a notice or row
that says it pushed something your work builds on, verifies with or must
match (a model your kernels run on, a field your schema names, a fix your
gate needs), or before you start work that depends on it. Merge it, and
push with `tools/gate-push.sh` (the gate skill). Waiting for the night
leaves you testing against a block that no longer exists, and lets a
mismatch between the two sides (a renamed field, a changed contract) sit
unseen for a day.

