# Hierarchical state machines

[Light switch](../examples/state_machine.mojo) · [Guards](../examples/state_guards.mojo) · [History](../examples/state_history.mojo) · [Deferral](../examples/state_deferral.mojo) · [Review](f-series/review-wave39.md)

`StateMachine[Actions]` owns its actions, a forest of states,
ordered rules and a bounded queue of pending events. The machine
and its events can be move-only. There is one active leaf at a time.
All callbacks run synchronously. Do not reenter the machine.

## Configuration and dispatch

Implement `StateActions` with an `Event` type and a stable, side-effect-free
`signal(event)` returning a nonnegative integer. The remaining methods
have defaults. They can mutate action state and borrow the event for
the call. Only `allow` returns a value, a Boolean.

1. Call `add_state()` for a root or `add_state(parent)` for a child.
   The parent must already exist. State IDs start at zero. The first
   child is initial unless `set_initial(parent,child)` selects another.
2. Use `connect(source,signal,target)` to add an external transition.
   Transition IDs start at zero. Pass `guarded=True` to consult
   `allow(rule,event)`. Register `defer_event(state,signal)` to hold
   an event until the state exits.
3. Call `start(state)` to enter the full ancestry and descend to a leaf.
   The first successful start freezes configuration, including after
   a stop. `state()` gives the optional leaf. `is_active(id)` includes
   its ancestors.
4. `dispatch(event)` consumes the event, even on failure. Try the leaf's
   rules in registration order, then its parent's rules and so on.
   A false guard continues the search. If none matches, call
   `unmatched(event)` once.
5. Call `stop()` for exit callbacks, history recording and disposal of
   pending events. Calling it while stopped does nothing. Destruction
   releases owned storage without invoking exit callbacks.

A transition leaves states from the leaf up to the common ancestor
of source and target. Exclude that ancestor unless it is the source
or target itself. Call `transition(rule,event)`, then enter from the outside in.
Each entry uses `enter_transition(entry,event)`, which forwards to
`enter(entry.state)` by default. See [entry metadata](state-history.md#f284--enter-with-the-triggering-event).
Self-transitions leave and reenter. With `history=True`
on start or connect, use the destination's most recently active
**direct child**, falling back to the initial one. Descend from there
along initial children. Reentry can restore the child being exited.

## Deferral, limits and failure

Capacity defaults to 64 and bounds held and ready events together.
On a successful exit, prepend the events held by departing states
to the ready queue in their original order. Other events stay held.
`dispatch` processes at most `replay_limit` ready events (default 1,024).
Its `DispatchReport` gives the initial `DispatchStatus` (`transitioned`,
`unhandled` or `deferred`), the count replayed and the remaining ready
count. Replayed events can be deferred again.

Drain a backlog with `replay(limit)` before submitting new events.
It returns the number processed. `pending()` counts both queues and
`ready()` counts those eligible for replay. A failing replay restores
its event at the front. Previous successful events stay committed.
Callbacks complete before changes to the leaf and history. Side effects
inside actions remain visible even when a later callback raises.

`StateError` covers invalid IDs, child relations, signals, capacity
or limits, frozen configuration, start and stop preconditions, full
queues and attempts to bypass ready events. Callback errors propagate.

## Cost and scope

Appending a state or rule takes amortized O(1). For depth d,
r inspected rules and q held events, a transition takes O(d+r+1)
plus callbacks and O(q) if it releases held events. Charge each
replayed event separately. The queues grow on demand and can
retain capacity. Total space is O(states + rules + capacity),
excluding user payload storage. Searches and ancestry walks are
iterative. See [state history](state-history.md) for deep restoration.
Parallel regions and asynchronous scheduling are outside the contract.
