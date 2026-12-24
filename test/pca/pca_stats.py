#!/usr/bin/env python3
"""PCA's restore and demotion statistics, from its ports and its events.

WA rev 81 (L7): one script computes bank_stall (re:PI-2 (D3)),
restore_bank_turn, max_write_wait, cmd_to_done and valid_to_credit for both
hosts, from the ports and the READ, WRITE and KILL_DROP events. The model's
own counts in its result file (CCV_PCA_STATS) must match the script's on
every M0 run, which checks the script too.

Inputs:
  --vcd FILE    the PCA instance's ports, one sample a cycle
                (ccv-skel --port-dump u_pca=FILE; sim/skel/portdump.h)
  --events FILE the block's events, "t NAME a b c" a line (CCV_PCA_EVLOG;
                the RTL's CCV_TRACE events once Phase 2 has them, L4)
  --stats FILE  optional: the model's result file; every stat must match
  --loop MODE   the credit loop the run used, REG_LATE or COMB (L5); by
                default the form params/links.json declares for PCA's
                sending end (credit_form, pca_rcu_mig@pca; WA re:PI-15),
                REG_LATE with no entry
  --r5/--no-r5  whether the run had R5 on (no row-0 read in its command's
                landing cycle); by default as the model has it, on unless
                CCV_PCA_R5=0
  --rx/--no-rx  whether the run had R1's receive stage (Config::rx): a row
                is writable from the cycle after it lands, or after its
                command's cycle if it landed by then (Q2); by default as
                the model has it, on unless CCV_PCA_RX=0

Time. Sample c of the dump is the ports in cycle c, and a valid leads its
payload by a cycle. The block reads an input the cycle after its valid
reaches the port. It decides each cycle a cycle ahead (the RTL's flops; in
the skeleton the model's look-ahead, TI-827 (c)), so its output valid shows
in the cycle it decided it, and the credits it holds in cycle u are those
in the count by the end of cycle u - 1. A command's credit goes back the
cycle it lands (the receive slot), not when the block takes it, so the
take is its PCA_TAKE_CMD event, checked against the commands on the port
in order. The events carry the block's own cycle. Everything below is in
the block's cycle.

The definitions, as the PCA tab and the model have them:
  cmd_to_done      per restore done: the done's cycle less the cycle its
                   command was taken (the n-th PCA_TAKE_CMD is the n-th
                   command on ccv_rau_pca_mig).
  valid_to_credit  per restore with a row sent: the cycle its last row's
                   credit is in the count, less its row 0's send (B5).
  bank_stall       per demotion write: the cycles it waited for its bank
                   since its row was the receiver's head with its command
                   taken (D3), less a kill's K+1 and K+2, which write
                   nothing (PI-26); summed over the run.
  max_write_wait   the largest of those waits, each counted from the end
                   of the last kill bubble inside it.
  restore_bank_turn  a cycle in which a restore's read waits only because
                   its bank was accessed the cycle before (B8): the read is
                   the restore's next, the reader may read (credits held
                   at the cycle's start, R3; no kill_valid the cycle
                   before, R4b; no known ue; under R5 not row 0's command's
                   landing cycle), and the bank was read or written the
                   cycle before. A restore a ue stops between two reads
                   counts its next row's waits up to the cycle the ue is
                   known, though that read never comes.
Not modelled: row 0's wait for a credit on ccv_pca_fet_mig (one divergence
message a restore, at depth 4, never binds in a run so far); a run where it
did would show as a turn the script counts and the model does not.
Consistency, beside the stats: every demotion row taken is a PCA_WRITE or a
dead warp's PCA_KILL_DROP in its cycle, and every PCA_WRITE is a row taken.
The second host: the SV top writes no port dump of a C++ block; PCA's RTL
wrapper writes one in this format in Phase 2, as RCU's does
(test/rcu/ccv_rcu_svh.sv), with the RTL's events.
Exit 0 when every stat matches (or no --stats), 1 on a mismatch, 2 on bad
input. --json prints the script's stats.
"""
import argparse
import json
import os
import re
import sys

