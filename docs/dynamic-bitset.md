# Dynamic bitset

`DynamicBitSet` owns a runtime-sized dense universe `[0, n)` in a
`List[UInt64]`. Bit `i` is the low-to-high bit `i % 64` of word `i // 64`.
Bulk operations have scalar and SIMD paths with compile-time width selection.

CLRS, *Introduction to Algorithms*, fourth edition, section 11.1
(direct-address tables), motivates membership by universe index. Packing Boolean
membership into words gives the representation below; the bulk algorithms and
bounds follow from its invariants, rather than a claim that CLRS specifies this
API. Boost.DynamicBitset is the external implementation reference.

[BitRank](blue1/bit_rank.md) consumes a snapshot to support constant-time
prefix counts for set and clear bits.

## Contract and costs

Let `w = 64`, `k = ceil(n/w)`. The following are worst-case bounds under
constant-time machine-word arithmetic and ordinary linear allocation/copy
costs. Empty operations take constant time: formally use `O(1+k)` when `k=0`.

| Public operation | Time | Behavior |
|---|---|---|
| `DynamicBitSet(n=0, value=False)` | O(k) | Initialize every bit to value; negative n raises |
| [`from_blocks`, `assign_blocks`, `to_blocks`](blue1/bit_blocks.md) | O(k) | Independent numeric UInt64 words with explicit bit order and zero padding |
| `.copy()` | O(k) | Independent owning copy |
| `len(bits)` | O(1) | Universe size, not cardinality |
| `test(i)` | O(1) | Read membership |
| `set(i, value=True)`, `reset(i)`, `flip(i)` | O(1) | Assign, clear, toggle one bit |
| `a & b`, `a \| b`, `a ^ b` | O(k) | Independent result; equal sizes required; inputs may alias |
| `bit_and[width](b)`, `bit_or[width](b)`, `bit_xor[width](b)` | O(k) | Same owning semantics as the corresponding operators; explicit width selection |
| `intersection_count[width](b)` | O(k) | Count common bits without allocating a result; equal sizes required, inputs may alias |
| `~bits` | O(k) | Independent complement over `[0,n)` |
| `count[width]()`, `any()`, `all()` | O(k) | Cardinality, existence, universal membership |
| [`set_range(lo,hi,value=True)`, `reset_range(lo,hi)`, `flip_range(lo,hi)`](blue1/bit_ranges.md) | O(1+touched words) | In-place half-open edits, optional SIMD width |
| `set_all()`, `reset_all()`, `flip_all()` | O(k) | Mutate all logical bits, preserving n |
| `shift_left(s)`, `shift_right(s)` | O(k) | Mutate, preserving n; vacated bits are zero |
| `bits << s`, `bits >> s` | O(k) | Independent shifted copy |
| `resize(m, value=False)` | O(1 + words added or removed) amortized, O(ceil(max(n,m)/w)) worst | Preserve common prefix, fill new bits, discard removed bits |

All single-bit operations require `0 <= i < n`. Invalid indices, negative
sizes/shifts, and mismatched binary sizes raise `Error`; existing operands are
unchanged. On empty bitsets `count=0`, `any=False`, `all=True`; single-bit access
raises. Empty bulk operations are valid. `s >= n` clears all logical bits;
left shifts move membership toward higher indices, right shifts toward lower.
Negative shift counts are rejected even on empty inputs.

The bitset owns O(k) backing words plus O(1) metadata. Returning operators
allocate O(k) result words; single-bit operations, reductions and in-place bulk
operations use O(1) extra space. Resize edits the buffer in place. Growth at
least doubles a full buffer. Shrinking to a quarter of the capacity or less
reallocates to the exact size, so a tiny bitset does not retain an arbitrarily
large old allocation; above a quarter the capacity is kept. Peak resize storage
is O(ceil(max(n,m)/w)). New bits
never resurrect discarded values. There are no exported references, proxies,
iterators or mutable storage views to invalidate. Underscore fields are private
implementation details by convention. Allocation exhaustion follows stdlib
allocation behavior; it is not promised to be a recoverable `Error`.

The word type remains UInt64. The optional compile-time `width` is a positive
power of two in **words**, defaulting to 1 (the scalar algorithm). `&`, `|`, and
`^` retain scalar execution. To select a compile-target SIMD width, use e.g.
`bits.count[simd_width_of[UInt64]()]()` with `simd_width_of` from `std.sys`.
SIMD remains explicit pending controlled performance measurements. Below two
vectors the kernels use the scalar path; full vectors use 8-byte-aligned accesses, followed by a scalar word tail.
This is size-based selection, with no runtime ISA dispatch. Scratch uses
O(width) words, hence O(1) at fixed width. Inputs remain unchanged and no handles
are invalidated. Empty intersection count is zero; size mismatch raises before
reading words or allocating. See [SIMD methodology and measurements](dynamic-bitset-simd.md).

## Invariants and correctness

There are exactly `ceil(n/64)` live words, and every padding bit at index >= n
is zero. Construction and set-all/complement mask the partial last word;
single-bit mutation only touches a checked index. Boolean operations on equal
sizes preserve zero padding. Population count over all words therefore counts
exactly the logical universe; `count()==n` proves `all()`.

Shifts split the distance into whole words and a remainder. Each output word
combines at most two source words. Left shifts traverse high to low, right
shifts low to high, preventing overwriting a source before its final use.
Carry shifts occur only for a nonzero remainder, so no word is shifted by 64.
Left shift masks the final word; right shift cannot introduce nonzero padding.

