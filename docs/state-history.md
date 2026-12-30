# State history and nested entry

See the [single-region machine](state-machine.md) for rule priority,
callback failure and event ownership. The pinned standard library
supplies Optional, List and Deque. It has no matching statechart
engine. See the [Boost.Statechart comparison](references.md#booststatechart-deep-history).

## F281 · Inspect committed history

`remembered(state, history=StateHistory.deep)` returns an optional
state ID by value. For shallow history the ID is the last direct
child that exited. For deep history it is the active leaf on that
same departure. Neither lookup consults the current configuration
or follows initial children. A state may be active now with an
older saved record. A leaf or a state with no departures has no
record. Any unknown ID raises invalid_state, even before start.
The call is read-only, O(1) time and space and valid while stopped.

During a successful transition or stop, visit the old leaf and
each departing ancestor. For every direct parent link crossed,
save both the child and the same original leaf in the parent.
This includes the link to a surviving parent when switching
siblings. More distant ancestors outside the exit path keep their
records. Commit after every exit, transition and entry callback
succeeds. The frozen parent relation makes the stored leaf a
permanent descendant of that child. No subtrees are copied.
The two IDs per state keep total storage linear. Recording takes
O(1) per departing state with no allocation or recursion.
