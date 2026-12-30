# D13 · An immutable rank directory

[Example](../../examples/bit_rank.mojo) · [Native contracts](../../tests/test_bit_rank.mojo)

`BitRank(flags^)` takes ownership of a [DynamicBitSet](../dynamic-bitset.md).
Pass `flags.copy()` to retain independent mutable input. No mutating
method or borrowed storage escapes. A directory copy owns both buffers
independently. `len(index)` gives the universe size n. `test(i)` reads
a bit and raises outside [0,n). `count(value=True)` counts the chosen
bit across the universe. `rank(end, value=True)` counts it in [0,end),
raising if end lies outside [0,n]. Empty prefixes and the entire empty
universe have count zero for either bit.

For w = ceil(n/64), build in O(w+1) time with w owned UInt64 words
plus ceil(w/8)+1 Int samples. The [select directories](bit_select.md)
add under 0.26n + O(1) bits. `BitRank[selectable=False]` leaves them out. No input word copy is required when
transferring ownership. Copying costs O(w+1) time and space. All
queries have O(1) worst-case time and scratch, and allocate nothing.

## Proof and review

Use direct addressing as in CLRS 4th ed., §11.1. Before each block
append the number of set bits already seen. The final count serves
as the sentinel even with no blocks. DynamicBitSet clears padding,
so no sample exceeds n. Even at Int.max bits the word count plus
seven fits. Each query starts at a sampled boundary and adds at
most seven complete word populations plus one low-bit mask. An end
exactly on a boundary requires no extra load. Subtract the set count
from the prefix length for clear bits.

Test 1,085 bitsets using all sizes through 137, ±9 around four
directory boundaries and 4095–4097. For each size use zeros, ones,
high word bits, first bits of blocks and pseudorandom bits (seed
1301+n). Check every prefix, sample, and membership against a Bool
List and stdlib BitSet. A separate copy test mutates, resizes and
replaces the input and the original directory. Negative and overlong
endpoints raise. See the [enumeration replay](horizon.md#d13).

Use [select](bit_select.md) to invert the counts for either bit value.
