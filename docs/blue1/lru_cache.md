# D01 · Least recently used cache

[Example](../../examples/lru_cache.mojo) · [Native contracts](../../tests/test_lru_cache.mojo)

`LRUCache[K,V](limit)` starts empty, raises on a negative limit and
allocates lazily. `capacity()` and `len(cache)` take constant time.
Keys must be copyable with stable, consistent hashing and equality.
Values may be move-only.

* `put(key, value)` consumes both inputs. A new key or updated binding
  becomes most recent. Replacement keeps the stored key and destroys
  the old value. An eviction transfers the least recent key and value
  in an owned optional `CacheEntry`. Capacity zero returns the incoming
  pair immediately. Otherwise no eviction returns None.
* `get(key)` refreshes a hit and returns a copy for copyable values.
  `touch(key)` refreshes without copying and reports success. A miss
  returns None or false respectively and leaves the order unchanged.
* `peek(key)` borrows read-only without refreshing and raises on absence.
  End this borrow before mutation, movement or destruction.
* `keys()` copies the keys from least to most recent in O(n+1) time and
  output, including an empty List for an empty cache.

The B07 index pairs a linear-probing hash directory with a doubly
linked sequence (CLRS 4th ed., chapters 10–11). Every live slot occurs
once in each. A hit splices the same slot onto the tail. A new binding
appends before a possible head removal, so checked table growth fails
before any eviction. No other relative order changes. At most one
extra slot is needed, and only the evicted slot is recycled. Allocation
failure follows the Mojo collections. Owned arguments are consumed on
error.

With well-distributed hashing and constant element costs, lookup,
refresh and head eviction take expected O(1), and put takes expected
amortized O(1). For peak population P we retain O(P+1) space. A probe
may visit O(P+1) slots, array growth moves O(P+1) elements and hash
rebuilds cost expected O(P+1), worst O((P+1)²) under collisions.
Charge separately for hashing, comparisons, destruction, one directory
key copy per new binding and any returned copies. Destruction scans
O(P+1) storage. Scalar dependent probes and link changes run serially.

## Review and evidence

The [replay](horizon.md#d01) checks complete small and large traces
against the two Boost indexes. The default suite pairs pinned stdlib
`collections/dict.mojo` with a linear List model for each prefix of
31,104 five-operation words over three keys with capacities zero
through three. Separate checks force a single hash for 1,000 evictions,
exercise key aliases and confirm deep-copy isolation. Across 1,024
move-only payloads every destructor runs once. During 640 touches and
borrows the move counter stays fixed. At capacity 64 the indexed storage
stabilizes at 65 logical slots with one spare. Returning the incoming
value at zero capacity avoids both publication and ownership loss.
The end splice is skipped at the tail, including singleton hits.