DEPTH = 4          # CCV_CREDIT_DEPTH (params/ccv_params.json)
READ_AHEAD = 2     # the restore skid, kSkid (PCA tab, Structures)
ROWS = 17          # CCV_MIGRATION_CYCLES: 16 GPR rows and the predicate row
DROP_PIPE = 2      # PCA_KILL_DROP's code for a row read and not sent
DROP_ROW = 3       # ... for a dead warp's demotion row (or its restore command)

WANT = {
    "kill_valid", "kill_warp_mask", "kill_epoch",
    "rau_pca_mig_valid", "rau_pca_mig_payload", "rau_pca_mig_credit",
    "rcu_pca_mig_valid", "rcu_pca_mig_payload", "rcu_pca_mig_credit",
    "pca_rcu_mig_valid", "pca_rcu_mig_payload", "pca_rcu_mig_credit",
    "pca_rau_mig_done_valid", "pca_rau_mig_done_payload",
}


def layouts(root):
    """Each channel's fields, {field: (lsb, width)}, from the skeleton's
    generated wiring (written from schema/interfaces.json)."""
    with open(os.path.join(root, "sim/generated/ccv_skel_wiring.h")) as f:
        text = f.read()
    out = {}
    for ch in ("ccv_rau_pca_mig", "ccv_rcu_pca_mig", "ccv_pca_rcu_mig", "ccv_pca_rau_mig_done"):
        m = re.search(r"kF_%s\[\] = \{(.*?)\};" % ch, text, re.S)
        if not m:
            sys.exit("pca_stats: no field table for %s in sim/generated/ccv_skel_wiring.h" % ch)
        out[ch[4:]] = {n: (int(l), int(w)) for n, l, w in re.findall(r'\{"(\w+)", (\d+), (\d+),', m.group(1))}
    return out


def read_vcd(path):
    """Each wanted port's value in every cycle (sample c at time 10c), as
    integers."""
    ids, cur, rows = {}, {}, []
    with open(path) as f:
        header = True
        t_now = None
        for line in f:
            line = line.strip()
            if not line:
                continue
            if header:
                if line.startswith("$var"):
                    p = line.split()
                    if p[4] in WANT:
                        ids[p[3]] = p[4]
                        cur[p[4]] = 0
                elif line.startswith("$enddefinitions"):
                    header = False
                    missing = WANT - set(cur)
                    if missing:
                        sys.exit("pca_stats: %s: no %s" % (path, ", ".join(sorted(missing))))
                continue
            ch = line[0]
            if ch == "#":
                t = int(line[1:])
                if t_now is not None and t_now % 10 == 0:
                    rows.append(dict(cur))
                t_now = t
                continue
            if ch == "$":
                continue
            if ch in "bB":
                val, vid = line[1:].split()
                if vid in ids:
                    v = val.translate(XZ)
                    cur[ids[vid]] = int(v, 2) if v else 0
            elif line[1:] in ids:
                cur[ids[line[1:]]] = 1 if ch == "1" else 0
        if t_now is not None and t_now % 10 == 0:
            rows.append(dict(cur))
    return rows


XZ = str.maketrans("xXzZ", "0000")


def read_events(path):
    ev = []
    with open(path) as f:
        for line in f:
            p = line.split()
            if len(p) >= 2:
                ev.append((int(p[0]), p[1], [int(x) for x in p[2:]]))
    return ev


