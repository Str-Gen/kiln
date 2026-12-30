# F297–F300 · Stable sample sorting

[Contracts](../sample-sort.md) · [Boost.Sort controls](../references.md#boostsort-sampling) · [Verification](verification.md)

## Stability and worker ownership

The caller projects records before the first move. Workers count
and scatter key and source-index pairs into disjoint intervals.
A bucket's intervals follow the original block order. Stable
sorting inside each bucket then preserves all ties. Repeated
cuts can isolate a frequent key. No bound on balance follows,
even with oversampling. The caller applies the final permutation.
Consequently a failed projection leaves every record in place
and movable records need no cross-thread lifetime guarantees.

The pinned runtime needs an explicit reference to the borrowed
callback in the coroutine wrapper. The version passing a captured
closure by value failed during lowering. The fallback uses the
same block function with no scheduled work. Standalone binaries
are essential for checking parallel execution on this compiler.
Running via `mojo run -j 1` limits runtime parallelism as well.

Three independent 37,008-case Boost.Sort controls agreed on cuts,
histograms and stable scatter. For the complete sort all 480
[trace cases](../references.md#sample-sort-trace) matched tagged
stable order. Standalone optimized and address-sanitized native
tests passed with 1, 2, 3, 4 and 8 available CPUs. A separate
AMD stress run checked 20,972,220 records for each affinity of
4, 8, 16 and 32 logical CPUs against the pinned stable sort.
It exercised reverse keys, frequent ties, uneven blocks and two
concurrent nested calls. See `profiling/blue0/dec29/300-cores.log`
and `300-stress2.log`. Effective worker counts still obey the
size cap, at most 16 for these stress inputs.

At `5a230a0` AMD passed 1,525 unique exports, 796 test runners
(3,346 cases), 794 examples, ten package and export checks,
90 portability checks and 291 optimized drivers. Intel passed
the four focused pairs, stable partition and integer sort,
the build and all six packaged examples. See
`profiling/blue0/dec29/w75/`.

## Counting and sampling

Use the [bucket procedure](../references.md#bucket-timing-procedure).
The 30 input and mode checksums agreed across variants and
hosts. Times are median ± MAD in microseconds per histogram for
65,539 Int32 values, 21 samples. Boost uses lower_bound per key.

| Buckets and data | AMD scalar / width 16 / Boost | Intel scalar / width 16 / Boost |
|---|---:|---:|
| 2 uniform | 222±2.4 / 1.66±0.01 / 262±1.3 | 269±3 / 3.28±0.014 / 219±1.7 |
| 8 uniform | 712±4.4 / 11±0.48 / 619±8.4 | 759±4.8 / 18.6±0.23 / 634±3.7 |
| 17 uniform | 945±3.4 / 25.8±0.35 / 829±4.4 | 1040±5.8 / 42±0.18 / 852±3.3 |
| 32 uniform | 1190±1.4 / 1190±1.7 / 1040±6.9 | 1250±6.5 / 1260±6.7 / 1030±3.5 |
| 8 skewed | 183±0.36 / 11.4±0.051 / 121±0.45 | 169±0.67 / 18.6±0.12 / 94.6±0.23 |

For seven cuts, width 16 processes about 5.96 billion values/s
on AMD and 3.52 billion/s on Intel here. The data fits in cache
and the vector algorithm rereads it for each cut. At 31 cuts
the binary fallback avoids more scans. Its cost exceeded the
Boost control. With seven input keys and eight buckets the
width-16 fallback took 29.7±0.34 and 46.7±7 ns on AMD and Intel,
against 20±0.23 and 24.3±0.65 ns for Boost. With 65 keys the
vector medians were 28.9 and 31 ns. Constructing the eight-bucket
plan for 65,539 keys cost 348±3.9 and 424±2.4 ns, versus 437±2
and 601±44 ns for the control.

## Distribution and complete sorting

Follow the [four-core procedure](../references.md#sample-sort-timing-procedure).
All 132 measured variants per host agreed on the 18 expected
checksums. Times are median ± MAD in ms for 1,048,579 tagged
records, over 21 samples. SIMD uses the native Int32 width.
Budgets include the caller.

| Algorithm | AMD uniform | Intel uniform | AMD skewed | Intel skewed |
|---|---:|---:|---:|---:|
| stdlib stable | 41.5±0.077 | 100±0.60 | 34.4±0.12 | 82.5±0.54 |
| Scalar, 1 | 61.5±0.16 | 149±2.2 | 22.7±0.36 | 43.8±3.9 |
| SIMD, 1 | 50.3±0.10 | 118±3.4 | 21.5±0.26 | 38.5±0.75 |
| SIMD, 2 | 33.8±0.28 | 78.6±10 | 21.0±0.59 | 38.7±2.5 |
| SIMD, 4 | 25.6±0.25 | 64.0±2.3 | 20.6±0.80 | 39.1±3.3 |
| Boost, 1 | 51.9±0.27 | 133±0.55 | 8.62±0.05 | 31.4±0.14 |
| Boost, 4 | 14.1±0.094 | 36.0±0.24 | 3.43±0.23 | 10.2±0.46 |

The four-worker vector path reached 41.0 and 16.4 million
uniform records/s. More workers helped less on skew. Boost
won both large four-worker comparisons. At 262,147 uniform
records the four-worker SIMD path took 5.63±0.069 ms on AMD
and 11.6±1.8 ms on Intel, against 9.29±0.017 and 10.1±0.023 ms
for the standard library. Worker overhead and variation on
Intel matter. For 17 uniform records the serial scalar medians
were 103 and 239 ns, compared with 32.6 and 73 ns for the
standard library. Keep the parallel and SIMD choices explicit.

Stable distribution alone on the largest input took 26.2±0.055
and 59.9±2.9 ms versus 21.3±0.08 and 26.2±0.46 ms for stable
sorting by bucket and recovering offsets. This compares the
result, with different work and storage under the two methods.

## Resource costs

| Driver and host | Binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---|---:|---:|---:|---:|
| Counts AMD | Mojo | 2.46 | 313908 | 40678 | 12032 |
| Counts AMD | Boost | 0.99 | 258508 | 38046 | 12032 |
| Counts Intel | Mojo | 4.51 | 323708 | 41365 | 19344 |
| Counts Intel | Boost | 2.85 | 354028 | 49291 | 13788 |
| Sort AMD | Mojo | 2.79 | 331180 | 60906 | 117024 |
| Sort AMD | Boost | 1.99 | 318092 | 107801 | 53096 |
| Sort Intel | Mojo | 5.35 | 336644 | 61785 | 126360 |
| Sort Intel | Boost | 4.85 | 360724 | 107432 | 53628 |

Both hosts counted 215 aligned allocations for the reduced
histogram workload, 306 for double repetitions and 295 for
double counting only. For sorting the corresponding counts
were 744, 1,398 and 750 when only scatter doubled. The native
sort driver includes the standard library runs. Its higher
process peak also includes cached keys, indices, permutations
and parallel scratch. Raw logs are in
`profiling/F298/{amd,intel}/trial2` and
`profiling/F300/{amd,intel}/trial1`.
