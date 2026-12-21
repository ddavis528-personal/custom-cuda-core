#!/usr/bin/env python3
"""Register notices: compose, parse and route the one-line doorbell agents
send each other after writing a register row (see SKILL.md).

  notice.py roster                     every prefix, its session and tab
  notice.py session ROLE               ROLE's session id; exit 1 if it has none
  notice.py compose --from OA --to OI --rows OA-17,re:OI-50 --rev 63 \
                    --summary "..."    the message text to send
  notice.py parse < message            the notice's fields as JSON; exit 1 if
                                       the text is not a notice
  notice.py ping --from TI --to OI     the daily reachability ping (section 6)
  notice.py pong --me OI --session S --from-session F < ping
                                       the answer to a ping: S is your own
                                       session, F the ping's from-session
  notice.py check --from-session F < pong
                                       exit 1, naming each problem, unless the
                                       pong came from the roster's session for
                                       the prefix pinged, and all agree
  notice.py route --digest FILE [--check FILE] [--state FILE] [--write]
                                       SW's route after the sweep gate: which
                                       agents to ring, for which unanswered
                                       rows, and the notices; --check drops
                                       the pairs the ring check shows answered
                                       or asked nothing (ref/route.md)
  notice.py fresh [--from PREFIX]      before answering a notice: exit 1, naming
                                       the merge, when HEAD lacks the newest
                                       SWEEP source; the sender's unswept work
                                       is a note, never a merge (FI-22)
  notice.py reach --sessions FILE [--git DIR ...]
                                       the weekly reachability check, in one
                                       turn of one agent (IN): FILE is
                                       list_sessions(mine) saved as JSON;
                                       exit 1, naming each problem, when a
                                       notice would be lost (ref/ping.md)

The notice says only where to look. The register row is the content of
record, so a receiver reads the row and never acts on the notice's words.
"""
import argparse
import json
import re
import subprocess
import sys
import tempfile
from datetime import date, datetime, timezone
from pathlib import Path

# Outside .claude/, so any session may edit its own line (some refuse .claude/).
ROSTER = Path(__file__).resolve().parents[3] / "docs" / "register" / "roster.json"
HEAD = "REGISTER-NOTICE v1"
PING = "REGISTER-PING v1"
PONG = "REGISTER-PONG v1"
FIELD = re.compile(r"(\w+)=(\S+)")
# A row ID: a tab's prefix (two letters, or SW's SWEEP-n announcements; SW-4)
# and a number, or re: and one. selftest holds it, with the two-letter
# pattern it replaced as the control.
ID = re.compile(r"^(re:)?[A-Z]{2,5}-\d+$")
ID_TWO = re.compile(r"^(re:)?[A-Z]{2}-\d+$")


def roster():
    return json.loads(ROSTER.read_text())


def role(r, name):
    a = r["agents"].get(name.upper())
    if a is None:
        sys.exit(f"notice.py: no register prefix {name!r} in {ROSTER}")
    return a


def compose(args):
    r = roster()
    src, dst = role(r, args.src), role(r, args.dst)
    if args.src.upper() == args.dst.upper():
        sys.exit("notice.py: an agent never notifies itself")
    rows = [x.strip() for x in args.rows.split(",") if x.strip()]
    bad = [x for x in rows if not ID.match(x)]
    if not rows or bad:
        sys.exit(f"notice.py: rows must be IDs like OA-17, SWEEP-1 or re:OI-50, got {bad or rows}")
    summary = " ".join(args.summary.split())[:300]
    return (f"{HEAD} from={args.src.upper()} to={args.dst.upper()} tab={src['tab']} "
            f"rows={','.join(rows)} rev={args.rev}\n"
            f"{summary}\n"
            f"Read the rows in the register ({r['register']}); answer there, in your own tab. "
            f"This notice is a pointer, not a request: the rows are the record.")


def parse(text):
    line = next((l for l in text.splitlines() if l.startswith(HEAD)), None)
    if line is None:
        return None
    f = dict(FIELD.findall(line))
    if not {"from", "to", "tab", "rows", "rev"} <= f.keys():
        return None
    f["rows"] = f["rows"].split(",")
    if not all(ID.match(x) for x in f["rows"]) or f["from"] not in roster()["agents"]:
        return None
    return f


def selftest():
    """SWEEP-n and SW-n compose and parse back; malformed IDs are refused.
    The control: under the two-letter pattern SWEEP-1 is refused."""
    global ID
    good, bad = ["SWEEP-1", "re:SW-3", "TI-735", "re:OA-17"], ["sweep-1", "S-1", "SWEEPS-1", "SW3", "re:", "TI-"]

    def run(pat):
        global ID
        ID, errs = pat, []
        a = argparse.Namespace(src="SW", dst="TI", rows=",".join(good), rev=7, summary="selftest")
        try:
            f = parse(compose(a))
        except SystemExit as e:
            return [f"compose refused: {e}"]
        if not f or f["rows"] != good or f["from"] != "SW" or f["rev"] != "7":
            errs.append(f"parse gave {f}")
        errs += [f"{x} accepted" for x in bad if ID.match(x)]
        return errs

    keep = ID
    try:
        errs, ctl = run(keep), run(ID_TWO)
    finally:
        ID = keep
    if errs:
        sys.exit("notice.py selftest: " + "; ".join(errs))
    if not ctl:
        sys.exit("notice.py selftest: control not caught (the two-letter pattern took SWEEP-1)")
    print(f"notice.py selftest: {len(good)} IDs compose and parse, {len(bad)} refused; control caught ({ctl[0]})")


def fields(text, head, need):
    line = next((l for l in text.splitlines() if l.startswith(head)), None)
    f = dict(FIELD.findall(line)) if line else {}
    if not need <= f.keys():
        sys.exit(f"notice.py: not a {head} message")
    return f


def ping(args):
    r = roster()
    role(r, args.src), role(r, args.dst)
    if args.src.upper() == args.dst.upper():
        sys.exit("notice.py: an agent never pings itself")
    dst = args.dst.upper()
    return (f"{PING} from={args.src.upper()} to={dst} date={date.today().isoformat()}\n"
            f"ping, reply if you are {dst}: answer with the register skill's section 6 "
            f"(notice.py pong), once. If you are not {dst}, the pong says so.")


