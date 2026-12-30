# Composite keys and checked edits in MultiIndex

[MultiIndex](multi-index.md) owns each record exactly once. Its
primary hash key is unique. The secondary tree orders by key and
then by original insertion ticket, including after replacement.
Use the pinned Tuple for lexicographic composite keys. All fields
of a tuple primary key need consistent equality and hashing. All
fields of a tuple secondary key need stable strict weak orders.
No composite key wrapper is required.

## F261 · Find a complete key

[Example](../examples/index_composite.mojo) · [Tests](../tests/test_index_composite.mojo)

`store.equal_range(key)` borrows every secondary match, oldest
ticket first. Equivalent means that neither operand compares
less than the other. The key can also be scalar. No successor,
hash or artificial maximum sentinel is needed. A miss or an
empty store yields an empty range. `store.ordered()` borrows
the full secondary view in order, even when keys have no least
or greatest value.

Both views yield read-only records. End all cursor and element
borrows before any mutation, move or drop of the store. A cursor
copy takes constant time, points to the same records and advances
independently. Neither operation copies the query, keys or records.

For a group, descend the red-black tree twice, going left on
equality at the lower end and right on equality at the upper end.
This brackets even keys repeated across rotations. For a full
traversal descend to the leftmost node once. As in CLRS fourth
edition chapters 12–13, use parent links for successors. The
boundary paths have logarithmic height and each intervening edge
is traversed at most twice. For n rows and k results allow
O(1+log(n+1)) setup and O(1+log(n+1)+k) total work, O(1) scratch,
plus comparison costs. For full traversal k = n.
