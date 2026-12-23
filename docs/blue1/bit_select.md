# D14 · Select by bit value

[Example](../../examples/bit_select.mojo) · [Native contracts](../../tests/test_bit_select.mojo)

`index.select(k, value=True)` on [BitRank](bit_rank.md) gives the
position of the zero-based kth matching bit. Like DynamicBitSet
navigation, reject a negative argument and return `len(index)` if
there is no such bit, including empty input. Indexing, rank and
selection do not mutate the index or invalidate any snapshots.
The work is O(log(b+2)) worst case for b blocks of 512 bits with
O(1) scratch and no extra samples or heap allocation.

## Proof and review

After the ordinal bounds check, the first and sentinel sample counts
bracket k. Binary search (CLRS 4th ed., chapter 2) keeps the left
count ≤ k and the right count > k. Ties advance left, skipping blocks
without matches. Only internal sample indices are multiplied by 512,
so even Int.max bits cannot overflow the endpoint calculation.
For clear bits subtract ones from each exact boundary position.
The final count uses n directly.

Inspect at most eight words in the selected block. Complement and
mask high padding for clear-bit search. Subtract word counts until
the remaining ordinal lies inside one word. Clearing the lowest
match repeatedly takes at most 63 steps. The remaining word is
nonzero, and its trailing zero count gives the selected bit.

Test all 4,095 masks of lengths 0 to 11 plus 96 larger combinations
through 8,201 bits, including one isolated tail hit, long plateaus
and deterministic bits (seed 1401+n). Check explicit position Lists,
the dynamic set and its complement, stdlib BitSet membership,
both rank identities and the missing sentinel. Negative ordinals
raise without mutation. See the [enumeration replay](horizon.md#d14).