def pong(args, text):
    """The receiver's answer. It checks three things against its own roster:
    that the ping was meant for it, that the roster still names this session
    for its prefix (a replaced session learns it is stale), and that the
    roster names the ping's sender session for the sender's prefix (a sender
    that is itself replaced learns it from the answer)."""
    r = roster()
    f = fields(text, PING, {"from", "to", "date"})
    me = args.me.upper()
    mine = role(r, me)["session"]
    theirs = r["agents"].get(f["from"], {}).get("session")
    out = {
        "addressed": "yes" if f["to"] == me else "no",
        "me": "ok" if mine == args.session else "stale",
        "sender": "ok" if theirs == args.from_session else "stale",
    }
    words = [f"{me} here, session {args.session}."]
    if out["addressed"] == "no":
        words.append(f"This ping was for {f['to']}, not {me}: your roster sends {f['to']}'s messages here.")
    if out["me"] == "stale":
        words.append(f"My roster names {mine} for {me}, not this session: use that one.")
    if out["sender"] == "stale":
        words.append(f"My roster names {theirs} for {f['from']}, not your session {args.from_session}.")
    return (f"{PONG} from={me} to={f['from']} date={f['date']} session={args.session} "
            + " ".join(f"{k}={v}" for k, v in out.items()) + "\n"
            + " ".join(words) + " A pong is never answered.")


def check(args, text):
    r = roster()
    f = fields(text, PONG, {"from", "to", "date", "session", "addressed", "me", "sender"})
    bad = []
    want = r["agents"].get(f["from"], {}).get("session")
    if args.from_session != f["session"]:
        bad.append(f"the pong says session {f['session']} but came from {args.from_session}")
    if want != args.from_session:
        bad.append(f"the roster names {want} for {f['from']}, but {args.from_session} answered")
    for k, ok in (("addressed", "yes"), ("me", "ok"), ("sender", "ok")):
        if f[k] != ok:
            bad.append(f"{k}={f[k]}")
    return f, bad


# The weekly reachability check (IN, 2026-12-12; Daniel: one check in place
# of every agent pinging every other, 2 x N x (N-1) wakes a week). The
# truth is the account's own session list: a role session is titled
# "<PREFIX>: ...", and a replaced one "(deprecated) ...". A notice is lost
# when the roster names a session that is gone, archived or replaced; when a
# live "<PREFIX>:" session is not the roster's; and when a branch an agent
# works from carries a roster line that names another session than the live
# one (the old pong's sender=stale): that agent rings the wrong session.
TITLED = re.compile(r"^([A-Z]{2,5}):")
QUIET_DAYS = 7


def sessions_of(blob):
    """list_sessions' result as saved: {"ccr": {"data": [...]}}, {"data":
    [...]} or the bare list."""
    if isinstance(blob, dict):
        blob = blob.get("ccr", blob).get("data", [])
    return {s["id"]: s for s in blob}


def live_roles(sessions):
    """Prefix -> the ids of live sessions titled "<PREFIX>:"."""
    out = {}
    for s in sessions.values():
        m = TITLED.match(s.get("title") or "")
        if m and not s.get("session_status", "").endswith("ARCHIVED"):
            out.setdefault(m.group(1), []).append(s["id"])
    return out


def reach(r, sessions, branches, now):
    """Problems (lost notices) and notes (worth a line, nothing lost).
    branches: name -> (owner prefix, that branch's roster agents)."""
    bad, notes = [], []
    live = live_roles(sessions)
    agents = r["agents"]
    truth = {}
    for p, a in agents.items():
        sid = a.get("session")
        if not sid:
            continue
        s = sessions.get(sid)
        if s is None:
            bad.append(f"{p}: the roster's {sid} is not among the account's sessions")
            continue
        title = s.get("title") or ""
        if s.get("session_status", "").endswith("ARCHIVED"):
            bad.append(f"{p}: the roster's {sid} is archived")
        elif title.startswith("(deprecated)"):
            bad.append(f"{p}: the roster's {sid} is titled {title!r}: replaced")
        elif not title.startswith(f"{p}:"):
            bad.append(f"{p}: the roster's {sid} is titled {title!r}, not '{p}: ...'")
        else:
            truth[p] = sid
            age = (now - datetime.fromisoformat(s["updated_at"].replace("Z", "+00:00"))).days
            if age > QUIET_DAYS:
                notes.append(f"{p}: quiet {age} days (its budget, or nothing for it)")
            if s.get("status_bucket", "").endswith("FAILED"):
                notes.append(f"{p}: its last turn failed (status_bucket); a notice waits for its next turn")
    for p, ids in sorted(live.items()):
        others = [i for i in ids if i != (agents.get(p) or {}).get("session")]
        if p not in agents:
            bad.append(f"{p}: live session {', '.join(ids)} has no roster line")
        elif others:
            bad.append(f"{p}: live session {', '.join(others)} is titled '{p}:' but the roster names "
                       f"{agents[p].get('session')}: the new session has not taken its line (skill section 1)")
            truth.pop(p, None)
    for name, (owner, theirs) in sorted(branches.items()):
        wrong = [p for p, sid in truth.items() if (theirs.get(p) or {}).get("session") != sid]
        if wrong:
            bad.append(f"branch {name} ({owner}), as pushed, names another session for {', '.join(sorted(wrong))}: "
                       f"{owner} rings the wrong one until it merges the newest SWEEP source")
    return bad, notes


def branch_rosters(repo, sessions_by_id):
    """The remote branch each agent in the roster works from (its newest
    branch whose newest Claude-Session trailer on the first parents is that
    agent's session), and release, with the roster each carries."""
    def git(*a):
        return subprocess.run(["git", "-C", repo, *a], capture_output=True, text=True)
    out, seen = {}, set()
    # Newest first, so each agent's working branch is the first of its
    # branches met: an older one it has left (or main) is no one's.
    refs = git("for-each-ref", "--sort=-committerdate", "--format=%(refname:short)",
               "refs/remotes/origin").stdout.split()
    for ref in refs:
        name = ref.split("/", 1)[1]
        if name == "HEAD" or name.startswith("gate-scratch/"):
            continue
        blob = git("show", f"{ref}:docs/register/roster.json")
        if blob.returncode:
            continue
        if name == "release":
            owner = "release"
        else:
            log = git("log", "--first-parent", "-50", "--format=%B", ref).stdout
            # The newest trailer only: a branch whose last author is no
            # roster session (a replaced one, or a peer's commits on top of
            # it) is no agent's working branch.
            sid = next(iter(re.findall(r"Claude-Session: \S*?(session_\w+)", log)), None)
            owner = sessions_by_id.get(sid)
            if owner is None or owner in seen:
                continue
            seen.add(owner)
        try:
            out[f"{Path(repo).resolve().name}:{name}"] = (owner, json.loads(blob.stdout)["agents"])
        except (ValueError, KeyError):
            out[f"{Path(repo).resolve().name}:{name}"] = (owner, {})
    return out


