# Intrusive treap

## F321 · Fixed records and claims

`TreapNode(key, priority, value)` moves its three fields and adds four
machine words for parent, left, right and subtree count. A count of
zero denotes a detached record. A free hook has parent −2. A bound
detached hook or a linked root has parent −1. An absent child is −1.

`IntrusiveTreap(Span(rows))` exclusively borrows all slots, including
detached ones. The caller retains the records. Keep storage, record
positions, keys, priorities and both strict weak orderings stable until
release. Access records through this view while it lives. Its read-only
`key(i)` and `priority(i)` and mutable `value(i)` borrow the storage
even when slot i is detached. Slot indices start at zero within the
supplied span. An invalid slot raises `HookError.invalid_index`.
`linked(i)` tests membership. `len(tree)` counts members, `capacity()`
counts slots and `root()` returns an optional slot, initially absent.
All these operations and moving the view take constant time and space.

Binding checks all records before writing any hook. An overlap raises
`HookError.already_bound` without changes. Binding and dropping take
O(1 + capacity) time and constant scratch, also for an empty span.
Dropping releases every claim without moving or destroying records.
The caller can then inspect `bound()` and `linked()` or reuse the slots.
See [Boost overlap and controls](references.md#intrusive-treap).
