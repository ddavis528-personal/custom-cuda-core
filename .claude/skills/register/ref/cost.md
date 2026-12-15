# Register skill: cost and latency (moved from SKILL.md, 2026-12-12)


- **Idle:** costs nothing. Nothing runs between notices or sweeps.
- **Per notice:** one model turn for the receiver. It reads only the named
  rows.
- **Latency:** from row to receiver is the time `send_message` takes to
  deliver, plus the end of the receiver's current turn.
- **Compared with polling:** a model-driven poll every minute costs about
  1,440 wakes a day per agent. Each wake re-reads the session's cached
  context, which is several hundred thousand tokens in a long session. A
  shell loop could poll cheaply, but it cannot read the doc: the docs tools
  exist only inside a model turn. It would also die with an idle container.
