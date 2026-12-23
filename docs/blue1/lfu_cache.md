# D04 · Least frequently used cache

[Example](../../examples/lfu_cache.mojo) · [Native contracts](../../tests/test_lfu_cache.mojo)

`LFUCache[K,V](limit)` reserves a fixed array for limit records and
starts empty. A negative or byte-unrepresentable limit raises first.
The reservation uses uninitialized capacity managed by List. Keys must
be copyable with a stable strict weak order. Equivalence under that
order identifies a binding. Values can be move-only.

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
  receives a new UInt64 age. A hit at maximum frequency or a use with
  no age left raises before any cache change, including eviction.
* `peek(key)` returns a read-only borrow without counting a hit and
  raises on absence. Finish using it before mutation, movement or
  destruction. `frequency(key)` returns an optional count and
  `victim()` an optional copy of the next eviction key. Neither
  changes priority. Missing keys or an empty victim query give None.
* `len(cache)` and `capacity()` take constant time.

## Invariant and cost

Two red-black maps (CLRS 4th ed., chapter 13) index the same live slots
by key and by (frequency,age). Ages increase strictly, so distinct
bindings cannot have equal priority. On a hit, removing the old priority
and installing the new one preserves both bijections. On eviction,
remove both mappings before transferring the entry. Reuse its slot
immediately. A new low-count entry never competes against its own
admission. Counter checks precede destructive steps. Allocation follows
Mojo collections.

All key operations and victim selection take worst-case O(log(n+2))
time at n live keys, with constant extra space and constant node
allocation work. Add actual element comparison, copying, movement and
destruction costs. The two indexes together make one extra key copy
per admission. An array reservation during construction prevents
growth on insertion. Space is O(limit+1) and destruction visits O(n+1)
initialized entries and nodes. Tree paths, removals and ownership
transfers run serially.

## Review and evidence

[Boost replay](horizon.md#d04) covers successful small counter changes
and the exact victim sequence. Independently, the pinned stdlib Dict
tracks values, frequencies and step numbers. Scan it to check the full
state at each of 4,096 steps for each of five limits using seed 401.
Two in three requests use a three-key hot subset. A two-key tie in
which both residents have count two forces admission above a new
count of one. Inject UInt64.max frequency while maintaining both
indexes and then the last usable age. Failed updates must preserve
the value, both counts, age and next victim. A move-only probe
checks replacement, eviction, failed admission, owner transfer and
512 hits with no payload movement.
