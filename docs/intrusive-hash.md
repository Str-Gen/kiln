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
allocates b empty bucket heads for each hook. Default b is 8. Require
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
index, including the empty case. These operations preserve all other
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
keys. No edit copies payloads or allocates storage.

For n linked records, insertion takes one hash and at most n equality
checks. Under simple uniform hashing, expected work is O(1 + n/b)
for constant-cost keys. Worst case is O(1 + n). Buckets do not grow
automatically. Clear visits each bucket and each member once, taking
O(b + n). All three operations use O(1) auxiliary space.
