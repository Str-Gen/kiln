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
The constructor checks the whole span for existing claims before marking any record bound.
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
