"""Shared schema lookups for the generators and checkers.

One place resolves a payload field's width, because six tools do it and a
rule implemented six times drifts. A channel may override the global
`field_widths` map with its own `field_widths` object: that is how one field
name (`req_id`) carries a different width on each hop, each sized by that
hop's outstanding window.
"""

import re


def copy_base(c, f):
    """The field a fanout copy `f` repeats (schema fanout_copies; MA 659,
    AR-591, TI-948): '<field>_k<j>' for 1 <= j <= the channel's count for
    <field>, where <field> 'valid' is the slot's valid. None if `f` is no
    copy."""
    m = re.fullmatch(r"(.+)_k([1-9][0-9]*)", f)
    if not m:
        return None
    fc = c.get("fanout_copies")
    n = fc.get(m.group(1)) if isinstance(fc, dict) else None
    ok = isinstance(n, int) and not isinstance(n, bool)
    return m.group(1) if ok and 1 <= int(m.group(2)) <= n else None


def field_width(d, c, f):
    """Width expression for field `f` of channel `c`, or None if undecided.
    A fanout copy has its field's width; a copy of valid is one bit."""
    b = copy_base(c, f)
    if b is not None:
        return 1 if b == "valid" else field_width(d, c, b)
    own = c.get("field_widths", {})
    if f in own:
        return own[f]
    return d.get("field_widths", {}).get(f)
