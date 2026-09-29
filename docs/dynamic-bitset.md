# Dynamic bitset

`DynamicBitSet` owns a runtime-sized dense universe `[0, n)` in a
`List[UInt64]`. Bit `i` is the low-to-high bit `i % 64` of word `i // 64`.
This is the scalar baseline on branch `experiment/dynamic-bitset`.

CLRS, *Introduction to Algorithms*, fourth edition, section 11.1
(direct-address tables), motivates membership by universe index. Packing Boolean
membership into words gives the representation below; the bulk algorithms and
bounds follow from its invariants, rather than a claim that CLRS specifies this
API. Boost.DynamicBitset is the external implementation reference.

## Contract and costs

Let `w = 64`, `k = ceil(n/w)`. The following are worst-case bounds under
constant-time machine-word arithmetic and ordinary linear allocation/copy
costs. Empty operations take constant time: formally use `O(1+k)` when `k=0`.

| Public operation | Time | Behavior |
|---|---|---|
| `DynamicBitSet(n=0, value=False)` | O(k) | Initialize every bit to value; negative n raises |
| `.copy()` | O(k) | Independent owning copy |
| `len(bits)` | O(1) | Universe size, not cardinality |
| `test(i)` | O(1) | Read membership |
| `set(i, value=True)`, `reset(i)`, `flip(i)` | O(1) | Assign, clear, toggle one bit |
| `a & b`, `a \| b`, `a ^ b` | O(k) | Independent result; equal sizes required; inputs may alias |
| `~bits` | O(k) | Independent complement over `[0,n)` |
| `count()`, `any()`, `all()` | O(k) | Cardinality, existence, universal membership |
| `set_all()`, `reset_all()`, `flip_all()` | O(k) | Mutate all logical bits, preserving n |
| `shift_left(s)`, `shift_right(s)` | O(k) | Mutate, preserving n; vacated bits are zero |
| `bits << s`, `bits >> s` | O(k) | Independent shifted copy |
| `resize(m, value=False)` | O(ceil(max(n,m)/w)) | Preserve common prefix, fill new bits, discard removed bits |

All single-bit operations require `0 <= i < n`. Invalid indices, negative
sizes/shifts, and mismatched binary sizes raise `Error`; existing operands are
unchanged. On empty bitsets `count=0`, `any=False`, `all=True`; single-bit access
raises. Empty bulk operations are valid. `s >= n` clears all logical bits;
left shifts move membership toward higher indices, right shifts toward lower.
Negative shift counts are rejected even on empty inputs.

The bitset owns O(k) backing words plus O(1) metadata. Returning operators
allocate O(k) result words; single-bit operations, reductions and in-place bulk
operations use O(1) extra space. Resize rebuilds the buffer, including on shrink,
so a tiny bitset does not retain an arbitrarily large old allocation. Peak
resize storage is O(ceil(max(n,m)/w)). Same-size resize also rebuilds. New bits
never resurrect discarded values. There are no exported references, proxies,
iterators or mutable storage views to invalidate. Underscore fields are private
implementation details by convention. Allocation exhaustion follows stdlib
allocation behavior; it is not promised to be a recoverable `Error`.

The first version deliberately fixes the word type to UInt64: there is no
arbitrary element type, SIMD width, or generic specialization to validate.
There is no explicit SIMD kernel or comparative speed claim.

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

Resize initializes the replacement to the fill value, copies common words,
sets the old partial word's newly exposed suffix when growing with True, then
masks the new tail. This preserves the common logical prefix even when either
size lies inside a word. Each bulk algorithm makes a constant number of passes
over words; no bulk operation loops over individual bits. Counting uses the
stdlib scalar `pop_count`. These facts establish the bounds above.

## Standard-library overlap

Inspected the Mojo 1.1.0 source at Modular revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`,
[`Mojo/stdlib/std/collections/bitset.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/bitset.mojo).
`BitSet[size]` stores `Array[Int64, ...]` inline with compile-time capacity;
its `len()` counts set bits. Here size is a runtime value, `len()` reports the
universe size, and resize changes it on the same object. Both offer dense
membership and bulk Boolean operations. This is a semantic/storage distinction,
not evidence of a speed advantage. Safe owning `List` and scalar `pop_count`
are the stdlib building blocks, compiled with installed Mojo 1.1.0 (`8189361e`).

## Validation

```sh
pixi run fmt
pixi run test
pixi run build
pixi run example-dynamic-bitset
```

The five durable tests exercise boundary sizes 0/1/63/64/65/127/128/129 and
larger partial words, large and word-aligned shifts, a resize/fill matrix,
shrink/regrow, independent copies, self-aliasing Boolean inputs, all Boolean
pairs for sizes 0 through 5, invalid inputs, and 6,000 deterministic updates
against an independent unpacked `List[Bool]`. Representation checks verify
zero padding as well as public results. All pass, as do the existing library
tests and package build. Tests require no ignored files or foreign runtime.

A separate 6,000-operation trace matches Boost 1.85.0 exactly, including every
logical bit, size, count, any and all after each operation. The pinned source,
matching semantics and reconstruction protocol are in
[references](references.md#boostdynamicbitset-runtime-sized-dense-membership).
External trace runners stay under `experiments/` and `sources/`; output stays
under `profiling/`. This is correctness validation, not a benchmark.