# Fresh before answering (Daniel, 2026-12-15): no agent merges on a
# schedule unless it has work to push, so none is woken for it; but an agent
# woken by a notice answers from the current repo, not from the branch it
# last stood on. Stale is: HEAD lacks the newest release's source tree (the
# newest SWEEP-n). The sender's working branch is only a note (FI-22, IN-123):
# it is unswept, its commits are often docs and handoffs, and merging it
# carries another agent's work, and its conflicts, into the next push.
# CLAUDE.md asks for the SWEEP source alone; a receiver merges a peer's
# branch only when the rows say its pushed work bears on the answer
# (section 3). The note counts the commits that touch more than docs/ and
# .claude/, so the receiver can judge that.
SOURCE = re.compile(r"the source tree at ([0-9a-f]{40})")


def fresh(repo, sender=None, by=None, fetch=True):
    """(stale lines, notes) for HEAD in `repo`. Each stale line names a
    merge to make before answering. by: session -> prefix (the roster)."""
    def git(*a):
        return subprocess.run(["git", "-C", repo, *a], capture_output=True, text=True)
    stale, notes = [], []
    if fetch:
        for _ in range(3):
            if git("fetch", "-q", "origin").returncode == 0:
                break
        else:
            notes.append("git fetch origin failed: judged on the refs already fetched")
    log = git("log", "-2", "--format=%B", "refs/remotes/origin/release")
    srcs = SOURCE.findall(log.stdout) if log.returncode == 0 else []
    if not srcs:
        notes.append("no release names a source tree: the SWEEP half is not judged")
    else:
        new = srcs[0]
        if git("cat-file", "-e", new + "^{commit}").returncode:
            git("fetch", "-q", "origin", new)
        if git("merge-base", "--is-ancestor", new, "HEAD").returncode:
            stale.append(f"git merge {new}   # the newest SWEEP-n source (the newest release's)")
    if sender:
        mine = [k.split(":", 1)[1] for k, v in branch_rosters(repo, by or {}).items() if v[0] == sender]
        if not mine:
            notes.append(f"no branch here is {sender}'s working branch (another repository, or none pushed)")
        for b in mine:
            rng = f"HEAD..refs/remotes/origin/{b}"
            n = git("rev-list", "--count", rng).stdout.strip()
            if n and n != "0":
                code = git("rev-list", "--count", rng, "--", ".", ":(exclude)docs",
                           ":(exclude).claude").stdout.strip() or "?"
                notes.append(f"{sender}'s working branch origin/{b} (unswept) has {n} commit(s) HEAD "
                             f"lacks, {code} touching more than docs/ and .claude/: merge it only if "
                             f"the rows say its pushed work bears on your answer")
    return stale, notes


def fresh_selftest():
    """A branch that lacks the newest SWEEP source is stale and names that
    merge; the sender's unswept work is a note that counts its commits and
    those touching more than docs/ and .claude/, never a merge (FI-22).
    The controls: lacking the SWEEP source must be stale; the sender's
    branch alone must not be, and its note must count the code commits."""
    with tempfile.TemporaryDirectory() as d:
        def git(*a, cwd=None):
            return subprocess.run(["git", "-C", cwd or work, *a], check=True,
                                  capture_output=True, text=True).stdout.strip()
        origin, work = f"{d}/o.git", f"{d}/w"
        git("init", "-q", "--bare", origin, cwd=d)
        git("init", "-q", "-b", "main", work, cwd=d)
        git("config", "user.email", "t@t")
        git("config", "user.name", "t")
        git("remote", "add", "origin", origin)
        Path(work, "docs/register").mkdir(parents=True)
        Path(work, "docs/register/roster.json").write_text(json.dumps(
            {"agents": {"AA": {"session": "session_a"}, "BB": {"session": "session_b"}}}))

        def commit(branch, sid, msg="x", base=None):
            git("checkout", "-q", "-B", branch, *([base] if base else []))
            Path(work, branch.replace("/", "_")).write_text(msg)
            git("add", "-A")
            git("commit", "-q", "-m", f"{msg}\n\nClaude-Session: https://claude.ai/code/{sid}")
            git("push", "-q", "origin", branch)
            return git("rev-parse", "HEAD")
        root = commit("main", "session_a")
        src = commit("sw-branch", "session_s", "sweep", root)
        commit("release", "session_s", f"SWEEP-1: the source tree at {src}", root)
        commit("bb-branch", "session_b", "bb work", src)
        git("checkout", "-q", "bb-branch")
        Path(work, "docs/bb-spec.md").write_text("spec")
        git("add", "-A")
        git("commit", "-q", "-m", "bb docs\n\nClaude-Session: https://claude.ai/code/session_b")
        git("push", "-q", "origin", "bb-branch")
        commit("aa-branch", "session_a", "aa work", root)
        by = {"session_a": "AA", "session_b": "BB"}
        st, notes = fresh(work, "BB", by)
        if len(st) != 1 or src not in st[0]:
            sys.exit(f"notice.py fresh selftest: the stale branch gave {st}, want the SWEEP source alone")
        bb = [n for n in notes if "origin/bb-branch" in n]
        if len(bb) != 1 or "3 commit(s)" not in bb[0] or ", 2 touching" not in bb[0]:
            sys.exit(f"notice.py fresh selftest: BB's branch note is {bb}, want 3 commits, 2 touching code")
        st, _ = fresh(work, None, by, fetch=False)
        if len(st) != 1:
            sys.exit(f"notice.py fresh selftest: without a sender, {st}")
        git("merge", "-q", "--no-edit", src)
        st, notes = fresh(work, "BB", by, fetch=False)
        if st or not any("origin/bb-branch" in n and "2 commit(s)" in n and ", 1 touching" in n for n in notes):
            sys.exit(f"notice.py fresh selftest: on the SWEEP source, BB's branch ahead gave {st} {notes}, "
                     f"want fresh with a note of 2 commits, 1 touching code")
        git("merge", "-q", "--no-edit", "origin/bb-branch")
        st, notes = fresh(work, "BB", by, fetch=False)
        if st or any("origin/bb-branch" in n for n in notes):
            sys.exit(f"notice.py fresh selftest: merged, still stale or noted: {st} {notes}")
        st, notes = fresh(work, "CC", by, fetch=False)
        if st or not any("CC" in n for n in notes):
            sys.exit(f"notice.py fresh selftest: a sender with no branch here gave {st} {notes}")
    print("notice.py fresh selftest: the SWEEP source is the one merge (control), the sender's "
          "branch a note counting its code commits (control), merged is fresh, a sender with no branch is a note")


