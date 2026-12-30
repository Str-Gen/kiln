# Single-threaded callbacks

Use [`Signal[State, Event, Result]`](../examples/event_signal.mojo)
for synchronous delivery. One owner holds ordered callbacks. The
caller supplies mutable state and a read-only event for each call.
These arguments and the result can be move-only types. For numeric
waveforms and filters see [signal processing](signals.md).

Pass a noncapturing function to `connect`. Its arguments in order
are the mutable signal, mutable state, event and current `Connection`.
The function can raise and must return an owned result. Put mutable
context in the state parameter. Each registration gets its own
identity, even for the same function. The optional `group` is an
integer, default zero. Lower groups run first. Within a group,
append by default or prepend with `front=True`. See [priority
changes and one-shot delivery](signal-delivery.md) to reorder
a live registration or consume it on the first eligible call.

`emit(state, event)` returns the last delivered value as an
`Optional`, empty if no callback ran.
[`visit(state, event, consume)`](../examples/signal_results.mojo)
passes each owned result to a consumer that can capture local state.
Returning false stops delivery and makes `visit` return false.
Exhaustion returns true. A callback or consumer error propagates
immediately. Earlier changes remain in effect.

## Connection lifetime

- `len(signal)` counts connected slots, including blocked ones.
  `link.connected()` checks liveness. Copies of the same connection
  compare equal. `link.disconnect()` permanently disables delivery
  through that identity. Repeating the call is harmless.
- [`ScopedConnection(link)`](../examples/scoped_connection.mojo)
  disconnects on destruction. `release()` returns the link and
  disarms the scope.
- [`ConnectionBlock(link)`](../examples/connection_block.mojo)
  temporarily disables a slot. Use `initially_blocked=False` for
  an inactive guard. `block()` and `unblock()` are idempotent.
  Each guard has one vote. `blocking()` reports the guard's own
  vote. `link.blocked()` reports whether this registration would
  be skipped, including permanent disconnection.
- Guards are movable. Use `with` for a lexical scope. Mojo can
  destroy an ordinary local after its last use. Both scopes clean
  up on normal or exceptional exit.
- Moving the signal preserves registrations. Destroying the owner
  disconnects them, including when handles or guards outlive it.
  `disconnect_all()` removes all current callbacks. New connections
  remain possible.

## Reentrant delivery

Each call snapshots the order on entry. New registrations become
visible in the next emission, including a nested emission. Blocking
and disconnection apply immediately to callbacks still waiting.
A callback can safely disconnect itself and return its result.
Clearing or replacing the signal during a call skips all pending
registrations from the previous owner. Bound recursion in the
caller or use [max_depth](signal-delivery.md#f287--bound-nested-emission).
[Deferred disconnect](signal-delivery.md#f288--disconnect-after-delivery)
keeps a listener eligible until the outermost call finishes. All uses of a signal, its connections and its guards must
stay on one thread.

Let n count stored registrations including disconnected records.
Delivery scans up to n records with constant extra space per call
apart from callback work and mutations. Connecting takes O(n) worst
case. Changes to a list held by a running emission can temporarily
retain both versions. `collect()` drops disconnected records in O(n)
time and space and returns the number removed. Insertion also sweeps
when at least half the records are disconnected and n ≥ 32.
`disconnect_all()` takes O(n). Handle operations and `len` take
constant time, amortized for deferred removals. Outermost return
also costs O(k) for k queued removals. Dormant handles retain
status and owner bookkeeping.

[Design and measurements](f-series/review-wave30.md) ·
[Boost.Signals2](references.md#boostsignals2)
