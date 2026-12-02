# RAU architecture: the diagrams, as text

The CCV RAU Architecture doc's diagrams are drawn components, which a
markdown export leaves as a one-line placeholder. `tools/snapshot-doc.py`
puts each one back as text, matched by its caption: the title, then every
box and arrow as the diagram draws them. Re-transcribe one only when that
diagram changes in the live doc.

## a warp context's states in RAU · 7 states, every move a RAU command or a peer's answer

*A warp context moves between tier 1 and PCA only on RAU commands.* Resident (tier 1) is the highlighted state.

- **Free** → Waiting to launch: CTA admitted.
- **Waiting to launch** → Resident (tier 1): slot free.
- **Resident (tier 1)** → Demoting: trigger accepted, place reserved.
- **Resident (tier 1)** → Free: exited, slot freed.
- **Demoting** → Parked in PCA: done, direction 0.
- **Parked in PCA** → Parked, ready: MIU or SYU ready.
- **Parked, ready** → Restoring: slot free, oldest.
- **Restoring** → Resident (tier 1): done, direction 1: activate.
- Note: a drained with refused = 1 sends a demoting warp to exit; a kill returns any state to free.
