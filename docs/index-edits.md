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
[field type](../tests/compile_fail/multi_prefix_type.mojo)
and [length](../tests/compile_fail/multi_prefix_length.mojo)
rejections on compiler upgrades. Check arity before instantiating
any field access. An out-of-range specialization in this generic
context crashed Mojo 1.3.0 during lowering. Ordinary scalar keys need no tuple constraint
for other operations.

## F263 · Modify an independent copy

[Example](../examples/index_modify.mojo) · [Tests](../tests/test_index_modify.mojo)

For a Copyable record, `store.modify(id, change)` looks up the
original primary key. An absent key (including an empty store)
returns False without copying or calling change. For a hit, copy
the record once and give change a mutable borrow of that candidate.
Change can edit both keys and the payload. On a primary conflict
return False. On success return True and retain the original
ticket. Propagate callback and capacity errors.

As with replace, failure leaves the live rows and both views
unchanged. All fallible validation precedes the first index change.
The copy must be independent for every mutation made by change.
Mutations through shared pointers and external callback effects
are outside this guarantee. Do not retain the callback borrow
or reenter the store. Finish all previous borrows before this call.

In addition to copying one record and running change once, allow
expected amortized O(log(n+2)) work and a constant number of
temporary records and keys. Include the cost of deep copies.
As for [replace](multi-index.md), allow O(n+1) temporary table
space on growth, with a linear probe in the worst case under
collisions and quadratic worst-case rehash work.

## F264 · Modify in place with rollback

[Example](../examples/index_rollback.mojo) · [Tests](../tests/test_index_rollback.mojo)

`store.modify(id, change, rollback=undo)` supports move-only
records. It borrows the live record mutably for change. A missing
key (including an empty store) returns False without callbacks.
On a hit call change once. Commit successful edits with the old
ticket and return True. On a primary conflict undo once and return
False. On a callback or capacity error undo once before propagating
the error. Undo must be nonthrowing and restore the whole record
even after a partial change. Capture any needed state beforehand.

The store checks the restored primary for equality and secondary
for order-equivalence. If either check fails it removes that row
and raises a rollback error, superseding the earlier error if any.
Restoring other fields and external effects is the caller's job.
Keep projections independent of mutable record state. The original
lookup key and all stored keys must remain stable. Finish previous
borrows before calling. Neither callback may retain its argument,
reenter the store or modify other rows through shared state.

The old secondary projection, unchanged ticket and original lookup
key identify the two old bindings throughout the fallible part.
Installing a changed primary first can fail without touching either
binding. On failure verify undo against the saved projections. Even
an invalid undo can be erased using those original bindings, followed
by ordinary swap removal and offset repair. On success only infallible
index updates remain. The record stays in place. Allow the same
time and table space as F263 plus callback costs, with O(1) saved keys
and no record copy. A bad undo can move rows during erase or shrink.
