# F345–F348 · Multi-column zip

[Contract](../zip-adapters.md#f345--padded-triples) · [Boost.Range controls](../references.md#multi-column-zip-comparisons) · [Verification](verification.md)

## Ownership, shape and projection

Padded triples return three owned fields, copying from left to right.
A homogeneous zip can take a runtime number of columns and lend cells
of move-only types. Rows borrow the outer descriptors. On this pin
an inner list can be resized between accesses. A missing cell after
a shrink now raises a checked bounds error. Negative probes verify
that a live cell cannot survive inner storage replacement and a row
cannot survive outer storage replacement.

A padded dynamic row instead owns its elements. The policy runs only
for missing cells. Scalar projection preserves callback order and
leaves the failing and subsequent output slots unchanged. The SIMD
path for triples permits only independent lane operations.

The Boost controls agreed on 60,112 triples from 4,913 shapes,
6,561 common-prefix cases with writes, 6,561 padded shapes and
88,434 bounded output pages. These compose fixed-arity Boost zip
and join operations. Native tests cover runtime arity, effect order,
aliasing and rejected policy types and widths.

AMD at `0d5b7ca` passed 1,585 export checks, 844 test runners with
3,521 cases, 842 examples, ten package and export checks, 109
portability jobs and 303 optimized drivers. Intel passed the focused
suites, examples, package builds and package clients. See
`profiling/blue0/dec29/w87`.

## Preallocated output

The [procedure](../references.md#bounded-triple-timing-procedure)
gave matching checksums on both CPUs for 120 variants over 15
mode and size pairs. Values are median ± MAD in µs over 21 samples.
Cells show the scalar callback, independent widths 1, 16 and 64,
then Boost. Partial pages write just over half of n results.

| Workload and n | AMD | Intel |
|---|---|---|
| Full columns, 1,048,583 | 957±11 / 925±22 / 195±11 / 154±8.7 / 1160±0.68 | 1220±1.7 / 1160±4.8 / 336±0.58 / 335±0.84 / 2150±12 |
| Ragged, 1,048,583 | 807±4.7 / 772±6 / 129±2.1 / 88.9±1.5 / 795±8.4 | 817±2.3 / 782±4.2 / 240±0.59 / 203±1.1 / 1670±19 |
| Partial, 1,048,583 | 461±2.5 / 447±5.7 / 82.8±1.1 / 64.5±0.55 / 535±0.17 | 574±5 / 532±2.2 / 158±1 / 156±1.9 / 1030±3.7 |
| Partial, 4,099 | 1.88±0.035 / 1.83±0.11 / 0.295±0.005 / 0.376±0.005 / 2.02±0.005 | 2.60±0.46 / 2.34±0.35 / 0.397±0.068 / 0.737±0.12 / 3.98±0.035 |

Wide lanes improved long pages. The best width varied by shape,
page size and host. Broadcast fills reduce input traffic on the
native ragged workload. The Boost composition reads prebuilt fills.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.00 | 352044 | 75336 | 33024 |
| AMD Boost | 0.76 | 273528 | 8714 | 20684 |
| Intel Mojo | 5.89 | 379096 | 82931 | 49716 |
| Intel Boost | 1.46 | 347728 | 8164 | 20812 |

Both hosts recorded 30 aligned allocations at one repetition and
30 at two in the reduced native run. Repeating the projections did
not add aligned allocation calls. Raw data is under
`profiling/F348/{amd,intel}/trial1`.
