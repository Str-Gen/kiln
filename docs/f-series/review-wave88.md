# F349–F352 · Mixed-bound interval sets

[Contract](../continuous-sets.md) · [Boost.ICL controls](../references.md#joining-continuous-interval-sets) · [Verification](verification.md)

## Representation and bounds

Store disjoint components in increasing order. When one component
ends at the other's start, at least one must contain the common
endpoint to merge. Two open ends leave a hole. Subtracting an
open interval can leave singleton components on both sides.
Intersect two sets with a forward cursor in each input. A point or
an entire interval requires at most one candidate after binary
search. Point counts can also use disjointness to sum independent
SIMD passes for a bounded number of components.

The Boost.ICL controls agreed on 104,976 pairwise unions, 46,656
three-edit traces, 104,976 pairwise intersections and 111,132
point and interval membership decisions. Native tests compare
against an endpoint and gap model and cover scalar and vector
widths, unaligned tails and nonfinite points.

AMD at `20eb534` passed 1,587 export checks, 848 test runners with
3,534 cases, 846 examples, ten package and export checks, 109
portability jobs and 304 optimized drivers. Intel passed the focused
tests, examples, builds and package clients. See
`profiling/blue0/dec29/w88`.

## Edits and point batches

The [procedure](../references.md#continuous-set-timing-procedure)
gave matching checksums for 144 variants over 36 mode and size
pairs on both hosts. At 1,024 components the initial Intel run
varied even among identical scalar search paths. Rerun the same
binaries in ten fresh process pairs, Boost first in even pairs
and Mojo first in odd pairs, numbered from zero. Discard pair zero.
The table reports median ± MAD in µs over the remaining 63 samples.

For 4,099 components the cells give Mojo then Boost. For 65,539
points they give widths 1, 4, 8, 16 then Boost.

| Operation | AMD | Intel |
|---|---|---|
| Construct | 7.15±0.095 / 135±1.2 | 7.74±0.37 / 332±3.5 |
| Copy and remove | 2.63±0.041 / 47.2±0.42 | 3.94±0.44 / 146±1.7 |
| Intersect | 34.8±0.31 / 619±5.3 | 39.7±2.5 / 1950±20 |
| 1 component | 106±0.05 / 4.86±0.005 / 2.91±0.005 / 3.61±0.03 / 53.3±1.7 | 118±0.82 / 7.95±1.2 / 6.11±0.029 / 6.92±0.095 / 89.9±0.17 |
| 4 components | 158±0.14 / 19.3±0.075 / 11.8±0.0095 / 14.1±0.086 / 87.7±1.9 | 186±0.26 / 26.9±1.8 / 22.4±0.26 / 25.3±0.3 / 313±3.2 |
| 8 components | 205±0.23 / 38.7±0.085 / 23.8±0.015 / 28.4±0.21 / 110±1.4 | 239±0.82 / 50±0.26 / 44.3±0.07 / 50.5±0.33 / 367±3.2 |
| 9 components | 216±0.22 / 216±0.22 / 216±0.22 / 216±0.23 / 116±1.6 | 249±0.4 / 252±0.62 / 252±0.16 / 249±0.21 / 396±3.7 |
| 65 components | 363±0.19 / 362±0.23 / 362±0.18 / 362±0.12 / 184±2.5 | 435±2.5 / 437±1.2 / 438±3.7 / 445±13 / 601±3.6 |
| 1,024 components | 921±35 / 905±22 / 877±17 / 889±23 / 2050±47 | 7610±110 / 6590±1100 / 7770±120 / 7080±690 / 6080±78 |

Ascending insertion favors a contiguous buffer. These results do
not predict the cost of inserting repeatedly at the front. Width
eight gave the lowest median for all three small sets in this
batch. Above eight components every native path uses scalar binary
search. Intel still showed substantial variation for 1,024 components.
Do not infer a width ranking for that workload.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.71 | 327756 | 59458 | 12544 |
| AMD Boost | 0.90 | 273776 | 21445 | 11520 |
| Intel Mojo | 5.08 | 342496 | 61467 | 19432 |
| Intel Boost | 1.74 | 347360 | 21164 | 13788 |

The reduced native probe on each host recorded 152 aligned calls
at one repetition and 192 at two, including the owning workloads.
Raw data is under `profiling/F352/{amd,intel}/trial1` with the
longer run in `recheck`.