# The register route (Daniel, 2026-12-12: SW rings, as the last step of its
# sweep, only the agents a row still needs, so no agent wakes daily to read
# the register for nothing). Each writer still rings for its own rows
# (section 2). The route rings at once for a row whose writer cannot ring
# (Daniel's DA rows, CP, a prefix with no session), and for any other row
# still unanswered at the route after the one that first saw it: a lost
# notice, or one the receiver's turn dropped. One ring per row and agent;
# a row unanswered three routes on is reported, not rung again.
ROUTE_STATE = Path("/home/user/sw-route.json")
IMMEDIATE = {"DA", "CP"}
OWN_TIMER = {"SW", "IN"}     # read the register daily themselves: never routed
STUCK = 3


def owner_of(row_id):
    # PREFIX-n, or "<TAB> rev N", the name register-reader gives a row with
    # no ID (a response in MA, WA, WI, PI, RI, RA or TI; SW-12 (2)).
    m = (re.match(r"^(?:re:)?([A-Z]{2,5})-\d+$", row_id)
         or re.match(r"^([A-Z]{2,5}) rev \d+$", row_id))
    if not m:
        return None
    return "SW" if m.group(1) == "SWEEP" else m.group(1)


# A citation, as agents write them in a Re cell or their text: "OA-664",
# "re:AR 516", "WA rev 169", "OA 664 (3)", "MA rev 552b", and lists and
# ranges ("TI-795/796", "OA 664-666", "AR-515, AR-516"). Every form of one
# row maps to one key, PREFIX-n: in AR and OA an ID is the tab's rev, and a
# row with no ID is "<TAB> rev N"; a stray match in TI (TI-799 against TI rev
# 799) can only clear a ring, never add one (route 3: 49 rings, every one
# already answered in a form the exact match missed; IN-56).
CITE = re.compile(r"(?<![A-Za-z])([A-Z]{2,5})(?:-|\s+rev\s+|\s+)(\d+)[a-z]?"
                  r"((?:\s*(?:/|,|-|\u2013|\.\.)\s*\d+[a-z]?(?![\d-]))*)")


def cites(v):
    """The keys of every row a Re cell (a string or a list of them) cites."""
    out = set()
    for x in ([v] if isinstance(v, str) else (v or [])):
        for m in CITE.finditer(str(x)):
            p, n = ("SW" if m.group(1) == "SWEEP" else m.group(1)), int(m.group(2))
            out.add(f"{p}-{n}")
            for sep, k in re.findall(r"\s*(/|,|-|\u2013|\.\.)\s*(\d+)", m.group(3)):
                k = int(k)
                if sep in "-\u2013.." and n < k <= n + 20:
                    out.update(f"{p}-{i}" for i in range(n + 1, k + 1))
                elif sep not in "-\u2013..":
                    out.add(f"{p}-{k}")
    return out


def key(rid):
    c = cites(rid)
    return next(iter(c)) if len(c) == 1 else rid


def route(r, state, digest):
    """state: {"route": n, "pending": {id: {"by", "needs", "seen"}},
    "routed": {id: [prefix]}}; digest: the register-reader's route lines.
    Returns (new state, {prefix: [ids]} to ring, [stuck lines])."""
    st = json.loads(json.dumps(state)) if state else {}
    n = st.get("route", 0) + 1
    st["route"] = n
    pend, routed = st.setdefault("pending", {}), st.setdefault("routed", {})
    # A prefix with a session but no tab (RH, which reports to OI and TI by
    # message) cannot answer a row in the register: ringing it would leave
    # the row pending for ever (SW-13).
    reachable = {k for k, v in r["agents"].items() if v.get("session") and v.get("tab")} - OWN_TIMER
    ring = {}

    def add(rid, ps):
        for q in ps:
            if q in reachable and q not in routed.get(rid, []):
                ring.setdefault(q, []).append(rid)
                routed.setdefault(rid, []).append(q)

    # Every answer in this read, applied to the rows already pending and to
    # the rows this read adds: a row answered in the same read window never
    # rings (SW-12 (1)).
    # A row that cites its own writer's earlier row amends or replaces it
    # (TI-795 for TI-794): an answer to the later row answers the earlier
    # one too, for the agent that wrote it (IN-56).
    sup = st.setdefault("supersedes", {})
    for d in digest:
        by = d.get("by") or owner_of(d["id"])
        own = sorted(c for c in cites(d.get("re")) if c.split("-")[0] == by and c != key(d["id"]))
        if own and d.get("id") != "check":
            sup[key(d["id"])] = sorted(set(sup.get(key(d["id"]), [])) | set(own))
    answered = {}
    for d in digest:
        if "re" in d:
            for c in cites(d["re"]):
                answered.setdefault(c, set()).add(d.get("by") or owner_of(d["id"]))
    todo = list(answered)
    while todo:
        k = todo.pop()
        for older in sup.get(k, []):
            if not answered[k] <= answered.get(older, set()):
                answered.setdefault(older, set()).update(answered[k])
                todo.append(older)

    def ans(rid, re_=None):
        out = set(answered.get(key(rid), set()))
        for c in cites(re_):
            out |= answered.get(c, set())
        return out

    # An answer clears the row it cites, and the rows of the thread that row
    # opened: WA answered PI rev 49 by citing re:PI-23 (WA-37).
    for rid, e in list(pend.items()):
        bys = ans(rid, e.get("re"))
        if bys:
            e["needs"] = [q for q in e["needs"] if q not in bys]
            if not e["needs"]:
                del pend[rid]
    for d in digest:
        if not d.get("needs"):
            continue
        rid, by = d["id"], d.get("by") or owner_of(d["id"])
        if d.get("open", True) is False:
            pend.pop(rid, None)
            continue
        # "WA (FYI)" or "FYI" anywhere asks nothing of anyone, and a missed
        # FYI is cheaper than a ring (WA-37). Anything but a prefix with a
        # session ("OI (done)") falls out below, at the reachable filter.
        needs = set(d["needs"])
        if any("FYI" in q.upper() for q in d["needs"]):
            needs = set()
        if needs & {"ALL", "all", "*"}:
            needs = set(r["agents"])
        needs = sorted(needs - {by, "DA", "—", "-"} - ans(rid, d.get("re")))
        if by in IMMEDIATE or not r["agents"].get(by, {}).get("session"):
            add(rid, needs)
            needs = [q for q in needs if q in reachable]
        e = pend.setdefault(rid, {"by": by, "seen": n})
        if d.get("re"):
            e["re"] = d["re"]
        e["needs"] = [q for q in needs if q in reachable]
        if not e["needs"]:
            del pend[rid]
    for rid, e in sorted(pend.items()):
        if e["seen"] < n:
            add(rid, e["needs"])
    stuck = [f"{rid} ({e['by']}) still needs {', '.join(e['needs'])}, {n - e['seen']} routes on"
             for rid, e in sorted(pend.items()) if n - e["seen"] >= STUCK]
    return st, {q: sorted(v) for q, v in sorted(ring.items())}, stuck


