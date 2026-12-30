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