def compute(samples, events, lay, comb=False, r5=False, rx=False):
    rx = int(rx)
    def fld(ch, pay, name):
        lsb, w = lay[ch][name]
        return (pay >> lsb) & ((1 << w) - 1)
    n = len(samples)
    # Inputs: the block's cycle is the sample's + 1; outputs: the sample's own
    # (the block decides a cycle ahead); a credit it sends: the sample's - 1.
    cmds, cmd_takes = [], []          # (cycle, warp, dir, place), cycle
    rows_in, row_takes = [], []
    sends, cred_home = [], []
    dones, kills = [], []
    for c, s in enumerate(samples):
        # A channel's valid leads its payload by a cycle (RST-1).
        nx = samples[c + 1] if c + 1 < n else s
        if s["rau_pca_mig_valid"]:
            p = nx["rau_pca_mig_payload"]
            cmds.append((c + 1, fld("rau_pca_mig", p, "warp_id"), fld("rau_pca_mig", p, "direction"),
                         fld("rau_pca_mig", p, "pca_place")))
        if s["rau_pca_mig_credit"]:
            cmd_takes.append(c)   # sent as the command lands, not at its take
        if s["rcu_pca_mig_valid"]:
            p = nx["rcu_pca_mig_payload"]
            rows_in.append((c + 1, fld("rcu_pca_mig", p, "warp_id"), fld("rcu_pca_mig", p, "mig_row")))
        if s["rcu_pca_mig_credit"]:
            row_takes.append(c - 1)
        if s["pca_rcu_mig_valid"]:
            p = nx["pca_rcu_mig_payload"]
            sends.append((c, fld("pca_rcu_mig", p, "warp_id"), fld("pca_rcu_mig", p, "mig_row")))
        if s["pca_rcu_mig_credit"]:
            cred_home.append(c)
        if s["pca_rau_mig_done_valid"]:
            p = nx["pca_rau_mig_done_payload"]
            dones.append((c, fld("pca_rau_mig_done", p, "warp_id"), fld("pca_rau_mig_done", p, "direction"),
                          fld("pca_rau_mig_done", p, "ue")))
        if s["kill_valid"]:   # its mask and epoch a cycle behind, as a payload
            kills.append((c + 1, nx["kill_warp_mask"]))
    if len(cmd_takes) > len(cmds) or len(row_takes) > len(rows_in) or len(cred_home) > len(sends):
        sys.exit("pca_stats: more credits back than messages on a channel")

    # The credits on ccv_pca_rcu_mig in the block's count, in landing order
    # (RA 193): the k-th credit back is home from home_at[k-1] on.
    # A credit sampled in c lands in c + 1 and is in the block's count from
    # its next decision, made in c + 1 for cycle c + 2 (c + 1 for c + 2 at
    # COMB, which spends a credit the cycle it lands).
    lag = 0 if comb else 1
    home_at = [c + 1 + lag for c in cred_home]

    def home(t):   # credits in the count in cycle t
        lo, hi = 0, len(home_at)
        while lo < hi:
            mid = (lo + hi) // 2
            if home_at[mid] <= t:
                lo = mid + 1
            else:
                hi = mid
        return lo

    # R3: the read decision sees only the credits held at the cycle's start,
    # a credit landing in it counting from the next, at either loop. The
    # block decides core cycle u a skeleton cycle early (its look-ahead, so
    # its outputs are on the RTL's wire cycle; TI-827 (c)), from the credits
    # in its view at the end of skeleton cycle u - 1: a credit sampled in c
    # lands in c + 1 and is held from core cycle c + 2.
    held_at = [c + 2 for c in cred_home]

    def held(t):
        lo, hi = 0, len(held_at)
        while lo < hi:
            mid = (lo + hi) // 2
            if held_at[mid] <= t:
                lo = mid + 1
            else:
                hi = mid
        return lo

    # B1's credits are those held less this cycle's send, but a send the
    # credit landing now pays for (COMB) leaves the held ones whole: the
    # model's min(avail after the sends, rcu_cred), the RTL's x (pca_eng,
    # eng_b1_ahead). One more credit in cycle t when one lands then and a
    # row goes out then (OI-480).
    sent_at = set(c for c, *_ in sends)

    def landing_spent(t):
        return 1 if home(t) > held(t) and t in sent_at else 0

    def first_home(seq):   # the cycle the seq-th credit is in the count
        return home_at[seq - 1] if seq <= len(home_at) else None

    # Commands, with the cycle each was taken: the n-th PCA_TAKE_CMD takes
    # the n-th command on the port, of its warp and direction.
    ev_takes = [(t, a[0], a[1]) for t, name, a in events if name == "PCA_TAKE_CMD"]
    if len(ev_takes) > len(cmds) or len(ev_takes) > len(cmd_takes):
        sys.exit("pca_stats: %d PCA_TAKE_CMD events, %d commands landed, %d credited"
                 % (len(ev_takes), len(cmds), len(cmd_takes)))
    for i, (t, w, d) in enumerate(ev_takes):
        if (w, d) != cmds[i][1:3] or t < cmds[i][0]:
            sys.exit("pca_stats: PCA_TAKE_CMD %d (warp %d dir %d, cycle %d) is not command %d on the port "
                     "(warp %d dir %d, landed %d)" % (i, w, d, t, i, cmds[i][1], cmds[i][2], cmds[i][0]))
    taken = [(ev_takes[i][0],) + cmds[i][1:] for i in range(len(ev_takes))]

    # ---- cmd_to_done and valid_to_credit -------------------------------------
    st = {"cmd_to_done": [], "valid_to_credit": []}
    kill_at = {}   # warp -> cycles its kills were taken
    for t, m in kills:
        for w in range(32):
            if m >> w & 1:
                kill_at.setdefault(w, []).append(t)

    def killed_between(w, a, b):   # a kill taken in [a, b]
        return any(a <= t <= b for t in kill_at.get(w, []))

    # The restores, in send order: a warp's row 0 starts one.
    restores = []
    open_by_warp = {}
    for seq, (t, w, r) in enumerate(sends, 1):
        if r == 0:
            open_by_warp[w] = {"warp": w, "t_first": t, "last_seq": seq, "rows": 1}
            restores.append(open_by_warp[w])
        elif w in open_by_warp:
            open_by_warp[w]["last_seq"] = seq
            open_by_warp[w]["rows"] += 1
    for rs in restores:
        t_home = first_home(rs["last_seq"])
        rs["credited"] = t_home
        # A kill taken the cycle row 0 is on the wire cuts the restore too:
        # the row was decided a cycle ahead, before the kill (SW-14). The
        # cycles are the port's kill_valid; the model takes a kill at k+1
        # (its entry flops), so one at t_home comes after the last credit
        # is counted and does not cut the restore (TI-977).
        if t_home is None or killed_between(rs["warp"], rs["t_first"], t_home - 1):
            continue
        # A restore cut short by a ue is credited too; one cut by a kill is not.
        st["valid_to_credit"].append(t_home - rs["t_first"])
    for t, w, d, ue in dones:
        if d != 1:
            continue
        t_cmd = None
        for tc, cw, cd, _ in taken:
            if cw == w and cd == 1 and tc <= t:
                t_cmd = tc
        if t_cmd is None:
            sys.exit("pca_stats: a restore done of warp %d in cycle %d with no command" % (w, t))
        st["cmd_to_done"].append(t - t_cmd)

    # ---- demotion writes: bank_stall and max_write_wait ----------------------
    writes = {}
    reads, drops, row_drops = [], [], set()
    for t, name, a in events:
        if name == "PCA_WRITE":
            writes[(t, a[0], a[1])] = True
        elif name == "PCA_READ":
            reads.append((t, a[0], a[1], a[2]))
        elif name == "PCA_KILL_DROP" and a[1] == DROP_PIPE:
            drops.append(t)
        elif name == "PCA_KILL_DROP" and a[1] == DROP_ROW:
            row_drops.add((t, a[0], a[2]))
    dem_cmd = {}   # warp -> cycles a direction-0 command was taken
    for tc, w, d, _ in taken:
        if d == 0:
            dem_cmd.setdefault(w, []).append(tc)
    # K+1 and K+2 of every kill write and drop nothing, and restart the
    # head's wait (PI-26): neither cycle is a stall, and a wait across them
    # counts from K+3.
    bubble = set()
    for c, smp in enumerate(samples):
        if smp["kill_valid"]:
            bubble.update((c + 1, c + 2))

    def waited(start, take):   # (stall cycles, the wait the model measures)
        if take <= start:
            return 0, 0
        cut = [b for b in bubble if start <= b < take]
        return take - start - len(cut), take - max([start] + [b + 1 for b in cut])

    stall = 0
    max_wait = 0
    prev_take = -1
    matched = 0
    for i, take in enumerate(row_takes):
        t_in, w, r = rows_in[i]
        head = max(t_in + rx, prev_take + 1)
        prev_take = take
        if (take, w, r) not in writes:
            # A dead warp's row, dropped; nothing else takes a row unwritten.
            if (take, w, r) not in row_drops:
                sys.exit("pca_stats: demotion row %d of warp %d taken in cycle %d with no PCA_WRITE or "
                         "PCA_KILL_DROP for it" % (r, w, take))
            # It may have waited on its bank before the kill dropped it, and
            # the model counts those cycles (DI-223). Only under its own
            # command: one already taken, of no demotion of the warp that
            # has since ended in a done (a row ahead of its command waits
            # for it, not for a bank).
            cmd = max((tc for tc in dem_cmd.get(w, []) if tc <= take), default=None)
            if cmd is not None and not any(dw == w and dd == 0 and cmd <= td <= take for td, dw, dd, _ in dones):
                stall += waited(max(head, cmd + rx), take)[0]
            continue
        matched += 1
        cmd = max((tc for tc in dem_cmd.get(w, []) if tc <= take), default=None)
        if cmd is None:
            sys.exit("pca_stats: demotion row %d of warp %d written in cycle %d with no command" % (r, w, take))
        # Under the receive stage (Config::rx) a row is writable from the
        # cycle after it lands, and one that landed by its command's cycle
        # from the cycle after the command (Q2).
        cyc, wait = waited(max(head, cmd + rx), take)
        stall += cyc
        max_wait = max(max_wait, wait)
    if matched != len(writes):
        sys.exit("pca_stats: %d PCA_WRITE events, %d demotion rows taken and written"
                 % (len(writes), matched))
    st["bank_stall"] = stall
    st["max_write_wait"] = max_wait

    # ---- restore_bank_turn ---------------------------------------------------
    access = {}   # cycle -> banks read or written
    place_of = {}
    for t, w, r, p in reads:
        access.setdefault(t, set()).add((p * 17 + r) & 1)
    for t, w, d, p in taken:
        if d == 0:
            place_of.setdefault(w, []).append((t, p))
    for (t, w, r) in writes:
        p = max(((tc, pp) for tc, pp in place_of.get(w, []) if tc <= t), default=(None, None))[1]
        if p is not None:
            access.setdefault(t, set()).add((p * 17 + r) & 1)
    kv = set(c + 1 for c, s in enumerate(samples) if s["kill_valid"])
    ue_known = sorted(t for t, name, a in events if name == "PCA_ECC" and a[2] & 1)
    read_t = sorted(t for t, *_ in reads)
    drop_t = sorted(drops)

    def count_before(xs, t, inclusive):
        lo, hi = 0, len(xs)
        while lo < hi:
            mid = (lo + hi) // 2
            if xs[mid] < t or (inclusive and xs[mid] == t):
                lo = mid + 1
            else:
                hi = mid
        return lo

    def ue_stopped(u):
        # Stopped from the cycle after a ue is known to the next kill_valid.
        for k in ue_known:
            if k < u and not any(k < x <= u for x in kv):
                return True
        return False

    def turn_after_last(u, p, r):
        # A row's turn in cycle u beside the reader's own conditions: the
        # bank was accessed the cycle before, no kill_valid then, no known
        # ue, and the depth test.
        return ((p * 17 + r) & 1) in access.get(u - 1, ()) and (u - 1) not in kv \
            and not ue_stopped(u) \
            and DEPTH + held(u) + landing_spent(u) + READ_AHEAD > count_before(read_t, u, False) - count_before(drop_t, u, True)

    turns = 0
    prev_read = {}
    last16 = None   # the cycle the last restore read its row 16
    # A restore a ue stops between two reads: its next row may have waited
    # for its bank in the cycles from its last read to the ue being known,
    # and that read never comes, so no read below counts it.
    next_read = {}
    for i, (t, w, r, p) in enumerate(reads):
        if w not in next_read:
            next_read[w] = []
        next_read[w].append(i)
    for w, idx in next_read.items():
        for j, i in enumerate(idx):
            t, _, r, p = reads[i]
            if r == ROWS - 1:
                continue
            nxt = reads[idx[j + 1]] if j + 1 < len(idx) else None
            if nxt is not None and nxt[2] == r + 1:
                continue
            k = next((x for x in ue_known if x >= t), None)
            if k is None or (nxt is not None and nxt[0] <= k):
                continue
            for u in range(t + 1, k + 1):
                if turn_after_last(u, p, r + 1):
                    turns += 1
    for t, w, r, p in reads:
        u = t - 1
        b = (p * 17 + r) & 1
        ok = b in access.get(u - 1, ())
        if r == 0:
            tc = max((x for x, cw, cd, _ in taken if cw == w and cd == 1 and x <= t), default=None)
            ok = ok and tc is not None and (tc < u if r5 else tc <= u) and (last16 is None or last16 < u)
        else:
            ok = ok and prev_read.get(w, t) < u
        ok = ok and (u - 1) not in kv and not ue_stopped(u)
        # c + read_ahead > p + q, as kDepth + credits held + read_ahead >
        # rows read before u less those dropped (the sends cancel).
        ok = ok and DEPTH + held(u) + landing_spent(u) + READ_AHEAD > count_before(read_t, u, False) - count_before(drop_t, u, True)
        if ok:
            turns += 1
        prev_read[w] = t
        if r == ROWS - 1:
            last16 = t
    st["restore_bank_turn"] = turns
    return st