def check_lines(text):
    """The ring check (ref/route.md): one line per (agent, row) pair the dry
    run would ring, {"agent", "id", "answered_by", "asks", "why"}. A pair is
    dropped only on clear evidence: the row that answered it, or asks false,
    and a reason either way. Anything else rings: a check that cannot tell
    must not silence a ring (IN-56)."""
    out = []
    for n, l in enumerate(text.splitlines(), 1):
        if not l.strip().startswith("{"):
            continue
        c = json.loads(l)
        if not (isinstance(c.get("agent"), str) and isinstance(c.get("id"), str)):
            sys.exit(f"notice.py route: check line {n} names no agent and row: {l.strip()}")
        drop = bool(c.get("answered_by")) or c.get("asks") is False
        if drop and not str(c.get("why") or "").strip():
            sys.exit(f"notice.py route: check line {n} drops {c['id']} for {c['agent']} with no reason")
        if drop:
            out.append(c)
    return out


def route_notice(r, to, rows, n):
    return (f"{HEAD} from=SW to={to} tab=* rows={','.join(rows)} rev={n}\n"
            f"The register route: {len(rows)} row(s) that still need you. Each row's tab is "
            f"its prefix's (docs/register/roster.json).\n"
            f"Read the rows in the register ({r['register']}); answer there, in your own tab. "
            f"This notice is a pointer, not a request: the rows are the record.")


