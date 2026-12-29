# Intrusive AVL multiset

## F213 · Hooks and ownership

[Example](../examples/intrusive_avl_hooks.mojo) · [Tests](../tests/test_intrusive_avl_hooks.mojo)

Place `AVLNode(key, value)` records in a list or array. Each record owns
its key and payload, including move-only values, and has a hook with
parent, left, right and exact height fields. All links are positions
in the borrowed span. Unlike the [owning AVL set](avl-tree.md), the
index does not allocate or free individual nodes.

`IntrusiveAVL(Span(rows))` exclusively borrows a mutable, fixed span,
initially with no linked records. A record is free, bound but detached,
or linked. A free slot has a distinct parent sentinel. Height zero separates
a bound detached slot from a root. A nonroot member has a parent slot.
The constructor checks the whole span for existing claims before marking
any record bound.
An overlap raises `HookError.already_bound`, leaving every hook unchanged.
Disjoint spans are independent. Dropping the view clears every claim,
including linked records, without moving or destroying keys or payloads.
A move transfers this duty in O(1).

Use zero-based indices relative to the span. `capacity()` counts all
slots. `len(index)` counts only linked slots. `linked(i)` works on any
valid slot. `key(i)` returns a read-only borrow and `value(i)` gives
access to the payload, including on detached records. An invalid index
raises `HookError.invalid_index`. Keep records in place and use only
the view for access while bound. Do not mutate keys through aliases.
Use `node.bound()` and `node.linked()` to inspect hook state outside a
binding. End outstanding borrows before moving or freeing records.

For N slots, construction and destruction take O(1 + N) time. They
scan every slot for binding or release. Empty spans are valid. Each
hook and the view use constant space. Queries above are O(1). Record
construction moves in its two arguments once. No payload operation is
required to bind, query or drop the index. The pinned standard library
provides storage and borrowed spans, with no intrusive ordered index.

## F214 · Ordered insertion

[Example](../examples/intrusive_avl_insert.mojo) · [Tests](../tests/test_intrusive_avl_insert.mojo)

`insert(i)` links a detached slot. Repeated keys are valid. A second
insertion of the **same slot** raises `HookError.already_linked`
without changing the tree. The optional compile-time comparator `less`
defaults to `<`. Supply a pure strict weak ordering. Equivalent keys
compare false in both directions. The in-order sequence places later
arrivals after earlier equivalent slots.

`first()` and `last()` return optional slot indices, empty if the tree
is empty. `before(i)` and `after(i)` return the adjacent slot, or
`None` at that end. They require a valid linked slot. A detached one
raises `HookError.wrong_owner`. `height()` returns zero for an empty
tree and otherwise the cached height in O(1).

Follow CLRS, fourth edition, chapters 12 and 13 for search, successor
and rotations. A missing child has height zero. Descend left only
for a strictly smaller key. The resulting gap is the upper bound.
Recompute heights from the new leaf towards the root. If left and right
heights differ by two, rotate the taller child up. For an inward-leaning
child, first rotate its taller subtree up. The rotations preserve
in-order position, repair both parent directions and update the
demoted node before the promoted node. Stop once the repaired subtree
retains its old height. All higher balance factors are unchanged.
With child heights differing
by at most one, the minimum node count at height h obeys
N(h) = 1 + N(h−1) + N(h−2), N(0) = 0, N(1) = 1. Thus height is
O(log(n+1)) for n linked records. Search and repair take O(log(n+2))
worst-case time with constant-time comparisons. Each navigation call
has the same worst-case bound. A complete walk costs O(1 + n) because
each link is crossed at most twice. All paths use constant scratch.

## F215 · Equivalent keys

[Example](../examples/intrusive_avl_equal_range.mojo) · [Tests](../tests/test_intrusive_avl_equal_range.mojo)
· [Invalidation probe](../tests/compile_fail/intrusive_avl_stale.mojo)

`lower_bound(key)` returns the first slot whose key does not precede
the query. `upper_bound(key)` returns the first strictly later slot.
Both return `None` if no such slot exists. The half-open interval
between these bounds is precisely the set of equivalent keys under
the selected ordering. `equal_range(key)` computes the two endpoints
once and yields slot indices in stable order. It retains a borrow of
the tree and does not retain the query. Missing keys and empty trees
give empty ranges. End iteration and discard all cursor copies before
moving or structurally editing the tree.
The cursor carries an interior origin for tree links. A mutating
call invalidates copies even if that call leaves the order unchanged.

On a candidate, descend left looking for an earlier qualifying slot.
Otherwise the entire left subtree and the current node precede the
boundary. Keeping the last candidate therefore finds the first slot
at the boundary. Each descent takes at most one comparison per level,
O(log(n+2)) worst-case. Successor traversal over k matches visits at
most O(k) interior links and O(log(n+2)) links at the two fringes,
giving O(log(n+2) + k) time and constant scratch for the complete
query with constant-time comparisons. No key or value copy is needed.

## F216 · Unlink and reuse

[Example](../examples/intrusive_avl_unlink.mojo) · [Tests](../tests/test_intrusive_avl_unlink.mojo)
· [Invalidation probe](../tests/compile_fail/intrusive_avl_unlink_stale.mojo)

`unlink(i)` detaches exactly slot i. It returns the next slot in the
old order or `None` if i was last. A detached slot, including any valid
slot in an empty tree, raises `HookError.wrong_owner`. Errors leave the
tree unchanged. Reinserting an unlinked slot places it after current
equivalent keys. `clear()` detaches all linked slots and preserves
bindings. It does nothing on an empty tree. Both operations invalidate
ranges. All slot numbers and addresses remain stable. Keys and payloads
stay in their original records, with no moves, copies or destruction.

With at most one child, replace the target by that child. Otherwise
transplant the successor slot itself, using CLRS, fourth edition §12.3.
The successor has no left child, so its right child can fill its old
position. If the successor is already the target's right child, keep
its right subtree. Repair heights and balance from the lowest changed
parent towards the root. Assign the successor the old height of the
target subtree before repair. If propagation stops below the successor,
its new left and right subtrees have the same heights as the target’s
original children. Otherwise repair recomputes its height. Only this ancestor
path can lose a level. The same rotations as insertion restore balance
at each level, including when a heavy child has equal-height subtrees.
Slot removal needs O(log(n+2)) worst-case time with no key comparisons.
Clear traverses links in postorder, severing each child edge before
descending and following parents back. It visits only the n linked
records in O(1 + n) time. Both algorithms use O(1) scratch.