Resize sets the old partial word's newly exposed suffix when growing with True,
appends filled words or drops trailing ones, then masks the new tail. A buffer
reallocated at k words changes again only after Ω(k) further words are added or
removed, which pays for the copy. This preserves the common logical prefix even when either
size lies inside a word. Each bulk algorithm makes a constant number of passes
over words; no bulk operation loops over individual bits. Counting uses stdlib
`pop_count` on scalar words or SIMD lanes. The vector prefix and scalar suffix partition the live words, with no access beyond the
live span. Lane totals cannot exceed the bitset cardinality, which is bounded
by its nonnegative Int size. Boolean kernels preserve zero padding, and fused
intersection count applies AND before population count without materializing a
bitset. These facts establish the bounds above; vectorization changes constant
factors, not the asymptotic bound.

## Standard-library overlap

Inspected the Mojo 1.1.0 source at Modular revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`,
[`Mojo/stdlib/std/collections/bitset.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/bitset.mojo).
`BitSet[size]` stores `Array[Int64, ...]` inline with compile-time capacity;
its `len()` counts set bits. Here size is a runtime value, `len()` reports the
universe size, and resize changes it on the same object. Both offer dense
membership and bulk Boolean operations. This is a semantic/storage distinction,
not evidence of a speed advantage. Safe owning `List`, borrowed `Span`, SIMD
loads/stores, and `pop_count` are the stdlib building blocks, compiled with
installed Mojo 1.1.0 (`8189361e`).

## Validation

```sh
pixi run fmt
pixi run test
pixi run build
pixi run example-dynamic-bitset
```

The seven durable tests exercise boundary sizes 0/1/63/64/65/127/128/129 and
larger partial words, large and word-aligned shifts, a resize/fill matrix,
shrink/regrow, independent copies, self-aliasing Boolean inputs, all Boolean
pairs for sizes 0 through 5, invalid inputs, and 6,000 deterministic updates
against an independent unpacked `List[Bool]`. Additional scalar/SIMD tests
instantiate widths 1/2/4/8, exercise every word-tail residue, partial logical
words, zero/full/alternating/sparse/seeded data, empty
inputs, aliasing and mismatch errors. Internal span tests cover eight word
offsets with guard words around destinations. Representation checks verify
zero padding as well as public results. All pass, as do the existing library
tests and package build. Tests require no ignored files or foreign runtime.

A separate 6,000-operation trace matches Boost 1.85.0 exactly, including every
logical bit, size, count, any and all after each operation. The pinned source,
matching semantics and reconstruction protocol are in
[references](references.md#boostdynamicbitset-runtime-sized-dense-membership).
External trace runners stay under `experiments/` and `sources/`; output stays
under `profiling/`. This is correctness validation, not a benchmark.

## F365 · Grow by one bit

`bits.push_back(value)` appends one Boolean at the old length.
It works on empty bitsets. Reject an unrepresentable new length
before changing storage. All existing bit indices and values stay
unchanged. No external storage is borrowed.

At a word boundary append the word zero or one. Otherwise the
first unused bit is already zero, so setting that single position
when requested preserves zero padding. Use O(1) time without
reallocation. The pinned List doubles capacity on a full append.
From empty, repeated pushes therefore take amortized O(1) time.
An individual reallocation can require O(1+k) time and temporary
words for k current words. Storage capacity can reflect a previous
larger size after popping.

## F366 · Remove the final bit

`bits.pop_back()` removes and returns the Boolean at the former
last position. Empty input raises Error without mutation. All
earlier values and positions remain unchanged. No references
escape. If the removed bit was the only one in its word, discard
that word. Otherwise clear the bit so padding remains zero and a
later push of false cannot expose stale data. Removal takes O(1)
time and scratch. The backing list retains capacity for later
growth. Use `resize(0)` to release it.

## F367 · Append packed blocks

`bits.append_blocks[width](blocks, order=BitOrder.lsb_first)`
borrows m numeric UInt64 words in order. Append all 64 bits per
word, from bit 0 to bit 63 for lsb_first or the reverse for
msb_first. The starting bit position may be arbitrary. Empty
input makes no change. Reject a new length beyond Int.max before
mutation. No borrow escapes. Earlier positions stay unchanged.

Use a scalar width of one by default. Widths 2, 4, 8, 16, 32
and 64 use complete groups with scalar tails. Require only natural
word alignment. For a starting offset r in 1 through 63, OR the
low 64−r bits into the existing zero padding. Each following
word takes r high bits from its predecessor and 64−r low bits
from its own input. Shift the final r bits down into a zero-padded
word. The aligned path writes independent whole words directly.
All reads, including shifted groups, stay within the source.

Use O(width) scratch and add m words. Geometric List growth gives
O(1+m) amortized work in an append sequence starting from empty.
A reallocation with k existing words can take O(1+k+m) time and
peak space. The input need only live through this call.

## F368 · Detect a shared bit

`a.intersects[width](b)` returns true exactly when both bitsets
have a one at the same logical index. Different lengths are valid.
An empty operand gives false. The bitsets may alias and remain
unchanged. No borrow escapes. As for append, supported widths
are powers of two from 1 through 64, with a scalar default.

Check pairs of words through the shorter storage. Zero padding in
the shorter operand excludes any bits beyond the common prefix.
Reduce each full group of pairwise ANDs by OR, returning early on
a nonzero result. Finish the remaining words individually. Use
O(width) scratch and no allocation. For a fixed width, take O(1)
time for an immediate match, O(1+min(k₁,k₂)) in the worst case
for word counts k₁ and k₂.