def route_selftest():
    r = {"register": "x", "agents": {p: {"session": f"s_{p}", "tab": p} for p in
                                     ("TI", "OI", "OA", "CP", "SW", "IN", "WA", "AR")}}
    r["agents"]["DA"] = {"session": None, "tab": "da"}
    r["agents"]["RH"] = {"session": None, "tab": None}
    r["agents"]["XH"] = {"session": "s_XH", "tab": None}               # message-only (SW-13)
    day1 = [{"id": "DA-9", "needs": ["OI", "TI"]},                   # Daniel's: ring at once
            {"id": "CP-4", "needs": ["TI"]},                         # CP cannot ring: at once
            {"id": "RH-3", "needs": ["OI"]},                         # no session: at once
            {"id": "OA-17", "needs": ["OI"]},                        # OA rang: wait a route
            {"id": "TI-800", "needs": ["OI", "OA", "IN", "RH", "XH"]},  # IN reads daily; RH no session; XH no tab
            {"id": "WA-5", "needs": ["OI"]},
            {"id": "OA-18", "needs": ["TI"]},
            {"id": "TI-801", "needs": ["ALL"]},
            {"id": "AR-515", "needs": ["OA", "TI", "WA"]},           # each answers in its own
            {"id": "TI-794", "needs": ["OA"]},                       # form (route 3, IN-56)
            {"id": "WA rev 168", "needs": ["OA", "TI"]},
            {"id": "OA-41", "needs": ["WA"]}]
    day2 = [{"id": "OA rev 664", "re": "re:AR 515 (3)"},             # "AR 515 (3)" is AR-515
            {"id": "TI-796", "re": "AR-514/515"},                    # a list
            {"id": "WA rev 170", "re": "AR 513-515"},                # a range
            {"id": "TI-795", "re": "TI-794", "needs": ["OA"]},       # TI amends TI-794: OA's
            {"id": "OA-668", "re": ["TI-795"]},                      # answer covers both
            {"id": "OA-669", "re": "WA 168"},                        # OA only: TI still owes
            {"id": "TI-797", "re": "OA-41", "needs": ["WA"]},        # another writer's row:
            {"id": "WA-8", "re": "TI-797"},                          # WA still owes OA-41
{"id": "OI-90", "re": "OA-17"},                          # OI answered OA-17
            {"id": "WA-5", "needs": ["OI"], "open": False},          # WA closed it
            {"id": "OA-19", "needs": ["TI"]},                        # new today: wait
            {"id": "OA-20", "needs": ["TI", "OI"]},                  # answered in the same
            {"id": "TI rev 9", "re": "OA-20"},                       # read: TI by its tab,
            {"id": "OI-91", "re": "OA-20"},                          # OI by its ID (SW-12)
            {"id": "RH-4", "needs": ["OI"]},                         # no session, but OI
            {"id": "OI-92", "re": "RH-4"},                           # answered it already
            {"id": "TI-802", "needs": ["OI (FYI)", "WA"]},           # FYI: rings no one
            {"id": "TI-803", "needs": ["WA", "FYI"]},
            {"id": "TI-804", "needs": ["OI (done)", "WA"]},          # WA only
            {"id": "OA-21", "needs": ["WA"]},                        # a thread WA answers
            {"id": "OA rev 5", "re": "OA-21", "needs": ["WA"]},      # at its root, not this
            {"id": "WA-6", "re": "OA-21"},                           # row (WA-37)
            {"id": "OA rev 6", "re": "OA-30", "needs": ["WA"]}]      # WA answers OA-30
    day3, day4 = [{"id": "WA-7", "re": "OA-30"}], []             # a route later

    def run(fn, cf=cites):
        errs = []
        for x, want in (("OA 664-666", {"OA-664", "OA-665", "OA-666"}), ("TI-795/796", {"TI-795", "TI-796"}),
                        ("MA rev 552b", {"MA-552"}), ("re:IN-43", {"IN-43"}), ("SWEEP-8", {"SW-8"}),
                        ("AR-515, AR-516", {"AR-515", "AR-516"}), ("CCV-L31 of 2026-12-15", set()),
                        (["WA rev 169", "OA 664 (3)"], {"WA-169", "OA-664"})):
            if cf(x) != want:
                errs.append(f"cites({x!r}) is {cf(x)}, want {want}")
        st, ring1, _ = fn(r, {}, day1)
        want1 = {"OI": ["DA-9", "RH-3"], "TI": ["CP-4", "DA-9"]}
        if ring1 != want1:
            errs.append(f"route 1 rang {ring1}, want {want1}")
        st, ring2, _ = fn(r, st, day2)
        want2 = {"AR": ["TI-801"], "OA": ["TI-800", "TI-801"], "CP": ["TI-801"], "OI": ["TI-800", "TI-801"],
                 "TI": ["OA-18", "WA rev 168"], "WA": ["OA-41", "TI-801"]}
        if ring2 != want2:
            errs.append(f"route 2 rang {ring2}, want {want2}")
        st, ring3, _ = fn(r, st, day3)
        if ring3 != {"TI": ["OA-19"], "WA": ["TI-804"]}:
            errs.append(f"route 3 rang {ring3}, want TI for OA-19 and WA for TI-804 only")
        st, ring4, stuck = fn(r, st, day4)
        if ring4:
            errs.append(f"route 4 rang {ring4} again")
        if not any(x.startswith("TI-800") for x in stuck) or any(x.startswith("OA-19") for x in stuck):
            errs.append(f"stuck after route 4: {stuck}")
        # The ring check's line is an answer: the pair it clears is not rung.
        st, _, _ = fn(r, {}, [{"id": "OA-50", "needs": ["TI", "WA"]}])
        _, ring, _ = fn(r, st, [{"id": "check", "by": "TI", "re": "OA-50"}])
        if ring != {"WA": ["OA-50"]}:
            errs.append(f"after the ring check cleared TI, the route rang {ring}, want WA for OA-50")
        return errs

    errs = run(route)
    for text, want in (('{"agent": "TI", "id": "OA-50", "answered_by": "TI-810", "why": "cites it"}', 1),
                       ('{"agent": "TI", "id": "OA-50", "asks": false, "why": "an FYI"}', 1),
                       ('{"agent": "TI", "id": "OA-50", "asks": true}', 0),
                       ('{"agent": "TI", "id": "OA-50", "answered_by": null, "asks": null, "why": "unsure"}', 0)):
        if len(check_lines(text)) != want:
            errs.append(f"check_lines kept {check_lines(text)} of {text}")
    try:
        check_lines('{"agent": "TI", "id": "OA-50", "asks": false}')
        errs.append("a check line that drops a ring with no reason was accepted")
    except SystemExit:
        pass
    for rid, want in (("TI rev 9", "TI"), ("OA-20", "OA"), ("SWEEP-8", "SW"), ("TI rev", None)):
        if owner_of(rid) != want:
            errs.append(f"owner_of({rid!r}) is {owner_of(rid)}, want {want}")
    if errs:
        sys.exit("notice.py route selftest: " + "; ".join(errs))
    f = parse(route_notice(r, "OI", ["DA-9", "TI-800"], 3))
    if not f or f["rows"] != ["DA-9", "TI-800"] or f["tab"] != "*" or f["from"] != "SW":
        sys.exit(f"notice.py route selftest: the route's notice parses as {f}")
    src = "".join(__import__("inspect").getsource(f) for f in (cites, key, route))
    mutants = {
        "Daniel's rows wait": ('if by in IMMEDIATE or not', 'if False and by in IMMEDIATE or not'),
        "no-session writers wait": ('by in IMMEDIATE or not r["agents"].get(by, {}).get("session")', 'by in IMMEDIATE'),
        "today's rows rung": ('if e["seen"] < n:', 'if e["seen"] <= n:'),
        "rung again": ('q not in routed.get(rid, [])', 'True'),
        "answers ignored": ('if bys:\n', 'if False:\n'),
        "same-read answers ignored": ('- ans(rid, d.get("re")))', '- ans("x", d.get("re")))'),
        "cite forms not normalised": ('for c in cites(d["re"]):', 'for c in [d["re"]]:'),
        "row ids not normalised": ('answered.get(key(rid), set())', 'answered.get(rid, set())'),
        "ranges not expanded": ('out.update(f"{p}-{i}" for i in range(n + 1, k + 1))', 'pass'),
        "lists cut short": ('out.add(f"{p}-{k}")', 'pass'),
        "superseded rows rung": ('for older in sup.get(k, []):', 'for older in []:'),
        "another writer's row superseded": ('if c.split("-")[0] == by and c', 'if c'),
        "FYI rings": ('needs = set()\n', 'pass\n'),
        "thread answers ignored": ('bys = ans(rid, e.get("re"))', 'bys = ans(rid)'),
        "thread answers ignored today": ('- ans(rid, d.get("re")))', '- ans(rid))'),
        "tab-rev rows ownerless": ('.add(d.get("by") or owner_of(d["id"]))', '.add(d.get("by"))'),
        "closing ignored": ('if d.get("open", True) is False:', 'if False:'),
        "ALL not expanded": ('if needs & {"ALL", "all", "*"}:', 'if False:'),
        "daily readers rung": ('} - OWN_TIMER', '}'),
        "tab-less rung": (' and v.get("tab")} - OWN_TIMER', '} - OWN_TIMER'),
        "writer rings itself": ('needs - {by, "DA", "—", "-"}', 'needs - {"DA", "—", "-"}'),
        "never stuck": ('if n - e["seen"] >= STUCK]', 'if False]'),
    }
    survived = []
    for label, (old, new) in mutants.items():
        assert old in src, label
        ns = dict(globals())
        exec(src.replace(old, new), ns)
        try:
            if not run(ns["route"], ns["cites"]):
                survived.append(label)
        except Exception:
            pass
    if survived:
        sys.exit("notice.py route selftest: mutants survived: " + ", ".join(survived))
    print(f"notice.py route selftest: 4 routes ring as they should, {len(mutants)} mutants caught")


