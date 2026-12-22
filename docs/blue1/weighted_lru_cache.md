# D02 · Weighted least recently used cache

[Example](../../examples/weighted_lru_cache.mojo) · [Native contracts](../../tests/test_weighted_lru_cache.mojo)

`WeightedLRUCache[K,V](budget)` charges caller-supplied UInt64 weights.
Construction, `budget()`, `weight()` (total charge) and `len(cache)`
take O(1). Initially there are no entries and the charge is zero.
A zero-weight entry is legal even with budget zero. A budget limits
the total charge, so applications needing a bound on record count
must assign a positive minimum weight.

`put(key, value, weight)` consumes the key and value including on error.
It raises unchanged for a weight above budget, even for an existing key.
Otherwise it retains the original equal key, replaces any old value and
charge, promotes the binding, and returns a List of owned `WeightedEntry`
records with key, value and weight. They are the shortest prefix of
older entries whose removal restores the budget, in eviction order.
The prefix may include zero-weight entries. Replacement itself destroys
the previous value and does not appear in the result. No victims gives [].

As in [D01](lru_cache.md), `get` promotes and copies a hit for copyable
values, `touch` promotes and reports a hit without copying, and misses
return None or false unchanged. `peek` returns a read-only borrow without
refreshing, ending before mutation, movement or destruction. `weight_of`
returns a charge without promoting. Both raise on absence. These calls
take expected O(1) plus key and copy costs. `keys()` copies the least
to most recent keys in O(n+1) time and space. Keys must have stable
hash and equality across copies.

The scalar [B07](ordered_index.md) links and D01 promotion rule preserve
the relative order of all other entries. Start with the total less any
old charge. Publish the binding at the tail after checking capacity
growth. While the remaining charge exceeds budget minus the new weight,
remove the head and subtract its exact charge. Each removed weight is
at most the remaining total. The loop ends no later than exhausting the
old entries since zero fits. Only now add the new weight, which proves
representability even at UInt64.max. Checked errors precede mutation.
Allocation follows the stdlib.

For e victims and peak population P, put costs expected amortized
O(e+1), with O(e+1) output. Retained space and destruction cost O(P+1).
Probing may take O(P+1) per key under collisions. A hash rebuild can
cost O((P+1)²), a List growth O(P+1). Include separate hashing, equality,
destruction, key-copy and payload move costs. This extends the CLRS
4th ed., chapters 10–11 argument in D01. Dependent probes and prefix
removal run on the calling thread.

## Review and evidence

[Boost replay](horizon.md#d02) covers index operations on small weights.
The pinned stdlib Dict and a recomputed sum on a linear List independently
check every prefix of 4,000 steps at each of five budgets, seed 201.
The native model checks every victim and every surviving charge, including
unchanged order after rejection. A replacement at UInt64.max would wrap
if the code added before subtracting. A separate move-only case verifies
eight destructions, a rejected replacement and a five-record eviction
beginning with a zero charge. For move-only elements use indexed borrows
on the returned List. Its for-loop iterator in Mojo 1.3 requires copyable
entries, so WeightedEntry derives Copyable when both fields can be copied.
