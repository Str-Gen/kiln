# E273–E276 · Signed array views

[API and bounds](../indexed-tensor.md) · [Reference procedure](../references.md#boostmultiarray-signed-views) · [Driver](../../benchmarks/indexed_tensor.mojo)

IndexedTensorView keeps the physical starting index separate from
the labels. This permits Int.min or Int.max as valid coordinates
without ever shifting a pointer outside the backing span. Ordinary
TensorView retains its original positive-step slicing convention.
The two views share checked layout arithmetic and packing code.

## Evidence

All 20 cases and four examples passed on Intel and AMD, including
package consumers. Generic x86-64 and AddressSanitizer runs passed
on AMD. All eight AArch64 Linux objects compiled. Arm execution
remains unverified. Four compile probes rejected a write through
an immutable projection, an access after moving its owner, fixing
the last axis and an invalid width. The original AMD wave at
`4882685` passed 3,270 tests, three standalone checks, 742 examples
and eight package consumers.
The optimized packing revision at `74932d8` passed the same
checks with 3,271 tests including mixed directions, singletons
and padding at all five widths.

The [Boost.MultiArray panels](../references.md#boostmultiarray-signed-views)
verified nonzero labels, all axis orders and directions in three
dimensions, signed slicing and rank reduction. Native tests also
enumerate invalid intervals, check guard cells, exercise move-only
elements and include extrema which cannot safely be used for a
Boost origin pointer. The cumulative check at `74932d8` exercised
all 88 new package clients through E276 on both hosts, including
245 tests. The two compiled packages had equal SHA-256 digests.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/indexed_tensor.mojo` at `74932d8`. Allocate a
row-major (7,13,n) Int32 array at offset 524,289, for n = 3, 17,
257 and 4,099. Store i mod 65,521 at physical position i. Use
labels (−3,5,−11). Time each operation over two warmup and seven
measured batches in three processes on CPU 3, reversing the
program order in the middle pair.

- Form the labeled view, flip the last axis, select both outermost
  and innermost axes backwards with respective step magnitudes
  1 and 2, or project a previously selected plane by fixing the
  middle axis at i mod 13. Retain the view and consume its count
  over 8,192 iterations. Preserve labels on reversal.
- Sum 1,024 absolute offsets of a fully reversed view 64 times per
  batch. Reset u to 20261230 and use the [tail recurrence](../references.md#boostaccumulators-weighted-tails)
  for 1,025 positions, dropping the first. Shift u right by 0, 16
  and 32 bits for the three coordinates, take remainders modulo
  the axis lengths and add the labels.
- Pack a dense view, its full reversal, the signed selection, its
  step-three variant or the middle-axis projection at 6 of the
  step-two selection. Use max(4, floor(262144/count)) iterations.
  Consume the length plus first, middle and last entries with
  weights 1, 3 and 11. Include result allocation and destruction.

On Boost use `multi_array_ref`, `reindex`, reversed index ranges
and scalar indices for projections. Derive offsets by subtracting
the storage start from each selected cell pointer. Pack with
nested logical loops into a freshly allocated Int32 array without
preinitialization. Both implementations retain the result through
a compiler barrier. The C++ release build omits assertion checks.
Kiln validates indices and slice endpoints. Compare only valid
inputs. All 7,392 timed batches had matching checksums.

## Results

Median ns per call ± median absolute deviation at n = 4,099.
Construction is separate from steady-state use.

| Create a view | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Reindex | 2.23 ± 0.00 | 4.08 ± 0.01 | 2.57 ± 0.01 | 1.97 ± 0.00 |
| Reverse | 0.98 ± 0.00 | 2.96 ± 0.01 | 0.98 ± 0.00 | 1.78 ± 0.01 |
| Slice | 14.42 ± 0.01 | 4.82 ± 0.00 | 16.71 ± 0.01 | 1.57 ± 0.00 |
| Project | 1.58 ± 0.02 | 6.85 ± 0.00 | 1.59 ± 0.00 | 1.39 ± 0.00 |

| Operation | AMD 1 | AMD 8 | AMD Boost | Intel 1 | Intel 8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| 1,024 offsets | 3149 ± 8 | 506 ± 4 | 102 ± 0 | 2647 ± 9 | 682 ± 1 | 493 ± 2 |
| Dense | 75336 ± 363 | 25574 ± 423 | 21660 ± 173 | 75614 ± 165 | 26294 ± 73 | 34445 ± 82 |
| Reversed | 75544 ± 115 | 30621 ± 886 | 39492 ± 78 | 75523 ± 185 | 26288 ± 134 | 55938 ± 285 |
| Step −2 | 40003 ± 115 | 24775 ± 213 | 22619 ± 278 | 38370 ± 71 | 19022 ± 54 | 32886 ± 13 |
| Step −3 | 27952 ± 110 | 33015 ± 130 | 17872 ± 60 | 26792 ± 151 | 22553 ± 45 | 23486 ± 20 |
| Plane | 3056 ± 11 | 1403 ± 11 | 1578 ± 3 | 2975 ± 26 | 1516 ± 25 | 2072 ± 14 |

For n = 3 the original width-eight reversal at `4882685` copied
91 three-cell rows separately. Joining descending contiguous rows
reduced the median from 145 to 33 ns on AMD and from 123 to 32 ns
on Intel. At n = 17 the reductions were 239 to 119 ns and 273 to
113 ns. Different signs or padding prevent joining. For the long
step-three rows, AMD width eight was slower than scalar. Boost's
unchecked offsets and signed selection were faster on both hosts.

## Memory and compilation

With n = 4,099 and width eight, trace
`KGEN_CompilerRT_AlignedAlloc` through non-inlined wrappers at
optimization level 3. Both hosts recorded no allocation for
labeling, reversal, signed selection, projection or one offset
group. Packing the full reversal, step-two selection and plane
requested one allocation each for 1,492,036, 746,200 and 57,400
bytes respectively. Intel heaptrack recorded 276,126 allocations
over the entire Boost driver including setup and warmup. Build
figures cover all five widths in the native driver and one
implementation per operation in the C++ driver.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.89 | 393656 | 63328 | 18432 |
| AMD Boost | 0.65 | 196568 | 21744 | 11776 |
| Intel Kiln | 3.16 | 415992 | 65416 | 25404 |
| Intel Boost | 1.03 | 260620 | 19345 | 13620 |
