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

## F262 · Find a tuple prefix

[Example](../examples/index_prefix.mojo) · [Tests](../tests/test_index_prefix.mojo)

For a Tuple secondary key, `store.prefix(parts)` yields the
group whose leading fields are order-equivalent to the supplied
tuple. Use the same field types as the key in the same order.
Supply zero through all fields. An empty tuple selects the entire
view. A full tuple gives the same records as equal_range. A miss
or empty store yields nothing. There is no need to specify a
minimum or maximum value for the omitted fields.

Compare successive fields at compile-time indices until finding
an ordering difference or exhausting the prefix. This comparison
partitions the ordered tree into three consecutive groups. The
first descent skips strictly smaller prefixes and the second skips
equal ones too. Iteration then uses the complete secondary order,
including insertion tickets. Ownership and invalidation are as for
equal_range. With p fields in the query, allow O(1+p log(n+1)+k)
work for k results, O(1) scratch and no field copies. Count actual
field comparison costs separately.

On the pinned compiler, std.builtin._enum.__TupleLike supplies
the indexing constraint on the associated secondary type. This
is a private stdlib trait. Recheck that import and the
[compile rejection](../tests/compile_fail/multi_prefix_type.mojo)
on compiler upgrades. Ordinary scalar keys need no tuple constraint
for other operations.
