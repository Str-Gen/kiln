# D15 · In-place bit ranges

[Example](../../examples/bit_ranges.mojo) · [Native contracts](../../tests/test_bit_ranges.mojo)

On [DynamicBitSet](../dynamic-bitset.md), `set_range(lo, hi, value=True)`
assigns a half-open range, `reset_range(lo, hi)` clears it and
`flip_range(lo, hi)` toggles it. The names follow the existing
single-bit operations. Require 0 ≤ lo ≤ hi ≤ n. Raise on invalid
bounds before modifying the bitset. Empty ranges are valid even at n
and in an empty universe. Overlapping calls take effect sequentially.
The universe size and allocation stay fixed, and prior copies remain
independent. There are no public mutable word views to invalidate.

Each operation uses O(1) scratch with no allocation and O(1+t)
worst-case work for t touched words. Only the first and last words
can be partial. For a nonempty interval use bits at or above lo in
the first and at or below hi−1 in the last. Intersect these masks
if the interval fits one word. All shifts are by 0 to 63. Every
interior word lies fully in the interval. This partition proves
outside bits and high padding are preserved, with no trailing word
access for an aligned end. See CLRS 4th ed., §11.1 for the underlying
direct-address model.

## Width choice and safety

The optional compile-time width is in UInt64 lanes and must be a
positive power of two. Use `flags.flip_range[simd_width_of[DType.uint64]()](
lo, hi)` with `simd_width_of` from std.sys to request the target width.
The same parameter applies to set and reset. Width one, the default,
processes each interior word with the scalar edit. Wider specializations
run only on complete vectors, then finish the leftover words scalarly.
Storage stays fixed throughout. Interior word i is aligned to eight
bytes. For each vector, i through i+width−1 stay strictly between
the endpoint words. No vector-alignment assumption or overread is
needed. Reset and set store constants. Flip also reads the vector.

## Review and evidence

Enumerate 50,553 intervals over 11 lengths through 193, checking each
of set, clear and toggle against a fresh Bool List. Check every
intermediate bit and capacity through 1,024 overlapping updates on
4,099 bits (seed 1501), using stdlib BitSet as a second model.
Malformed endpoints, including signed extremes, preserve every word.
The alignment sweep compares all words for offsets 0 through 7,
lengths of 0 through 33 full words plus varying tails, four initial
bit offsets and four edit forms at widths 1, 2, 4, 8 and the target
width. It includes a separate empty-bitset check. The [width and
Boost measurements](horizon.md#d15) record tradeoffs by length.