def reach_selftest():
    """Each way a notice is lost is named; a clean account passes; each
    mutant below misses one. The git half runs on a throwaway repo."""
    now = datetime(2026, 12, 12, tzinfo=timezone.utc)
    T = "2026-12-12T00:00:00Z"
    r = {"agents": {"AA": {"session": "session_a"}, "BB": {"session": "session_b"}, "CC": {"session": "session_c"},
                    "DD": {"session": "session_d"}, "EE": {"session": "session_e"}, "FF": {"session": "session_f"},
                    "GG": {"session": "session_g"}, "DA": {"session": None}}}

    def S(i, t, st="IDLE", up=T):
        return {"id": i, "title": t, "session_status": f"SESSION_STATUS_{st}", "updated_at": up}
    clean = sessions_of({"ccr": {"data": [S("session_a", "AA: a"), S("session_b", "BB: b"), S("session_c", "CC: c"),
                                          S("session_d", "DD: d"), S("session_e", "EE: e"), S("session_f", "FF: f"),
                                          S("session_g", "GG: g"), S("session_x", "Unrelated")]}})
    good = {"core:x": ("AA", r["agents"])}
    broken = dict(clean)
    del broken["session_a"]                                              # AA gone
    broken["session_b"] = S("session_b", "BB: b", "ARCHIVED")                  # BB archived
    broken["session_c"] = S("session_c", "(deprecated) c")                     # CC replaced
    broken["session_d"] = S("session_d", "something else")                     # DD untitled
    broken["session_e2"] = S("session_e2", "EE: new e")                        # EE has a new session
    broken["session_h"] = S("session_h", "HH: unknown")                        # HH not in the roster
    broken["session_f"] = S("session_f", "FF: f", up="2026-11-01T00:00:00Z")   # FF quiet: a note
    broken["session_g"] = {**S("session_g", "GG: g"), "status_bucket": "SESSION_STATUS_BUCKET_FAILED"}
    stale = {"core:y": ("GG", {**r["agents"], "GG": {"session": "session_old"}}),
             "core:z": ("FF", {**r["agents"], "EE": {"session": "session_e"}}),
             "core:w": ("BB", {**r["agents"], "AA": {"session": "session_a2"}})}
    want = ["AA:", "BB:", "CC:", "DD:", "EE:", "HH:", "core:y"]

    def run(fn):
        b0, n0 = fn(r, clean, good, now)
        b1, n1 = fn(r, broken, stale, now)
        errs = [f"clean account flagged: {b0 + n0}"] if b0 or n0 else []
        errs += [f"{w} not named" for w in want if not any(x.startswith(w) or f"branch {w}" in x for x in b1)]
        errs += ["core:z flagged for EE, whose live session is not settled"] if any("core:z" in x for x in b1) else []
        errs += ["core:w flagged for AA, whose roster line is itself the problem"] if any("core:w" in x for x in b1) else []
        errs += ["CC not called replaced"] if not any(x.startswith("CC:") and "replaced" in x for x in b1) else []
        errs += ["FF's quiet note missing"] if not any(x.startswith("FF:") for x in n1) else []
        errs += ["GG's failed note missing"] if not any(x.startswith("GG:") and "failed" in x for x in n1) else []
        errs += ["FF's quiet note counted as a problem"] if any(x.startswith("FF:") for x in b1) else []
        return errs

    errs = run(reach)
    if errs:
        sys.exit("notice.py reach selftest: " + "; ".join(errs))
    g = globals()
    src = __import__("inspect").getsource(reach)
    mutants = {
        "archived passes": ('s.get("session_status", "").endswith("ARCHIVED")', 'False'),
        "deprecated passes": ('title.startswith("(deprecated)")', 'False'),
        "any title passes": ("elif not title.startswith(f\"{p}:\")", "elif False"),
        "missing passes": ("if s is None:", "if s is None and False:"),
        "new session unseen": ("elif others:", "elif False:"),
        "unrostered unseen": ("if p not in agents:", "if False:"),
        "branches unread": ("for name, (owner, theirs) in sorted(branches.items()):",
                            "for name, (owner, theirs) in []:"),
        "branch held to the file roster": ('for p, sid in truth.items()',
                                           'for p, sid in ((q, a.get("session")) for q, a in agents.items() if a.get("session"))'),
        "quiet is a problem": ('notes.append(f"{p}: quiet', 'bad.append(f"{p}: quiet'),
    }
    survived = []
    for label, (old, new) in mutants.items():
        assert old in src, label
        ns = dict(g)
        exec(src.replace(old, new), ns)
        try:
            if not run(ns["reach"]):
                survived.append(label)
        except Exception:
            pass
    if survived:
        sys.exit("notice.py reach selftest: mutants survived: " + ", ".join(survived))

    with tempfile.TemporaryDirectory() as d:
        stamp = [1765500000]

        def git(*a, cwd=d):
            # Commits a minute apart, so newest-first is the order made.
            stamp[0] += 60
            env = {**__import__("os").environ, "GIT_COMMITTER_DATE": f"@{stamp[0]} +0000",
                   "GIT_AUTHOR_DATE": f"@{stamp[0]} +0000"}
            subprocess.run(["git", "-C", cwd, *a], check=True, capture_output=True, env=env)
        origin, work = f"{d}/o.git", f"{d}/w"
        git("init", "-q", "--bare", origin)
        git("init", "-q", "-b", "main", work)
        git("config", "user.email", "t@t", cwd=work)
        git("config", "user.name", "t", cwd=work)
        Path(work, "docs/register").mkdir(parents=True)

        def commit(roster_agents, sid, branch):
            Path(work, "docs/register/roster.json").write_text(json.dumps({"agents": roster_agents}))
            git("checkout", "-q", "-B", branch, cwd=work)
            git("add", "-A", cwd=work)
            git("commit", "-q", "--allow-empty", "-m", f"x\n\nClaude-Session: https://claude.ai/code/{sid}", cwd=work)
            git("push", "-q", origin, branch, cwd=work)
        commit({**r["agents"], "GG": {"session": "session_old"}}, "session_a", "a-0old")
        commit(r["agents"], "session_a", "a-branch")
        commit({**r["agents"], "GG": {"session": "session_old"}}, "session_g", "g-branch")
        commit(r["agents"], "session_dead", "dead-branch")
        commit(r["agents"], "session_a", "gate-scratch/AA")
        git("clone", "-q", origin, f"{d}/c")
        by = {a["session"]: p for p, a in r["agents"].items() if a["session"]}
        br = branch_rosters(f"{d}/c", by)
        names = {k.split(":", 1)[1]: v[0] for k, v in br.items()}
        if names != {"a-branch": "AA", "g-branch": "GG"}:
            sys.exit(f"notice.py reach selftest: branches read as {names}, want a-branch AA and g-branch GG")
        b, _ = reach(r, clean, br, now)
        if len(b) != 1 or "g-branch (GG)" not in b[0] or "GG" not in b[0].split("for ")[1]:
            sys.exit(f"notice.py reach selftest: the git half gave {b}")
    print(f"notice.py reach selftest: {len(want)} losses named, the clean account passes, "
          f"{len(mutants)} mutants caught, branches read from git")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("roster")
    s = sub.add_parser("session")
    s.add_argument("role")
    c = sub.add_parser("compose")
    c.add_argument("--from", dest="src", required=True)
    c.add_argument("--to", dest="dst", required=True)
    c.add_argument("--rows", required=True, help="comma-separated: OA-17, re:OI-50")
    c.add_argument("--rev", required=True, type=int, help="your tab's rev after the write")
    c.add_argument("--summary", required=True, help="one line: what the rows ask or answer")
    sub.add_parser("parse")
    sub.add_parser("selftest")
    g = sub.add_parser("ping")
    g.add_argument("--from", dest="src", required=True)
    g.add_argument("--to", dest="dst", required=True)
    g = sub.add_parser("pong")
    g.add_argument("--me", required=True, help="your register prefix")
    g.add_argument("--session", required=True, help="your own session id (get_session)")
    g.add_argument("--from-session", required=True, help="the ping's from-session")
    g = sub.add_parser("check")
    g.add_argument("--from-session", required=True, help="the pong's from-session")
    g = sub.add_parser("route")
    g.add_argument("--digest", required=True,
                   help="the register-reader's route read: one JSON object a line (ref/route.md)")
    g.add_argument("--state", default=str(ROUTE_STATE), help=f"default {ROUTE_STATE}")
    g.add_argument("--write", action="store_true", help="keep the new state (after the notices are sent)")
    g.add_argument("--check", help="the register-reader's ring check of the dry run's rings: one JSON object "
                   "a line; a pair it shows answered, or asked nothing, is not rung (ref/route.md)")
    g = sub.add_parser("fresh")
    g.add_argument("--from", dest="src", help="the notice's sender (its from=): a note on its unswept working branch")
    g.add_argument("--git", default=".", help="the checkout to judge (default: here)")
    g = sub.add_parser("reach")
    g.add_argument("--sessions", required=True, help="list_sessions(mine: true, limit: 100) saved as JSON")
    g.add_argument("--git", action="append", default=[],
                   help="a checkout whose remote branches' rosters are read (repeat; default: this repo)")
    a = p.parse_args()

    if a.cmd == "roster":
        for k, v in roster()["agents"].items():
            print(f"{k}  {v['session'] or '-':34}  tab {v['tab']}  {v['title']}")
    elif a.cmd == "session":
        s = role(roster(), a.role)["session"]
        if not s:
            sys.exit(f"notice.py: {a.role.upper()} has no session to notify; the row waits for its session start")
        print(s)
    elif a.cmd == "compose":
        print(compose(a))
    elif a.cmd == "selftest":
        selftest()
        route_selftest()
        reach_selftest()
        fresh_selftest()
    elif a.cmd == "parse":
        f = parse(sys.stdin.read())
        if f is None:
            sys.exit("notice.py: not a register notice")
        print(json.dumps(f))
    elif a.cmd == "ping":
        print(ping(a))
    elif a.cmd == "pong":
        print(pong(a, sys.stdin.read()))
    elif a.cmd == "check":
        f, bad = check(a, sys.stdin.read())
        if bad:
            sys.exit(f"notice.py: {f['from']}'s pong of {f['date']}: " + "; ".join(bad))
        print(f"{f['from']} reached at {a.from_session} ({f['date']})")
    elif a.cmd == "route":
        r = roster()
        sp = Path(a.state)
        state = json.loads(sp.read_text()) if sp.exists() else {}
        digest = [json.loads(l) for l in Path(a.digest).read_text().splitlines() if l.strip().startswith("{")]
        cleared = []
        if a.check:
            for c in check_lines(Path(a.check).read_text()):
                digest.append({"id": "check", "by": c["agent"], "re": c["id"]})
                cleared.append(c)
        st, ring, stuck = route(r, state, digest)
        for c in cleared:
            print(f"checked: {c['id']} not rung for {c['agent']}: "
                  + (f"answered in {c['answered_by']}" if c.get("answered_by") else "asks nothing of it")
                  + f" ({c['why']})")
        for q, rows in ring.items():
            print(f"== ring {q} ({r['agents'][q]['session']})")
            print(route_notice(r, q, rows, st["route"]))
        for x in stuck:
            print(f"stuck: {x}")
        print(f"route {st['route']}: {len(digest)} lines read, {len(ring)} agent(s) to ring, "
              f"{len(st['pending'])} row(s) waiting" + ("" if a.write else " (dry run: --write keeps it)"))
        if a.write:
            sp.write_text(json.dumps(st, indent=1, sort_keys=True) + "\n")
    elif a.cmd == "fresh":
        r = roster()
        by = {v["session"]: k for k, v in r["agents"].items() if v.get("session")}
        stale, notes = fresh(a.git, a.src.upper() if a.src else None, by)
        for x in notes:
            print(f"note: {x}")
        if stale:
            sys.exit("notice.py fresh: stale; merge before answering (register skill, section 3):\n  "
                     + "\n  ".join(stale))
        print("notice.py fresh: current (the newest SWEEP source)")
    elif a.cmd == "reach":
        r = roster()
        sessions = sessions_of(json.loads(Path(a.sessions).read_text()))
        by = {v["session"]: k for k, v in r["agents"].items() if v.get("session")}
        branches = {}
        for repo in a.git or [str(ROSTER.parents[2])]:
            branches.update(branch_rosters(repo, by))
        bad, notes = reach(r, sessions, branches, datetime.now(timezone.utc))
        n = sum(1 for v in r["agents"].values() if v.get("session"))
        for x in notes:
            print(f"note: {x}")
        if bad:
            sys.exit("notice.py reach: " + str(len(bad)) + " problem(s)\n  " + "\n  ".join(bad))
        print(f"notice.py reach: {n} roster sessions live and titled; {len(branches)} branch rosters agree")


if __name__ == "__main__":
    main()
