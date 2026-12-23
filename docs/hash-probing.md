# Optional SIMD probing for hash tables

[Map](../src/datastructures/hash_map.mojo) · [Set](../src/datastructures/hash_set.mojo) ·
[Example](../examples/hash_probing.mojo) · [Tests](../tests/test_hash_probing.mojo) ·
[Measurements](f-series/review-wave01.md)

Use `HashMap[K, V, probe_width=16]` or `HashSet[K, probe_width=16]` to
compare sixteen one-byte fingerprints at a time. The existing hash function
parameter still comes before the width. Width one keeps the
[scalar contract and proofs](scalar-hash-containers.md), including the
original representative of an equal key, independent snapshots and
tombstone reuse. The supported widths are 1, 8, 16, 32 and 64.
A non-little-endian target uses the scalar layout. During compile-time
interpretation the grouped layout supports scalar probing.

## Storage

Let C be the slot capacity and w the selected group width. Both layouts
store each live key and value in an owning optional. A scalar slot tracks
whether it has ever been used. A grouped slot omits that flag and a
separate control array encodes the following states.

| Control | Optional | Meaning |
|---|---|---|
| 0 | Empty | Never occupied. Stop the search here. |
| 1 | Empty | Deleted. Continue searching for later equal keys. |
| 128–255 | Present | Compare the key only if the fingerprint matches. |

The low bits of the original hash choose the home position. For a live
slot the fingerprint combines the high seven bits of the wrapping product
of the hash by `0x9E3779B97F4A7C15` with bit 7 set. This separates small
sequential hashes even when they have zero high bits. A match always
requires key equality. Equal keys must have equal, stable hashes.

When C is positive the control array has C+w−1 initialized bytes. At
most min(C,w−1) leading controls are duplicated at offset C. The same
write helper maintains both copies on insertion, removal and rehashing.
Clear zeros every control. The rest of the suffix in a very small table
stays zero. A load starting at any home slot touches at most byte C+w−2.
The table always has a never-used slot, so a probe must stop within the
first C positions. Padding after one traversal cannot create a hit or
change the insertion position. A zero-capacity table performs no load.

## Search and edits

A group begins at the exact next linear-probe position. Pack the empty
lanes into a mask e. Unsigned `(e & -e) - 1` selects lanes strictly before
the first empty lane and is all ones if e is zero. Intersect this prefix
with the tag matches. Repeatedly inspect the lowest set bit, then clear it.
This checks candidate keys in linear order. A hash collision cannot cause
a false positive, and an equal key cannot be skipped by its tag.

Insertion remembers the first eligible tombstone while continuing to
search for an existing key. It reuses that slot only after absence is
established. The count of occupied slots includes tombstones. A rehash
recomputes positions before using any remembered index. Retention rebuilds
metadata from the kept live entries. These are the open-addressing
invariants of CLRS, fourth edition, §11.4.

`HashMap.setdefault(key, default)` consumes both arguments. On a hit it
discards them and preserves both the original key and the value. On a miss
it inserts the pair. It returns a mutable borrow of the stored value in
either case. End the borrow before the next access to the map. This lets
[HashMultiMap](hash-multimap.md) append without copying a list or looking
up the key a second time. Capacity errors precede table mutation.

## Cost and scope

With n live keys and d deletions, a lookup inspects at most n+d+1 relevant
slots. For a probe chain of length p this takes ceil(p/w) control loads,
plus one equality check per matching tag before termination. The worst
case still visits every live key. Under well-distributed hashing the load
limits imply expected constant search and amortized expected constant
insertion. An individual rehash uses expected O(C+n) and worst O(C+n²)
work for comparable old and new capacities. Expanding by reserve includes
the new capacity. During rehash both slot allocations are live. Table
space is O(C+w) plus payload storage. Empty construction allocates nothing.

Mojo 1.3.0 Dict tracks insertion order. Kiln's snapshots have unspecified
order, and its probe sequence and cleanup thresholds differ. Boost.Unordered
uses its own group metadata and probe order. The
[matched panels](references.md#hash-and-bulk-data-panels) compare observable
behavior. Native tests additionally check every home offset at capacities
8 through 128, collisions, retained ownership, deletion, equal-key
replacement and a counter for avoided equality calls.
