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

## F322 · Priority insertion

`insert(i)` links a detached slot after all equivalent keys. A linked
slot raises `HookError.already_linked` before any edit. An empty tree
accepts its first member as the root. The optional compile-time
`less` and `earlier` functions order keys and priorities independently,
both ascending by default. Priorities are caller-supplied. With equal
priorities an existing parent stays ahead of its new child.

The ordinary binary search uses the upper bound. Rotate the new leaf
over each parent that it outranks. Only its edge to that parent can
violate heap order. Each rotation preserves in-order identity and
changes just two subtree counts. Recompute the lower count first and
increment the ancestors above the last promotion. The root count is
the number of linked records.

As in the rotation and order-statistic arguments in CLRS, 3rd edition,
§§13.2 and 14.1, the search and repairs cost O(1 + h) time with constant
comparisons, h the previous height. No recursion or allocation is
needed. The worst case is linear even on distinct keys. Independent
uniformly permuted priorities give the random binary search tree
distribution, hence expected logarithmic search and update costs for
fixed edit sequences independent of priorities. No such assumption is
made for supplied ties, sorted priorities or adversarial choices.

## F323 · Ranges and positions

`first()`, `last()`, `before(i)` and `after(i)` return optional slots
in key order. The first two return None on empty input. The others
return None at a boundary and require a linked slot, as does `rank(i)`.
A detached slot raises `HookError.wrong_owner`. Rank is zero-based.
`nth(r)` returns the slot at a rank or None outside [0, len(tree)).

`lower_bound(key)` finds the first slot not ordered before the key,
`upper_bound(key)` the first strictly after it. Both return None past
the end. `equal_range(key)` returns equivalent slots in arrival order,
`count(key)` their number. `between(lo, hi)` yields slots in [lo, hi)
in the chosen order. Empty, equal or reversed intervals yield nothing.
No query retains a search key. Range iterators can be copied and must
be consumed before moving or structurally editing the view.

For rank, each move up from a right child adds the parent and its left
subtree. Selection uses the same counts going down. Count subtracts
the lower rank from the upper rank, treating a missing bound as the
tree size. Each query costs O(1 + h), plus O(k) for k successive
results because the in-order walk crosses each interior edge at most
twice. Scratch space is constant. The same height assumptions apply
as for insertion.

## F324 · Physical unlink and reuse

`unlink(i)` detaches exactly the linked record at slot i. It returns
the former next slot, or None for the last record. An unlinked slot
raises `HookError.wrong_owner`, including on empty input. Each
successful call preserves every claim, payload and other membership.
The removed slot may be inserted again as a new arrival. `clear()`
detaches all members and does nothing to an empty tree. Both edits
invalidate outstanding ranges.

Find the successor before changing links. When the target has both
children, promote the child with better priority, choosing the right
one on equivalence. This merges the two subtrees in order. Except
for the target on its way out, each promoted parent outranks or ties
every descendant. Splice out the target once it has at most one child.
Every remaining ancestor of the splice lost one descendant. Decrement
those counts after refreshing the rotated pairs. Time is O(1 + h)
including successor search and both boundary paths. No key comparison
is needed. Clearing removes each downward link once, walking back
through parent links in O(1 + n) time for n members. Both algorithms
use constant scratch even on a chain.
