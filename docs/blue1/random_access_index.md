# D07 · Random access over uniquely keyed rows

[Example](../../examples/random_access_index.mojo) · [Native contracts](../../tests/test_random_access_index.mojo)

`RandomAccessIndex[K,V]()` starts empty. It combines the keyed
sequence and stable tokens of [B07](ordered_index.md) with the
[stable vector](stable_vector.md) representation to support O(1)
positional reads. Copyable keys require stable equality and matching
hashes. Values may be move-only.

* `append(key, value)` consumes both inputs and returns false unchanged
  on a duplicate. Checked hash capacity errors raise before adding
  the row. `remove(key)` returns false on absence. Success destroys
  that row and invalidates just its handle.
* `handle(key)` returns a StableHandle. `index(handle)` returns its
  current zero-based position. Handles survive relocation, permutations
  and owner moves. Stale and foreign tokens raise, even after key reuse.
  A token alone retains no payload.
* `lookup(key)`, `index[i]` and `key_at(i)` borrow the value by key,
  value by rank and key by rank respectively. Missing keys or positions
  raise. End borrows before mutation, movement or destruction.
* `relocate(handle, target)` assigns that **final** position to an
  existing record. Other rows keep relative order. Both positions
  must be live. `reorder(order)` requires a permutation of [0,n).
  Output position j receives the old record at order[j]. An empty
  permutation works on an empty index. Both operations validate before
  any mutation and raise on invalid input.

## Invariant and cost

The directory maps each key to its distinct cell's token, and each
token identifies the unique position holding the cell. Adjacent owner
swaps repair both positions. Moving a row distance d shifts exactly d
neighbors, taking O(d+1) time and constant scratch. For a permutation
first build the inverse mapping from old positions to destinations.
Keep that destination beside each cell while swapping it to its target.
Each swap fixes at least one misplaced row. Fewer than n swaps and two
linear passes take O(n+1) time and scratch. Neither operation moves or
copies a payload.

Construction, move, length, positional reads and token resolution take
O(1). Under well-distributed hashing, key reads take expected O(1),
append expected amortized O(1) and erasure at i expected O(n−i)
including the suffix shift. For peak population P, probes can visit
O(P+1) slots. Array growth is linear and a collision-heavy hash rebuild
can take O((P+1)²). Storage and destruction are O(P+1) plus externally
held tokens. Add key hashing, comparisons, a key copy per new row and
element move and destruction costs. Allocation follows Mojo containers.
See CLRS 4th ed., chapters 10–11. The scalar permutations repair
dependent locations and preserve unique ownership.

## Review and evidence

All 720 permutations of six positions are applied to a changing order.
Each step verifies the forward and inverse positions, key lookup and
complete payloads. Pinned `collections/list.mojo` and
`collections/dict.mojo` also model 2,500 edits, seed 701. Missing,
negative, repeated and out-of-range positions fail before any swaps.
A move-only probe checks all 129 destructions. One full permutation
and 128 relocations do not move any payload. A removed row's token
stays invalid after same-key reuse. The [external replay](horizon.md#d07)
covers valid positions, translations of final indices to insertion
points and complete reordered rows.
