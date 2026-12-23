# D03 · Expiry index with a caller clock

[Example](../../examples/expiry_index.mojo) · [Native contracts](../../tests/test_expiry_index.mojo)

`ExpiryIndex[K]()` starts empty at UInt64 time zero. Only
`expire(now)` advances the clock. Equal times are valid. A backward
step raises before any change, including on an empty index. Keys
are copyable and their stable strict weak order defines identity.
The caller owns all returned values. No borrow or handle escapes.

* `schedule(key, deadline)` consumes the key, reporting true for a new
  binding and false for rescheduling. A new scheduling ticket puts
  even an unchanged deadline behind earlier ties. Expiration returns
  the latest key representative. Already-due work is allowed and waits
  for the next explicit sweep. Exhausting the UInt64 ticket space
  raises unchanged, consuming the argument. An empty index can start a
  new ticket sequence.
* `deadline(key)` returns the optional absolute deadline. `cancel(key)`
  removes a schedule and returns false unchanged on a miss.
* `expire(now)` returns all keys due through now in deadline order,
  breaking ties by schedule order. No due work gives an empty List.
  `next_deadline()` returns None on empty. Construction, `now()`,
  `len(index)` and the minimum deadline take O(1).

## Bounds and invariant

One red-black map node per key points to one [B10 heap](handle_heap.md)
entry. The entry orders by deadline and unique ticket. Every heap swap
repairs the handles and the directory stores the same deadline. A
refresh replaces exactly one entry and repairs one path. No obsolete
entries accumulate. By heap order, removing minima until the root is
later than now finds exactly the due set, including all ties. Each
removal retires its directory binding. See CLRS 4th ed., chapters 6
and 13.

At n live keys the lookup, cancellation and **existing-key reschedule**
bounds are worst-case O(log(n+2)), assuming constant element and node
allocation costs. New insertion is amortized O(log(n+2)) with an O(n)
List growth spike. A sweep returning e keys takes O(1+e log(n+2))
time, O(e+1) output and constant auxiliary space outside the containers.
Peak P bounds retained storage by O(P+1). Include separate element
comparison, move, destruction and key-copy costs. All schedules copy
the key for the heap. Reschedules replace both the deadline and
the latest representative. Allocation follows Mojo collections.
Ordered probes and dependent heap paths are scalar.

## Review and evidence

A pinned `collections/dict.mojo` scan checks all 6,000 steps (seed 301),
including cancel and refresh. A separate `collections/binary_heap.mojo`
drain reverses a packed deadline and tie rank for 2,048 unique keys
after 24,576 refreshes. The live heap stays at 2,048. A comparator that
ignores a tag checks the newest representative after 241 reschedules
within 4,096 sorted insertions. Each uses at most 56 key comparisons,
allowing two map descents at the red-black height bound plus equivalence
checks. A forced ticket limit rejects new and existing keys, preserving
the order of ties. Backward sweeps check time and population before
retry. The [external replay](horizon.md#d03) compares complete batch
order while the native tests cover full-width time and ticket exhaustion.
