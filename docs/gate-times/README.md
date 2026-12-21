# Gate records, one file per agent (Daniel, 2026-12-19)

Each line of `<PREFIX>.jsonl` is one gate an agent's `tools/gate-push.sh`
ran, green or red, written by `tools/gate-times.py record` and committed with
that agent's next push. Never edit these by hand; each agent appends only its
own file. Read them with:

    python3 tools/gate-times.py report  --records docs/gate-times
    python3 tools/gate-times.py regated --records docs/gate-times --repo .

How it works, and why: `.claude/skills/gate/ref/mechanics.md`, "Gate records".
