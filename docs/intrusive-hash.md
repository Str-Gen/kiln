# Intrusive hash indices

## F217 · Independent hooks

[Example](../examples/intrusive_hash_hooks.mojo) · [Tests](../tests/test_intrusive_hash_hooks.mojo)

`HashNode(key, value)` owns a key and payload. Supply a positive
compile-time hook count H, as in `HashNode[Int, Job, 2]`, to give a
record independent memberships. One hook is the default. Each hook
stores a bucket and neighboring slot indices. One cached hash belongs
to the key. These fields use O(H) space per slot. Initialization moves
in both arguments and takes O(H) work plus move costs.

`IntrusiveHash(Span(rows), buckets=b)` claims a fixed mutable span and
allocates b empty bucket heads for each hook. Default b is 8. Each hook
grows on its own as members arrive. For caller-managed buckets, as in
Boost.Intrusive, set the last compile-time parameter to `grow=False`. Require
b > 0 and a representable byte size per head array. Invalid counts
raise `HookError.invalid_range`. Allocation must fit available memory.
An overlapping claim raises `HookError.already_bound` before any slot
changes. Empty spans and disjoint slices are valid. Local indices start
at zero. Keep records stationary and access them exclusively through
the index until it drops. A move transfers the binding. Destruction
releases all hooks without copying, moving or destroying payloads.

`capacity()` counts slots. `size[h]()`, `bucket_count[h]()` and
`linked[h](i)` inspect index h, default 0. Check hook bounds at compile
time. Invalid slot indices raise `HookError.invalid_index`. `key(i)`
borrows a read-only key and `value(i)` borrows the payload, even when
detached. End outstanding borrows before moving or freeing records.
Outside the view use `node.bound()` and `node.linked[h]()`.

For N records, binding takes O(H(N + b)) work. The view owns O(Hb)
words at construction. Destruction resets NH hooks and releases H
arrays in O(H(N + 1)) time. Moving the view takes O(H) time. Queries
above take O(1). Unlike the [owning hash map](hash-probing.md) and
the pinned `Dict`, the index leaves key and payload storage with its
caller and supports several memberships per record.

## F218 · Unique insertion and detachment

[Example](../examples/intrusive_hash_insert.mojo) · [Tests](../tests/test_intrusive_hash_insert.mojo)

`insert[h](i)` links a detached slot if no equal key belongs to h.
Return true on insertion and false on a conflicting key in another
slot. Repeating the same slot raises `HookError.already_linked`.
`unlink[h](i)` removes one linked slot or raises
`HookError.wrong_owner` if detached. `clear[h]()` detaches the entire
index, including the empty case. `delete[h](i)` is the textbook name
for unlink. These operations preserve all other
memberships and leave records in place. Invalid indices and rejected
edits change nothing. Each key may therefore identify a different slot
in each index.

Use a pure, stable hash and equality relation. Equal keys must hash
identically. The default uses the pinned standard hash. CLRS, fourth
edition §11.2, gives the separate chaining model. Each bucket head
anchors a doubly linked list. The only possible duplicate is in the
bucket at digest mod b. Compare cached digests before key equality.
Only after excluding a duplicate, prepend in constant time and repair
the former head's backlink. Keeping both neighbors makes unlink by slot
O(1) even under adversarial collisions. Neither unlink nor clear hashes
keys. No edit copies payloads. Only a growing insertion allocates.

For n linked records, insertion takes one hash and at most n equality
checks. A new key that would leave more members than buckets first
rehashes its hook to max(2b, n+1) buckets from the cached digests.
Rejected insertions never resize. Slot numbers, addresses and other
hooks stay fixed, but bucket numbers change. Since b at least doubles,
the O(b + n) rebuilds sum to O(1) amortized per insertion. A rebuild
after a caller's shrink is charged to that `rehash` call, which already
visited every member. Load stays at most one, so under simple uniform
hashing insertion takes expected amortized O(1) work for constant-cost
keys. Worst case is O(1 + n).

With `grow=False` buckets change only through `rehash`. Expected work
is then O(1 + n/b), and insertion uses O(1) auxiliary space. Clear
visits each bucket and each member once, taking O(b + n). Unlink and
clear use O(1) auxiliary space.

## F219 · Lookup and buckets

[Example](../examples/intrusive_hash_lookup.mojo) · [Tests](../tests/test_intrusive_hash_lookup.mojo)
· [Invalidation probe](../tests/compile_fail/intrusive_hash_stale.mojo)

`find[h](key)` returns the matching slot or `None` if absent or empty.
`search[h](key)` is its textbook name.
`bucket[h](key)` returns the bucket number even on a miss. Both borrow
the query for one hash only. Find traverses exactly the one possible
chain up to a hit or its end. It checks full cached digests before key
equality, so distinct keys with identical digests remain distinct.
With growth this takes expected O(1) work, otherwise O(1 + n/b), and
O(1 + n) in the worst case. Bucket computation costs O(1) plus
the hash.

`bucket_slots[h](j)` borrows the current chain of slot numbers in
O(1) and yields each once, empty if the head is absent. New insertions
appear first. No order across a rebuild is promised. A fresh traversal
starts at the head. Copies cost O(1). Finish all uses before mutating
or moving the table, even when editing another index. The compiler
invalidates the interior chain origin on mutable calls. A traversal
or `bucket_size[h](j)` costs O(1 + k) for k members. Neither hashes
keys nor compares them. Both reject j outside [0,b) with
`HookError.invalid_index`. All queries use O(1) scratch.

## F220 · Rehash one membership

[Example](../examples/intrusive_hash_rehash.mojo) · [Tests](../tests/test_intrusive_hash_rehash.mojo)

`rehash[h](b)` requests exactly b buckets for index h, including a
shrink below the member count. With growth on, such a shrink lasts
until the next new key. Validate b as at construction. An invalid
request raises `HookError.invalid_range` without changing the table.
Requesting the current count does no work beyond the check. Empty
indices can grow or shrink. All slot numbers and addresses remain
stable, and other indices keep their bucket counts and chain order.
End iterator borrows before this call. Reacquire bucket numbers and
iterators afterwards.

Allocate the replacement heads before changing any link. Walk each
old chain once, saving the next slot before prepending the current
one to its new chain. The visited slots form the new chains and
the saved suffixes contain exactly the unvisited slots. No key is
rehashed or compared. For a old buckets, b new buckets and n linked
records, work is O(a + b + n) in the worst case, including a single
collision chain. Use O(b) additional space until the old head array
is released. Only the head arrays allocate. The default pinned
`Dict` has no matching external record or exact bucket-count interface.
