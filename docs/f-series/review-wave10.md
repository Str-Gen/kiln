# F037–F040 · Lazy ranges

The [range adapters](../lazy-ranges.md) share the same strided reader
with tensor packing and the same mask order with stable partition.
Unary and binary numeric transforms use a single iterator and drain
implementation. The [scan overloads](../scan.md#iterator-input)
accept any compatible finite iterator.

## Comparison

Follow the [Boost.Range and Iterator protocol](../references.md#lazy-range-panels).
All 224,779 records matched byte for byte on the Intel launch machine.
An independent generator also checked every field using explicit
positions, scalar predicates, direct arithmetic and integer prefix sums.

| Driver | Rows | SHA-256 of both raw files in `profiling/F0NN/intel` |
|---|---:|---|
| [F037](../../benchmarks/strided_view.mojo) | 66,456 | `3db91b8bcbe18a7efd96612f006b0613377ec3eb303767cc2ce3dc289784c577` |
| [F038](../../benchmarks/filtered.mojo) | 29,471 | `d403bbb59184a9977f98363335c37e6cd1373f87daa9b8c8f6f8eabe8a4e0953` |
| [F039](../../benchmarks/transformed.mojo) | 66,456 | `1af2998e27c5c2ba0e1d25f2500505799fc1681a8fbc5bea11f257acbee6cda4` |
| [F040](../../benchmarks/zip_view.mojo) | 62,396 | `aca1fbf50963df0ee69e46cac6690a581dfef50a1fa9fb905832393ac1c76be8` |

The tensor and wavefront replays reproduced all 79,725 and 9,796
prior rows respectively. The 23 new and 52 related native cases passed,
including comparisons with `std.iter`, counted copies and drops, mutable
aliasing, arbitrary tails and collection after partially draining a
group. Thirteen examples printed identical results from source and
the compiled package. Twenty-two invalid uses failed compilation.
Additional compile-only list probes found a difference in the pin.
A plain `iter(list)` followed by `clear()` and a pull compiled. The
interior borrow through `ImmSpan(list)` rejects that sequence.
The list overloads keep this latter borrow. The invalid cases were
never executed.

## Timing protocol

Use the Intel Core Ultra 7 255H, AVX2, powersave, one process at a
time pinned to P core 3. Use Mojo 1.3.0 (421b1046), G++ 16.2.1 and
the [array panel flags and dependency checks](../references.md#array-and-matrix-panels).
Time a complete call, including result destruction, with the
[shared timer](../../benchmarks/value_timing.mojo) and equivalent C++.
Discard a native process as warmup. Run three rounds with native
first in the first and third rounds. Discard two samples and keep
seven per process. Rotate the first native width with the sample.
Each sample averages max(2,⌊16384/n⌋) calls. Report the median of
the three process medians in ns per call. A paired ratio range
spans the three quotients of medians from the same process.

Use [the comparison inputs](../../benchmarks/view_inputs.mojo) with
n = 7, 65, 1027, 65539. Take j = 0, 4, 5, 7 and for F038 also 1, 2, 3.
Build storage and strided views before timing. Include any filter,
transform or zip construction. Keep the sources and results live at
compiler barriers. Use width 0 for ordinary loops and callbacks,
1 for the scalar numeric policy, 2 through 16 for SIMD, also 32 and
64 on F038–F040. Boost uses width −1. F037 only packs values. F038–F040
use two consumers.

- Mode j builds the whole list. Reserve the source upper bound for
  generic and Boost output. A numeric filter reserves the remaining
  upper bound on the first match. A numeric transform allocates exactly
  the common output length. Count 65536 + length plus the first, middle
  (floor) and last values weighted 1, 3 and 11 when nonempty.
- Mode j+8 stops after 13 outputs or exhaustion. Accumulate (4096+x)
  times the one-based output index. No result list is allocated. A
  Boost filtered iterator can seek its first match during construction.
  Include that work. Stop before advancing past the last requested value.

Validate every sample against an independent scalar checksum multiplied
by the repetition count, require unique complete keys and positive finite
times. Save `final-{mojo,boost}-{1,2,3}.csv` in each Intel directory.
GNU `size` reports 36,096, 73,782, 51,770 and 66,842 bytes of text in
the four native drivers, including runtime and all widths.

## Filter allocation experiment

In one executable rotate four full-drain choices across the same panels
and protocols, widths 1, 4, 8, 16, 32, 64. Use three processes after
warmup. The starting version fills the output upper bound with zeros
and uses a compressed store above width 16. The selected version reserves
that capacity and appends complete groups, overwriting their accepted
prefix in order and shrinking the excess on mixed groups. On AVX-512
with 4- or 8-byte elements, resize by exactly the selected count and
use a masked compressed store. Also try initially reserving only
min(upper, max(64, ⌊upper/32⌋)) or extracting masks with at most two
matches bit by bit. All 14,112 checksums passed in
`profiling/F038/intel/collect-final-{1,2,3}.csv`.

| n = 65,539, width 16 | Initial ns | Selected ns | Small reserve ns | Sparse bits ns | Initial / selected |
|---|---:|---:|---:|---:|---:|
| x ≥ 0 | 83,601 | 60,016 | 74,990 | 77,472 | 1.390–1.408 |
| x ≥ 125 | 49,329 | 36,212 | 32,208 | 34,095 | 1.362–1.379 |
| All | 76,312 | 28,012 | 58,052 | 28,922 | 2.704–2.883 |
| None | 12,008 | 12,006 | 12,008 | 11,996 | 0.999–1.001 |

Both alternative heuristics helped sparse matches here. The selected
path avoided repeated allocation on dense output while leaving the
no-match case allocation-free. Reserved capacity for sparse output
can still scale with input size. The Intel results cover the AVX2 path.

## Intel measurements

All 25,032 recorded samples passed. Full consumption uses n = 65,539.
The prefix rows use n = 1027, j = 0. Boost uses the same output
semantics. The native bulk path can initialize a destination directly,
whereas the C++ adapter reserves and pushes. The timed implementations
run in separate processes with variable CPU frequency. Treat those
medians as observations, without a cross-language speed ranking.

| Driver | Work | Callback or loop | Width 1 | Width 4 | Width 16 | Boost |
|---|---|---:|---:|---:|---:|---:|
| F037 | Pack contiguous | 16417 | 13474.5 | 7778.5 | 6927.5 | 38401.5 |
| F037 | Pack step 2 | 17790.5 | 14674.5 | 11239.5 | 10306.5 | 40595 |
| F038 | Collect x ≥ 0 | 209873 | 192601.5 | 42446 | 28200.5 | 200907.5 |
| F038 | First 13 matches | 20.9 | 15.6 | 38.5 | 41.3 | 16.4 |
| F039 | Collect 3x | 35470 | 18607 | 8887.5 | 8521.5 | 38302.5 |
| F039 | First 13 values | 10.9 | 7.1 | 35.8 | 38.1 | 4.3 |
| F040 | Collect x−y | 37866.5 | 25247.5 | 14466 | 11046 | 41855.5 |
| F040 | First 13 differences | 8.5 | 8.7 | 36.9 | 39.1 | 6.3 |

A second set alternates the order of two native variants within
each sample of a complete drain. For F037 compare the previous
separate contiguous and gather loops to the shared reader with
the additional step-two shuffle. For F038–F040 compare repeated
`next` into a reserved list with `collect()` on the same numeric
policy. Use widths 1, 4, 8, 16, also 32 for F038–F040. All 15,288
checksums passed in `variants-final-{1,2,3}.csv`.

| n = 65,539, width 16 | Prior / shared or pull / collect, step 1 | Step 2 | Step 17 |
|---|---:|---:|---:|
| F037 | 0.999–1.010 | 1.063–1.068 | 1.003–1.008 |
| F038 | 3.417–3.639 | 2.796–2.912 | 1.083–1.179 |
| F039 | 22.321–22.416 | 17.627–18.783 | 1.713–1.779 |
| F040 | 15.525–16.097 | 8.453–8.716 | 1.235–1.279 |

These correspond to j = 0, 4, 7. Right steps in F040 are 1, 3, 7.
Short prefixes can favor scalar pulls. For long contiguous transforms,
complete groups avoid repeated extraction, cursor checks and appends.
Sparse memory access limits this benefit. Width one stays the default.

## Verification

The clean Intel snapshot matched the input manifest before and after
verification. Formatting left 1,139 files unchanged. The compiled package
occupied 4,449,490 bytes. All 336 test tasks passed. The 333 runner
summaries covered 1,692 cases with no skips, alongside three standalone
assertion programs. All 334 examples ran. The existing unused loop
variable warning in the linked deque test remains.

Generic x86-64 tests ran on Intel. The cross builds produced generic
AArch64, Cortex-A78 and Zen 5 objects. The assigned blue0 execution is
still pending.
