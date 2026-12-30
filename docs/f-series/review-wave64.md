# F253–F256 · Continuous intervals

[Contracts](../continuous-intervals.md) · [Boost fixtures](../references.md#boosticl-continuous-interval-bounds) · [Verification](verification.md)

## Checking points and gaps

Treat each endpoint as a point and each gap as a continuum.
With the coordinates doubled, a bit per integer tick covers each
possible region separately. Count a set bit at an odd tick as a
gap even when no adjacent point belongs to the interval. This
distinction is needed both for singleton detection and for the
number of connected runs after subtraction.

Compare the pinned Interval on ordered right-open inputs and on
nonempty operands where its overlap and coverage rules differ.
Exercise all four endpoint policies, reversed input, equal and
extreme coordinates, strings, move-only borrows and copy counts.
The Boost.ICL comparisons matched all 16,900 endpoint cases and
104,976 pairs each for containment, intersection and subtraction.
For SIMD membership check every tail length, offsets, signed zero,
infinity and NaN points. A width-three probe must fail at compile time.

At `b9041e2` AMD passed 1,471 unique exports, 752 runners (3,202
tests), 750 examples, ten package and export checks, 58 portability
jobs and 279 optimized drivers. Intel passed the four focused pairs,
build and packaged examples. See `profiling/blue0/dec29/w64/`.

## Membership throughput and value operations

Use the [driver](../../benchmarks/continuous_intervals.mojo) and
[timing procedure](../references.md#continuous-interval-timing-procedure).
The 190 cells on each host agreed on checksums across applicable
implementations. Times below are median ± MAD microseconds per
1,048,583 Float64 point queries on reused data.

| Bounds | AMD scalar / 4 / 8 / Boost | Intel scalar / 4 / 8 / Boost |
|---|---:|---:|
| Open | 779±0.35 / 99.7±0.93 / 69.9±0.5 / 286±0.49 | 700±11 / 156±0.44 / 170±2.1 / 1,170±43 |
| Right-open | 780±0.56 / 100±0.39 / 69.5±0.73 / 288±0.69 | 698±5.7 / 156±0.95 / 170±3.9 / 1,170±27 |
| Left-open | 780±0.27 / 78.6±0.14 / 69.3±0.23 / 671±350 | 716±24 / 170±14 / 168±14 / 1,200±16 |
| Closed | 780±0.26 / 78.9±0.51 / 69.5±0.17 / 289±1.1 | 698±8.4 / 156±0.7 / 170±1.5 / 1,170±19 |

The large right-open scan processed about 15.1 billion points/s at
width eight on AMD and 6.7 billion points/s at width four on Intel.
Pinned Interval took 318±1.9 and 319±0.79 µs respectively. On seven
points width four took 2.07±0.0085 and 4.2±1.9 ns, width eight
4.98±0.013 and 8.07±3.4 ns, and Boost 2.26±0.021 and 5.14±0.22 ns.
Widths exceeding the input run only the tail loop. Take care with
small Intel samples and the variable AMD left-open Boost timings.

| Work on 65,539 pairs, µs | AMD Kiln / Boost | Intel Kiln / Boost |
|---|---:|---:|
| Build one list and drop | 132±0.18 / 95.7±0.46 | 139±0.64 / 189±1.6 |
| Test overlap | 154±0.84 / 170±0.78 | 200±3.7 / 482±4 |
| Intersect | 220±0.64 / 461±1.2 | 474±15 / 1,170±9.1 |
| Subtract | 781±5.3 / 295±0.89 | 754±15 / 809±17 |

Subtraction constructs the live prefix of an inline vector. Boost
uses two one-sided clips on overlap. Both return the same set of
pieces. Avoiding allocation does not remove all construction cost.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 2.63 / 0.70 | 58,521 / 13,491 | 24,320 / 13,516 |
| Intel | 4.69 / 1.35 | 60,024 / 12,015 | 33,804 / 13,752 |

The reduced run through 257 points gave 12 and 15 aligned
allocations for one and two repetitions on both hosts. The
difference corresponds to the three additional list builds.
See `profiling/F256/{amd,intel}/trial1/`.
