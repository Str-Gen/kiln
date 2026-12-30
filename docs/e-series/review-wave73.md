# E289–E292 · Interval elementary functions

[API and enclosure proofs](../interval-elementary.md) · [Boost panels](../references.md#boostinterval-elementary-functions) · [Driver](../../benchmarks/interval_elementary.mojo)

## Evidence

All 189,765 high-precision brackets agreed, including intervals
with interior extrema. The native tests verify constants through
rational bounds and use independent power series at small arguments.
They cover every finite exponent field, subnormal transitions and
the two neighbors of one for log. The proof of containment applies
to all binary64 inputs. Exact agreement on the panel does not imply
smallest possible enclosures everywhere.

At both `87c408d` and `b8a6591` the AMD wave passed 3,347 cases,
three standalone checks, 758 examples and eight package consumers.
Both hosts passed the four final runners (20 tests) and examples. Intel
also passed the package consumers. Generic x86-64 and AddressSanitizer
runs passed on AMD. All eight AArch64 Linux objects compiled. Arm
execution remains unverified.

The first version used successive divisions for exp, one Horner
chain for log and all twenty reciprocal limbs for angle reduction.
Interleave two independent chains for exp and log and use only
five limbs for each angle. All panel outputs and 524,288 additional
interval results matched the first version bit for bit. For the
latter use 65,536 inputs following the eight native-only workloads
below, with i+1 replacing 1+(i mod 32) for quarter turns.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/interval_elementary.mojo` at `b8a6591`. Add
`-frounding-math -fno-fast-math` for the C++ driver. Use three
processes per driver, pinned to CPU 3, alternating order across
process pairs. For each workload run two warmup and seven measured
batches of 8,192 operations indexing a prebuilt array cyclically.
Keep each result. Fold each endpoint bit pattern b by XOR with
b >> 32. Add the upper fold to 2654435761 times the lower fold
and accumulate the low 32 bits for the batch. All comparable
checksums agreed across 672 measured batches. Report median ±
median absolute deviation in ns per call over 21 samples.

The Boost.Interval hardware-directed elementary calls differed
from the high-precision brackets, including some failures of
containment. For shared timings first run both external builds on
the k/16 panel at their timing flags. Select points with **identical**
bounds to Kiln and high precision on both CPUs. Use k in the four
`_shared` calls in the driver. Store points in a vector and call
exp, log, sin or cos on one double interval with the documented
rounding policy. These are selected workloads. The results depend
on system math and rounding-mode costs and cannot establish a
general speed ranking.

| Point | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Exp | 91.73 ± 0.13 | 28.95 ± 0.08 | 133 ± 16 | 22.03 ± 0.01 |
| Log | 69.95 ± 0.10 | 144 ± 0 | 110 ± 2 | 20.90 ± 0.01 |
| Sin | 65.52 ± 0.06 | 409 ± 11 | 99.93 ± 0.12 | 115 ± 0 |
| Cos | 64.97 ± 0.05 | 442 ± 7 | 98.42 ± 0.10 | 108 ± 0 |

Use the [tail recurrence](../references.md#boostaccumulators-weighted-tails)
seeded with 20261230 for 4,096 additional inputs. At each updated
word u let a = (u >> 32)/4194304 − 512. Clear the sign and the
lowest bit of the exponent field and interpret the result as
binary64 b. Exp uses [a,a+1/8] and log uses b through the next
value toward the largest finite point. Sine and cosine use three
sets each. For spans start at a and add the low sixteen bits of
u divided by 8192. For binary points use b. For turns use
(1+(i mod 32))π/2 with binary64 π and zero-based i.

| Native workload | AMD | Intel |
|---|---:|---:|
| Exp span | 183 ± 0 | 238 ± 0 |
| Log span | 173 ± 0 | 266 ± 0 |
| Sin span | 123 ± 0 | 192 ± 0 |
| Cos span | 123 ± 0 | 190 ± 0 |
| Sin binary | 39.26 ± 0.05 | 58.15 ± 0.05 |
| Cos binary | 37.08 ± 0.05 | 56.32 ± 0.06 |
| Sin turns | 27.03 ± 0.02 | 34.98 ± 0.02 |
| Cos turns | 26.74 ± 0.04 | 34.17 ± 0.03 |

On AMD and Intel respectively the baseline exp span took
417.26 ± 0.66 and 565.97 ± 0.34 ns. Log spans took
203.91 ± 0.11 and 343.40 ± 0.14 ns. Sine spans took
151.36 ± 0.09 and 230.59 ± 0.35 ns. The revised kernels
reduced all three medians on both CPUs. Dispersion on Intel
exp points remained higher than for its wider spans.

## Storage and builds

No aligned allocation calls were recorded on either CPU at
`KGEN_CompilerRT_AlignedAlloc` for a non-inlined wrapper applying
all four operations to [0.75,4], π, the largest finite point,
1e−16 and the whole line. Intel heaptrack recorded 18 allocations
across the external program, including 16 preparing the input
vectors. Native text grew from 46,503 and 46,710 bytes on AMD
and Intel. The native driver includes eight additional workloads.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.43 | 391124 | 47640 | 12032 |
| AMD Boost | 0.40 | 124600 | 29546 | 11776 |
| Intel Kiln | 2.27 | 392792 | 48159 | 19392 |
| Intel Boost | 0.48 | 159880 | 27023 | 13568 |