def declared_loop(root):
    """PCA's restore loop as params/links.json declares it, not as the model says."""
    with open(os.path.join(root, "params", "links.json")) as f:
        links = json.load(f)
    for e in links.get("credit_form", []):
        if e.get("end") == "pca_rcu_mig@pca":
            return "COMB" if e.get("form") == "COMB" else "REG_LATE"
    return "REG_LATE"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--vcd", required=True)
    ap.add_argument("--events", required=True)
    ap.add_argument("--stats")
    ap.add_argument("--loop", choices=["REG_LATE", "COMB"])
    ap.add_argument("--r5", action=argparse.BooleanOptionalAction,
                    default=os.environ.get("CCV_PCA_R5", "1") not in ("", "0"))
    ap.add_argument("--rx", action=argparse.BooleanOptionalAction,
                    default=os.environ.get("CCV_PCA_RX", "1") not in ("", "0"))
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    a.loop = a.loop or declared_loop(root)
    st = compute(read_vcd(a.vcd), read_events(a.events), layouts(root), a.loop == "COMB", a.r5, a.rx)
    if a.json:
        print(json.dumps(st))
    if not a.stats:
        return 0
    with open(a.stats) as f:
        model = json.load(f)
    if model.get("credit_loop", a.loop) != a.loop:
        print("pca_stats: the model ran %s, the script %s" % (model["credit_loop"], a.loop))
        return 2
    mc = model["counters"]
    bad = []
    for k in ("bank_stall", "restore_bank_turn", "max_write_wait"):
        if mc[k] != st[k]:
            bad.append("%s: model %d, ports %d" % (k, mc[k], st[k]))
    for k in ("cmd_to_done", "valid_to_credit"):
        if sorted(mc[k]) != sorted(st[k]):
            bad.append("%s: model %s, ports %s" % (k, mc[k], st[k]))
    name = model.get("kernel", "?")
    if bad:
        print("pca_stats: %s: MISMATCH: %s" % (name, "; ".join(bad)))
        return 1
    print("pca_stats: %s: match (%d restores, bank_stall %d, restore_bank_turn %d, max_write_wait %d)"
          % (name, len(st["cmd_to_done"]), st["bank_stall"], st["restore_bank_turn"], st["max_write_wait"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
