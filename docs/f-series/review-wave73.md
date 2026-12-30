# F289–F292 · Typed alignment and scratch

[Contracts](../aligned-scratch.md) · [Boost fixtures](../references.md#boostalign-typed-storage) · [Verification](verification.md)

## Address boundaries and live values

An alignment window uses the element stride to find a reachable
boundary. For an odd stride this can require skipping several
elements. For some even strides the boundary is unreachable from
the given offset. The independent search matched all 177,408
partitions. A further 65,536 layout steps agreed with Boost.Align,
including empty fields and tail padding to the next record.

Only the live prefix of each scratch allocation holds objects.
A failing initializer rolls back the new suffix. A successful
relocation moves the prefix and transfers destruction responsibility
once. Both the fixed-capacity and resizing traces matched all
65,536 states apiece with a typed Boost allocator. Native tests
add signed limits, invalid alignment, stale borrow rejection and
move-only lifetimes, including failures during extension.

At `043f6ef` AMD passed 1,517 unique exports, 788 runners
(3,318 tests), 786 examples, ten package and export checks,
80 portability checks and 288 driver builds. See
`profiling/blue0/dec29/w73/`. Intel passed the four focused pairs,
two prior pairs, build and the packaged examples.

## Growth and scans

Run the [driver](../../benchmarks/aligned_scratch.mojo) under
the [aligned scratch procedure](../references.md#aligned-scratch-timing-procedure).
All checksums agreed across scalar, SIMD and Boost paths on both
hosts. Times are medians ± MAD in microseconds per batch across
21 samples. These construction workloads include the scalar Mojo
checksum. The C++ compiler could vectorize its simple loop.

| 4,099 values | AMD Mojo | AMD Boost | Intel Mojo | Intel Boost |
|---|---:|---:|---:|---:|
| Fresh | 1.84±0.009 | 0.25±0.01 | 5.32±0.074 | 0.881±0.012 |
| Refill | 1.81±0.01 | 0.22±0.001 | 5.26±0.061 | 0.835±0.01 |
| Exact growth | 20.1±0.51 | 15.3±0.12 | 40.2±3.3 | 44±2.5 |
| Geometric growth | 2.41±0.011 | 0.851±0.01 | 5.98±0.26 | 2.21±0.063 |

Geometric growth substantially reduced the cost of 17-element
increments on both hosts. Reusing an allocation changed the total
time only slightly for this size. Checksum cost matters, so the
next comparison keeps allocation and initialization outside timing.

| Scan and unit | Width 1 | Width 8 | Width 16 | C++ loop |
|---|---:|---:|---:|---:|
| AMD aligned 65,539 µs | 16.1±0.029 | 3.04±0.009 | 1.55±0.009 | 1.53±0.001 |
| AMD shifted 65,539 µs | 16.1±0.03 | 3±0.05 | 1.54±0.001 | 1.54±0.001 |
| Intel aligned 65,539 µs | 44.5±0.22 | 6.18±0.33 | 5.61±0.045 | 6.24±0.02 |
| Intel shifted 65,539 µs | 44.6±0.3 | 8.67±0.44 | 6.74±0.068 | 7.69±0.075 |
| AMD aligned 7 ns | 1.51±0.0019 | 2.09±0.1 | 2.03±0.0021 | 1.58±0.0045 |
| Intel aligned 7 ns | 3.76±0.067 | 4.56±0.16 | 4.56±0.047 | 3.09±0.0034 |

The width-16 sum of squares reduced the median for the long
aligned scan by about 10× on AMD and 8× on Intel relative to
width one. With seven elements no full vector of that size fits.
The scalar boundary handling is then the entire scan. The result
depends on this unsigned reduction and input length.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.45 | 313812 | 39950 | 12032 |
| AMD Boost | 0.51 | 166920 | 12165 | 12032 |
| Intel Mojo | 4.45 | 325360 | 40400 | 19280 |
| Intel Boost | 0.92 | 190552 | 10758 | 13788 |

Both processors showed 297 aligned allocation requests in the
reduced workload, 590 after doubling all repetitions and 297
when doubling just refill and prepared scans. Raw data is under
`profiling/F292/{amd,intel}/trial1`.
