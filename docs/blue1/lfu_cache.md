# D04 · Least frequently used cache

[Example](../../examples/lfu_cache.mojo) · [Native contracts](../../tests/test_lfu_cache.mojo)

`LFUCache[K,V](limit)` reserves a fixed array for limit records and
starts empty. A negative or byte-unrepresentable limit raises first.
The reservation uses uninitialized capacity managed by List. Keys must
be copyable with stable, consistent hashing and equality. Values can
be move-only.

* `put(key, value)` consumes both arguments even on error. At zero
  capacity it returns the incoming pair. A replacement keeps the old
  key, destroys the previous value and counts a hit. Before admitting
  a new key at capacity, evict the **existing** minimum-frequency key,
  breaking ties by oldest last use. Transfer it as an owned optional
  [CacheEntry](lru_cache.md). Return None without eviction. A new
  binding starts at one, even for a previously evicted key.
* `get(key)` counts a hit and returns a copy for copyable values.
  `touch(key)` counts a hit without copying. A miss returns None or
  false respectively, without advancing age. Every hit and admission
  advances a UInt64 age. A hit at maximum frequency or a use with
  no age left raises before any cache change, including eviction.
* `peek(key)` returns a read-only borrow without counting a hit and
  raises on absence. Finish using it before mutation, movement or
  destruction. `frequency(key)` returns an optional count and
  `victim()` an optional copy of the next eviction key. Neither
  changes priority. Missing keys or an empty victim query give None.
* `len(cache)` and `capacity()` take constant time.

## Invariant and cost

A hash map (CLRS 4th ed., chapter 11) finds the slot of a key. Buckets
of equal frequency form a doubly linked list (chapter 10) by increasing
count, and each bucket links its slots from oldest to most recent use.
A hit moves one slot from the bucket for f to the tail of the bucket
for f+1, which is the direct successor or is created there, so both
orders hold without a search. A lone resident raises its bucket's count
in place unless the successor already has it. An emptied bucket is
recycled, so there are never more buckets than bindings. The victim is
the head of the first bucket. On eviction, remove both links before
transferring the entry and reuse its slot. A new low-count entry never
competes against its own admission. Counter checks precede destructive
steps. Allocation follows Mojo collections.

With well-distributed hashing, lookup and hits take expected O(1) and
put takes expected amortized O(1). `victim()` takes worst-case O(1). A
probe may visit O(n+1) slots, and a put that grows or cleans the hash map
takes expected O(n+1), worst O((n+1)²) under collisions. Add hashing,
comparison, copying, movement and destruction costs. The hash map makes
one extra key copy per admission. An array reservation during
construction prevents slot growth on insertion. Space is O(limit+1) and
destruction visits O(limit+1) slots.

## Review and evidence

[Boost replay](horizon.md#d04) covers successful small counter changes
and the exact victim sequence. Independently, the pinned stdlib Dict
tracks values, frequencies and step numbers. Scan it to check the full
state at each of 4,096 steps for each of five limits using seed 401.
Two in three requests use a three-key hot subset. A two-key tie in
which both residents have count two forces admission above a new
count of one. Each step also walks every bucket and link. A chain of
40 distinct counts is collapsed into one bucket and drained again.
Inject UInt64.max frequency and then the last usable age. Failed updates must preserve
the value, both counts, age and next victim. A move-only probe
checks replacement, eviction, failed admission, owner transfer and
512 hits with no payload movement.