# HashMultiMap

[Source](../src/datastructures/hash_multimap.mojo) · [Example](../examples/hash_multimap.mojo) ·
[Tests](../tests/test_hash_multimap.mojo) · [Benchmark](../benchmarks/hash_multimap.mojo)

`HashMultiMap[K, V, hash_key, probe_width]` associates each key with an
insertion-ordered list of values. Every insert adds a pair. This includes
identical values. Use [HashMultiSet](blue1/hash_multiset.md) when only the
multiplicity matters. Both the hash function and the optional
[SIMD width](hash-probing.md) have the same defaults and requirements
as HashMap. Values need only support copying and destruction.

## Contract

The table holds exactly one representative per key equality class, with a
nonempty list. Its total pair count is the sum of those lengths. Insert
creates a list only for a new class and always appends at the end. Removing
the last value removes the entire entry. These steps preserve both invariants
by induction from the empty table. No operation changes the order of the
other values. Group order across different keys is unspecified.

Let C be slot capacity, k the number of keys, n the number of pairs and
d the number of tombstones. One lookup has expected O(1) cost under
well-distributed hashing and worst O(k+d+1) cost. Add the costs of hashing,
equality, ownership transfers and destruction to the bounds below.

| Operation | Ownership and empty cases | Work |
|---|---|---|
| Construct, len, distinct | Empty starts with zero pairs and zero groups. Both queries borrow. | O(1) |
| Membership, count | Borrow the key. An absent key has count zero. | One lookup |
| values | Immutable borrowed span, oldest first. Empty on a miss. The lookup key can be temporary. | One lookup, O(1) scratch |
| insert | Consume the pair and retain the first equal key. Reject total or table overflow before changing the map. | Expected amortized O(1). Growing a list can move its m values. A table rebuild can take O(C+k²+1) worst case. |
| pop | Borrow the key. Move out the newest value or return None on a miss. | One lookup plus O(1) |
| pop_all | Borrow the key. Move out the list in order or return a new empty list. | One lookup plus O(1) |
| erase_all | Return the number of pairs destroyed, zero on a miss. | One lookup plus list destruction |
| keys | Own a snapshot of the k representatives. Empty if there are no keys. | O(C+k+1) plus copying, O(k) output |
| clear | Destroy all groups and retain table capacity. Allowed on empty. | O(C+n+1) |

End a values view before mutating, moving or destroying its owner. The
compiler tracks this through the originating list. A detached list from
pop_all survives later changes to the map. Copying a multimap creates its
own table and lists in O(C+n+1) plus element copy costs. Copies follow
the key and payload types' own copy semantics.

Storage is O(C + sum of group capacities). Removing individual pairs
can leave spare list capacity. An entire group removal releases the
group's storage or transfers it to the caller. During a table rehash the
list handles move with the entries. Appends use geometric List growth.
The standard doubling argument applied independently to each group
bounds all list moves by O(total insertions) over an initially empty
history. See CLRS, fourth edition, chapters 11 and 16.

## Validation

The default suite checks a Mojo Dict of Lists with the same duplicates,
count and LIFO semantics, including constant-hash chains and mixed growth,
copies, clear and erasure. It also checks HashMap.setdefault directly
against Dict.setdefault. A separate rejected program keeps a span live
across insert and then reads it. Boost unordered_multimap checks membership
and multiplicities over equal_range. Group order and the latest-value pop
are specific to Kiln. See [protocol](references.md#hash-and-bulk-data-panels)
and [measurements](f-series/review-wave01.md).
