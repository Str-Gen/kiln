# F029–F032 · Array processing

The [array contracts](../multi-array.md) separate ownership and
borrowed layout. A rank-two view feeds the existing dense interfaces
and [sparse products](../sparse-products.md) without packing. The
fixed-rank representation specializes by element type and rank.
Changing an extent or a permutation needs no new code generation.
The sparse product reuses the established CSR and matrix error types.
Its wide-range path shares the heap primitive with partial sorting.

## Comparison

The [comparison procedure](../references.md#array-and-matrix-panels)
pins Boost.MultiArray, its Boost.Functional dependency and
Boost.uBLAS. The 317,495 CSV records agreed byte for byte with the
ignored C++ adapters on the Intel launch machine. An independent
integer model also regenerated every field. It computes addresses
by folding the coordinates into a physical ordinal, and products by
adding outer products to a dense integer grid before dropping zeros.
The files are under `profiling/F029/intel/` through `profiling/F032/intel/`.

| ID | Records | SHA-256 per implementation |
|---|---:|---|
| F029 | 33,153 | `6bcfa1c88943e5661c88567cb4f26eb63f3d46552ad736320c9215c7e39d49d6` |
| F030 | 79,725 | `1b6f73e0e4002b264872c0118e4b0f158321db6f3c1ba48200d2973e1f4cccf5` |
| F031 | 82,880 | `89694b0bd2863acda79d7e1d6b1ef639fe4b2b93927d5a5ca63868cc29f7971c` |
| F032 | 121,737 | `08c81309a78ccbf57551ba6dc861c5059996a43c01d1d4402057d9480573007a` |

## Measurement protocol

Use the Intel Core Ultra 7 255H with AVX2, powersave, one process at
a time on P core 3. Use Mojo 1.3.0 (421b1046), G++ 16.2.1 and the
[recorded flags](../references.md#array-and-matrix-panels).
Run one native warmup process and three measured rounds with native
first in the first and third rounds. Each process discards two samples
and keeps seven per case. Rotate the first native width. Perform
max(2,⌊16384/n⌋) calls per sample. Use the same deterministic inputs
as the comparison, with the sizes below. Check the entire sample grid,
positive finite timings and exact integer checksums including every
repetition. Raw times are ns per call. Frequencies may vary between
processes.

- [F029](../../benchmarks/multi_array.mojo) and
  [F030](../../benchmarks/tensor_view.mojo) use n = 7, 257, 4099 and
  65539. Time F029 zero-filled allocation separately, consuming the
  physical size plus the last logical element. For mapping, preload
  three n-element coordinate columns and sum n offsets in each call.
  Use address differences on valid Boost input. Kiln checks every
  axis. F030 times allocation and packing from a prebuilt view.
  The output size is 15n except in mode 1 where it is
  15⌊(n+1)/3⌋. Consume size plus a weighted sample of the output.
- [F031](../../benchmarks/csr_matmul.mojo) and
  [F032](../../benchmarks/csr_dense.mojo) use n = 7, 67, 257 and 1027.
  Construct both operands outside timing. Time complete output
  construction, including validation, workspace and result storage.
  For F031 consume the stored count, the middle column, 100000 and
  the weighted sample of stored values. For F032 consume the dense
  size, 100000 and the weighted sample. A second native F032 path
  extracts each RHS into one reusable column, calls `csr_matvec`
  with a fresh result and scatters it into the same row-major layout.
- For a list of m values the weighted sample is the sum at indices
  0, ⌊m/2⌋ and m−1 with weights 1, 3 and 11. All timed lists are
  nonempty. Use a compiler barrier on the constructed object. Exclude
  compilation, file I/O and data generation. Use widths 1, 2, 4, 8
  and 16 and the [shared timing driver](../../benchmarks/value_timing.mojo).

## Paired experiments

Within one executable alternate which version runs first by cyclically
rotating the variants on each sample. Use the same data, checksums,
CPU, compiler and sample counts as above. Warm each executable in
its own extra process. All versions use the scalar tail.

All 12,348 retained samples passed the checksum and coverage checks.
The ranges below are the minimum and maximum of three ratios of
within-process medians, baseline divided by alternative. The two
larger n values quoted below refer to the largest case for each ID.

- **F029** compared early checks on each of three axes with one final
  mask reduction using unsigned or signed comparisons. At n = 65539
  and width four, the two ratios were 0.701–0.719 and 0.683–0.693.
  At width two both were above 1.06. Keep the early checks.
- **F030** compared grouped loads and stores with copying contiguous
  runs by `unsafe_memcpy`. For mode zero at n = 65539 the ratio was
  1.065–1.071 at width eight and 0.949–0.953 at width sixteen.
  Replacing irregular gathers with unrolled loads at width eight
  gave 0.984–1.005 on the step-three slice and 1.003–1.005 on the
  transposed view. Keep the original grouping.
- **F031** compared mask-driven single appends with counting live
  entries first, extending the two lists once per row and storing
  consecutive values and indices in groups. At n = 1027, width eight,
  the ratio was 2.322–2.382 for full input, 2.506–2.564 for interleaved
  entries and 0.989–1.021 for the unchanged heap path. Replacing
  irregular updates with unrolled loads on top of two passes reduced
  the first two ratios to 2.128–2.160 and 2.377–2.450. Scalar updates
  gave 1.621–1.732 and 2.349–2.388. Adopt the two passes with grouped
  updates. The pinned List uses amortized growth for this resize.
- **F032** compared explicit gathers on noncontiguous columns with
  unrolled reads into a vector. At n = 1027 and width eight the ratios
  were 0.968–0.983 on contiguous input, 1.289–1.316 at stride two
  and 1.216–1.269 on the transpose. Splitting contiguous and strided
  kernels at the entry point gave 1.021–1.039, 1.002–1.016 and
  1.008–1.038. Combining the split with unrolled reads gave
  1.021–1.038, 1.286–1.314 and 1.227–1.269. Adopt unrolled reads
  without duplicating whole kernels. Keep the explicit gather on
  AVX-512F pending a native measurement there.

## Final Intel samples

All 5,460 retained samples passed. Times are medians of the three
process medians in ns at the largest n. The last column gives the
range of width-one time divided by width-eight time within each
native process. The extra column covers F029 allocation and F032
repeated matrix-vector calls. Modes follow the [input definitions](../references.md#array-and-matrix-panels).

| ID | Mode | Boost | Extra | 1 | 2 | 4 | 8 | 16 | 1 / 8 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| F029 | 0 | 175,098.5 | 175,421.5 | — | — | — | — | — | — |
| F029 | 1 | 31,394.0 | — | 343,957.0 | 330,466.0 | 132,293.5 | 82,167.5 | 57,566.5 | 4.18–4.19 |
| F030 | 0 | 1,323,713.0 | — | 338,448.0 | 335,383.0 | 332,433.0 | 358,562.5 | 313,849.5 | 0.94–0.96 |
| F030 | 1 | 522,363.0 | — | 217,720.5 | 217,177.0 | 221,143.5 | 236,732.5 | 220,036.0 | 0.92–0.92 |
| F030 | 2 | 3,057,471.5 | — | 2,988,749.0 | 2,979,302.5 | 3,082,813.5 | 3,199,181.0 | 3,023,420.5 | 0.93–0.93 |
| F031 | 0 | 214,960.8 | — | 83,777.1 | 61,022.4 | 46,818.6 | 43,066.7 | 50,827.1 | 1.94–1.97 |
| F031 | 1 | 195,088.9 | — | 54,999.2 | 45,292.5 | 38,886.0 | 36,293.1 | 41,555.1 | 1.50–1.54 |
| F031 | 2 | 11,352.2 | — | 5,098.0 | 5,086.7 | 5,099.8 | 5,096.4 | 5,113.3 | 1.00–1.00 |
| F032 | 0 | 52,482.9 | 118,882.5 | 82,402.4 | 26,679.5 | 21,136.6 | 17,499.7 | 19,019.1 | 4.70–4.74 |
| F032 | 1 | 93,652.9 | 119,513.9 | 89,865.5 | 43,544.9 | 40,252.9 | 45,476.1 | 42,652.9 | 1.97–2.01 |
| F032 | 2 | 124,689.1 | 118,180.8 | 92,234.3 | 45,489.0 | 37,687.7 | 42,361.0 | 41,376.1 | 2.17–2.20 |

Mapping benefits from independent coordinate columns. Boost has
cheaper unchecked access on these valid coordinates. F030 includes a
fresh allocation and repeated traversals of a strided source. Width
eight lost to width one in all three large packing cases. F031's
heap merge is sequential. F032 benefits from reusing a sparse row
for several dense columns and from contiguous RHS access. At stride
two and on the transpose, width four gave the lowest median. No
single width wins across the four components.

## Review and verification

The shared layout owns no elements. Both borrowed and owning indexing
use its checked arithmetic. The dense row trait admits generated
inputs while a matrix view retains the caller's lifetime. Keeping
runtime extents and strides avoids specializing on each shape.
The package grew by 56,856 bytes from wave seven. Both documentation
snippets and the four public examples ran. The next wave will reuse
the existing smallest-last and explicit-start Cuthill–McKee routines.
The [revised priorities](../../prompts/f-series.md#wave-9--graph-layout-and-access)
add automatic starting vertices and a wavefront measurement.

On Intel, 22 new tests and 73 related cases passed. Compilation
rejected twelve invalid uses including stale or immutable references.
Example output matched between source and package for the new APIs
and eight related examples. Generic x86-64 ran 72 cases. We also
generated generic AArch64, Cortex-A78 and Zen 5 objects. The final
matrix changes passed the affected checks again, including all
317,495 raw records. Native blue0 execution remains pending.

The clean Intel run matched the source manifest before and after the
suite. Formatting left 1,102 files unchanged and the package built to
4,333,153 bytes. All 328 test tasks passed. The 325 runner summaries
reported 1,647 cases without failures or skips. Three standalone
assertion programs also passed, and all 326 examples ran. The linked
deque test still warns about an unused loop variable.
