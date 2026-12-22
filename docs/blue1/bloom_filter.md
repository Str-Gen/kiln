# B12 · bloom filter

BloomFilter(bits, probes, seed) takes positive Int sizes and a UInt64
seed. It stores approximate UInt64 membership with no deletion.
insert sets probe bits and may_contain checks them. False means absent,
true may be a false positive. occupied counts distinct set bits, never
insertions. clear resets all bits and occupancy. Empty filters always
reject. No borrows escape.

Mix (key XOR seed) plus one-based probe number times
0x9E3779B97F4A7C15 using a SplitMix64 finalizer with wrapping
UInt64 arithmetic, then reduce modulo the bit budget. Repeated probes
are legal. Since no bit clears between inserts and clear, previously
inserted keys always pass. Count only zero-to-one transitions.
For m bits and k probes, insertion and query cost O(k) worst case
and O(1) scratch with no allocation. Checked bit access is in bounds
by construction. Occupancy and move are O(1). Construction, copy,
clear and storage are O(ceil(m/64)). Probes stay scalar for random
access and early rejection. Tests compare collections/set.mojo
and verify occupancy against population counts. No distribution-free
false-positive bound below one is promised.

[Boost replay and timings](references.md#b12)
