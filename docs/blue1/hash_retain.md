# D12 · Retain and compact HashMap

[Example](../../examples/hash_retain.mojo) · [Native contracts](../../tests/test_hash_retain.mojo)

`map.retain(keep)` calls a nonraising predicate once on the borrowed
key and value of each live entry, in unspecified order. It destroys
rejected entries and returns the number removed. The predicate must not
access the map, retain borrows, alter hash or equality behavior or depend
on visit order. Existing [HashMap laws](../scalar-hash-containers.md)
still apply. End prior borrows before the call. Independent snapshots
stay valid. Surviving keys and payloads move with no copies. Do not rely
on addresses or slot order.

Compact even if every entry passes. An empty map, including a reserved
empty map, releases its slot buffer. Otherwise choose the smallest
power of two at least eight and at least twice the live count. Clear
all tombstones. This operation never needs a larger allocation than
the existing table. Allocation failure follows stdlib List.

## Invariant and bounds

Scan C old slots once. Before reading slot i, the first k slots contain
all survivors among the processed entries and the rest of the processed
prefix has empty optionals. On acceptance move to position k if needed.
On rejection clear the optional. Thus unvisited slots stay untouched
and every payload is owned exactly once. During the scan the old
probe chains and used flags may be stale. No lookup occurs. Feed only
the dense prefix into the existing scalar rebuild. Place each entry
in the first free slot on its probe sequence, with no tombstones.
See CLRS 4th ed., chapter 11.

If k remain, the new capacity is O(k+1). The old capacity already fits
k under the half-load invariant, so doubling up to this bound is safe.
Peak additional storage is one new slot array plus O(1) scratch.
Discarding the old array can visit all C empty optionals. Total time
is expected O(C+1) under well-distributed hashing, worst O(C+k²+1)
if all survivors collide. Add predicate, destruction, move and hash
costs. There is one hash per survivor, no probing during filtering,
and no element copy.

## Review and evidence

Replay 128 batches of 80 operations each under both default and
constant hashes (seed 1201). Compare all 201 possible keys with a
filtered Dict after each batch, count predicate calls, check every
used flag and preserved snapshots. A second sweep covers 0 to 129
survivors with tombstones and all-pass followed by all-reject.
Shared identity probes verify no copy and exactly one destruction
per payload under wrapped collision chains. The [external replay](horizon.md#d12)
compares contents on ordinary hashes.
