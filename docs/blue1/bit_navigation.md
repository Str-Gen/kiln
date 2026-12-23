# B01 · bit navigation

DynamicBitSet.find_first() returns the lowest set index. find_next(i)
searches strictly after i. Both return len(bits) on exhaustion, including
an empty set. Negative positions raise and positions at or past the end
stay exhausted. Search borrows without mutation and uses constant scratch
and O(1 + words scanned) time. set_bits() returns an independent increasing
List of indices in O(1 + words + hits) time and O(1 + hits) space.
Mutations cannot invalidate the snapshot.

The first word masks earlier bits. Subsequent zero words are skipped.
Counting trailing zeros (stdlib bit/bit.mojo) identifies the next index.
Subtracting one then intersecting clears exactly that bit, one step per
hit. The existing final-word mask survives resize and shifts. Following
find_next from find_first also reads at most one word per hit plus one
per crossed boundary. The Boolean List oracle checks every starting
position. Scalar extraction avoids vector compaction and divergent output
counts. Dense snapshots can require one Int per bit.

[Boost replay and timings](references.md#b01)
