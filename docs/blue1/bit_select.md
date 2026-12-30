# D14 · Select by bit value

[Example](../../examples/bit_select.mojo) · [Native contracts](../../tests/test_bit_select.mojo)

`index.select(k, value=True)` on [BitRank](bit_rank.md) gives the
position of the zero-based kth matching bit. Like DynamicBitSet
navigation, reject a negative argument and return `len(index)` if
there is no such bit, including empty input. Indexing, rank and
selection do not mutate the index or invalidate any snapshots.
The work is O(1) worst case with O(1) scratch and no heap allocation.

`BitRank[selectable=False]` omits the directories described below and
rejects `select` at compile time. The [wavelet matrix](wavelet_matrix.md)
and [merge-sort tree](merge_sort_tree.md) use it since they only rank.

## Directory

This is Clark's two-level scheme on top of the 512-bit rank blocks,
with one directory for each bit value. A group holds 4096 consecutive
matches and stores the block of its first match.

- A wide group spans at least 2^15 blocks. List all its positions.
- Any other group stores 16-bit block offsets to the starts of its
  256-match subgroups. A subgroup spanning at least 128 blocks also
  lists the 16-bit block offset of each match. A mask of these long
  subgroups gives the place of each list by a population count.

A query reads a listed position, reads a listed block, or searches the
at most 128 blocks of a short subgroup by their rank samples. That
takes at most seven halvings for every n. All cases but the first end
with the block scan below.

Building walks each group forward a fixed number of times. A list of
m matches costs O(m) block scans and is written only for a span of at
least 4m words, and groups do not overlap, so building stays
O(words). The matches of both values total n. Group and subgroup
records take at most 0.1n bits together, and for each value the lists
take at most 1/64 + 1/16 of n with rounding below 0.001n. The sum is
below 0.26n + O(1) bits next to n bits of data and n/8 bits of rank
samples. Fair random bits need no lists.

These constants are chosen for 64-bit words. The scheme takes o(n) bits
for a general word size w >= lg n. Use groups of w^2 matches, wide from w^3 lg w
bits, and subgroups of w/lg^2 w matches, long from w bits, with a list
pointer of O(lg w) bits in place of the mask. Group records then take
O(n/w) bits, wide lists O(n/lg w), subgroup records O(n lg^3 w / w)
and long lists O(n/lg w). A short subgroup touches two words.

## Proof and review

After the ordinal bounds check, the group and subgroup are quotients
of k. The next subgroup start, or the last match of the group, bounds
the candidate blocks. Binary search (CLRS 4th ed., chapter 2) finds
the last block with at most k earlier matches, skipping blocks without
matches. Only starts of existing blocks are multiplied by 512, so even
Int.max bits cannot overflow. For clear bits subtract ones from each
exact boundary position. The final count uses n directly.

Inspect at most eight words in the selected block. Complement and
mask high padding for clear-bit search. Subtract word counts until
the remaining ordinal lies inside one word. Clearing the lowest
match repeatedly takes at most 63 steps. The remaining word is
nonzero, and its trailing zero count gives the selected bit.

Test all 4,095 masks of lengths 0 to 11 plus 96 larger combinations
through 8,201 bits, including one isolated tail hit, long plateaus
and deterministic bits (seed 1401+n). Check explicit position Lists,
the dynamic set and its complement, stdlib BitSet membership,
both rank identities and the missing sentinel. Larger inputs put
subgroups at 126 to 400 blocks apart, strides from 1 to 4095 bits around the group
size, and groups one block to each side of 2^15. Negative ordinals
raise without mutation. See the [enumeration replay](horizon.md#d14).
