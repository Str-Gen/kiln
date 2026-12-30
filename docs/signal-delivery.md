# Signal order and delivery lifetime

Use these operations with the [single-threaded signal](event-signal.md).
The pinned standard library supplies List, Optional and ArcPointer.
It has no equivalent grouped callback engine. See the [Boost.Signals2
procedures](references.md#boostsignals2-delivery).

## F285 · Change a live priority

`signal.reprioritize(link, group, front=False)` returns true for
a connected registration of this signal. The link can be blocked.
Move that registration to the end of the given integer group, or
to its beginning when front is true. Do this even if the group
did not change. Smaller groups run first. Other registrations
retain their relative order. No callback runs. Return false and
change nothing for a foreign, disconnected or orphaned link.

`link.group()` returns its most recently assigned group in O(1)
time and space, even after disconnection. All copies see changes
immediately. Moving the registration preserves identity, blockers,
guards and the live count. Moving the signal preserves that identity
as well. Each active delivery keeps its original order, while a
new delivery, including a nested one, sees the change.

The list stays sorted by group. Remove the single matching link
then insert at the lower or upper group boundary by binary search.
Detach shared storage before any list mutation. Old snapshots
only traverse their retained order and check current eligibility.
For n stored records an update costs O(1+n) time and up to O(n)
extra space when an active snapshot retains the old order.

## F286 · A single invocation

Pass `once=True` to connect for a one-shot link. The default is
false. Emit and visit first check eligibility. Immediately before
the first invocation, disconnect the link. The callback receives
an already disconnected identity and still returns its owned result.
A nested emission cannot run the callback again. A callback or
consumer error leaves the disconnection committed.

Blocking the link, ending an earlier visit or raising before its
turn leaves the link untouched. Moving the registration to another
group preserves the flag. An empty delivery still returns no result.
One-shot delivery costs O(1) additional time per eligible slot and
constant extra space. The same collection rules apply to the
disconnected record as after an explicit disconnect.

## F287 · Bound nested emission

`Signal[State, Event, Result](max_depth=d)` requires d ≥ 1 and
raises SignalDeliveryError.invalid_depth otherwise. The existing
no-argument form keeps its nonthrowing initialization and defaults
to Int.max. Set a limit low enough for the application's stack
when callbacks can recurse. Construction takes O(1).

`depth()` counts active deliveries on this owner in O(1). It is
zero outside delivery, one during an outer call and increases
by one for each nested call. Emit counts once even though it uses
visit. A visit stays active while consuming each result. A new
delivery that would exceed the limit raises depth_limit before
taking a snapshot or invoking any listener. This also applies
when no eligible listeners remain. The caller can catch the
error and finish the outer delivery normally.

Each successful admission holds a reference to its original
owner and balances one increment on every return or error.
Moving a signal preserves the count. Replacing the receiver
inside a callback gives the replacement its own count and limit.
The outer cleanup still belongs to the old owner. Nested calls
take fresh snapshots and finish before their caller continues.
Tracking adds O(1) per call and O(d) total stack space at depth d,
excluding callbacks and retained snapshot contents.

## F288 · Disconnect after delivery

`link.disconnect_after_delivery()` called outside an emission
disconnects immediately. During delivery it schedules the removal
of this identity at the end of its owner's outermost delivery.
Calling it again has no added effect. A disconnected link stays
disconnected. `link.pending_disconnect()` reports whether a live
link has a scheduled removal. Copies see the same state.

Until the outermost exit, the listener remains counted and eligible
in the current and nested calls, subject to normal blocking and
one-shot rules. A pending removal follows the identity through
priority changes. Ordinary disconnect, scope exit, a one-shot call,
owner destruction and disconnect_all still disable it immediately.
Replacement connections have their own identities. Return, early
stop and error all finish pending removals. A caught inner error
alone does not complete the outer call.

The first request appends just the shared status to the owner's
queue. A flag prevents duplicate entries. The status has no pointer
back to the owner, so the queue creates no ownership cycle. The
outermost exit scans these statuses, decrementing the live count
only for those still active. The query takes O(1). A request costs
amortized O(1), with O(k) worst-case growth for k queued identities.
The final scan takes O(k) time. Unrelated deliveries need no scan.
Allocated queue storage can reach O(k) for the largest batch on a
live signal. Collection of disconnected slots remains independent.
