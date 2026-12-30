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

## F282 · Restore a leaf

Use `history=StateHistory.deep` on start or connect for the target's
last recorded leaf. A saved leaf identifies the entire path because
each state has one immutable parent. Enter every state on that path
below the transition boundary in outer-to-inner order. The boundary
depends on the declared source and target. A transition reentering
an active target restores its current leaf, taking precedence over
any older record. No saved state means normal initial descent.

`history=StateHistory.shallow` is equivalent to history=True. Restore
only the last direct child, then its initial path. Omitting history
or passing False follows initial children throughout. Neither form
implicitly consults the saved record of a descendant. A leaf target
always resolves to itself.

Configuration checks, rule priority, guards, held event release,
callback order and failures follow the original contract. Adding
a rule is amortized O(1). Start requires a stopped machine and a
valid state. Resolve and enter in O(1+depth) plus callbacks using
the reusable path buffer. Restoration adds O(1+depth) worst-case
time and O(1) scratch to a transition, retaining the original bound.
An entry failure publishes no state or history changes.

## F283 · Clear saved history

`clear_history(state, history)` forgets just the selected record
of that state. Omit history to clear both records of the same state.
Both forms check the ID before writing, raise invalid_state for an
unknown ID and take O(1). Neither touches descendants or ancestors.
In particular a saved deep path still works if an intermediate
state's own record has been erased. Use `clear_history()` to clear
both records of every state in O(number of states) time.

All three calls use constant scratch space, permit repeated clears,
and work before start, after stop or between event deliveries. A
cleared record reads as absent. Restoration uses initial descent
until the next departure records history again. Clearing during an
active configuration does not cancel reentry from the current leaf.
No callbacks run, no queued events change and rules stay in force.

## F284 · Enter with the triggering event

Implement `StateActions.enter_transition(mut self, entry: StateEntry,
event: Self.Event) raises` to initialize each state on a transition.
This replaces the ordinary enter call for that state. Its default
implementation calls `enter(entry.state)`. Start still uses enter,
including when restoring history, because no event caused it.

After the transition action succeeds, call enter_transition once
per entered state from outermost to innermost. The event is the
same immutable borrow as for the guard and transition, including
during replay. Do not retain it or reenter the machine. The
StateEntry can be copied and retained. Its fields describe the
transition being attempted.

| Field | Meaning |
|---|---|
| state, depth | Current entering state and distance from its root |
| rule, source, target | Registration ID and declared rule endpoints |
| previous, leaf | Active leaf before dispatch and resolved destination leaf |
| history | Requested restoration mode, absent for ordinary entry |

A history request is visible even if no record exists. All fields
except state and depth stay constant across one path. A callback
error stops that path. As for transition failure, no new leaf,
history or queue change is committed for that event. A failed
direct input is consumed. A replay failure puts its event back
at the front. Effects already recorded by the actions survive.

Forming the record takes O(1) per entry without copying an event.
The iterative ancestry buffer stores O(1 + maximum depth) IDs.
Callbacks add their own time, storage and error behavior.
