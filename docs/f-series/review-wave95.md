# F377–F380 · Projected pointer sets

[Contract](../pointer-hash.md#f377--index-an-owner-by-a-projected-key) · [Boost controls](../references.md#projected-pointer-sets) · [Verification](verification.md)

## Ownership

A stored projection indexes one allocated object. Reads are
immutable to keep the key stable. Extraction returns the original
owner, optionally with its stored key. A transfer with the same
projection reuses the key. A different projection needs one
borrow of the resident object to compute a new key. In either
case preparation of the destination slot precedes release of the
source owner. A conflict therefore leaves both objects in place.
Bulk transfer requires a common projection so the winner never
depends on unspecified source iteration order.

The pin checks the equality of associated types at instantiation.
We used distinct transfer overloads with a type constraint on
the second and rebind for the equal object types. A generic model
helper in the test discovery tuple failed during compile-time
evaluation even though the three individual tests passed. Moving
the helper to the shared test model restored discovery. See
`profiling/blue0/dec29/380-{refinement,subsets,green3,green6}.log`.

Direct checks against Boost passed 16,384 consuming insertions,
11,264 extractions, 28,672 transfer and merge cases and 5,110
changes of projection. All 16,384 duplicate recovery traces agreed
with a find before insertion in Boost. Native tests include
immovable objects and exact address and lifetime checks. Compile
probes reject mutable access, stale references, self transfer
and merging different projections.

AMD at `49d911c` passed 1,603 exports, 876 test runners with 3,623
cases, 874 examples, ten package and export checks, 130 portability
jobs and 311 optimized drivers. Intel passed the focused tests,
examples, builds and package clients.

## Query and transfer costs

The [timing procedure](../references.md#projected-pointer-set-timing-procedure)
keeps the ID set live through queries and transfer cycles. The
first three process pairs had large Intel variation. We repeated
both hosts with ten alternating pairs, discarded the first and
kept 63 samples per cell. All 96 variants agreed on checksums
by size and operation. Results below show median ± MAD in µs for
65,539 objects.

| Host and operation | Scalar | Width 8 | Width 16 | Boost |
|---|---:|---:|---:|---:|
| AMD construct | 2,150±21 | 2,130±6.6 | 2,140±4.8 | 4,250±21 |
| AMD hit and miss | 901±24 | 688±15 | 693±14 | 622±2.3 |
| AMD merge there and back | 544±2.8 | 1,800±4.7 | 1,800±10 | 1,950±23 |
| AMD change projection | 428±2.6 | 1,450±4.3 | 1,450±5.5 | 1,280±4.2 |
| Intel construct | 3,410±110 | 2,760±61 | 5,830±290 | 7,370±330 |
| Intel hit and miss | 944±55 | 668±61 | 1,160±280 | 1,570±59 |
| Intel merge there and back | 839±5.9 | 2,090±42 | 4,550±74 | 3,280±250 |
| Intel change projection | 589±3.1 | 1,870±69 | 3,490±230 | 3,400±140 |

Intel lookup at width 16 remained variable. Width eight improved
large lookups over scalar on both CPUs. With 65 objects scalar
lookup took 172 ns on AMD and 201 ns on Intel, versus 286 and
377 ns at width eight. Both transfer workloads favored the scalar
default. The native driver exercised all five probe widths,
including 32 and 64, in one binary.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.38 | 326552 | 116757 | 47872 |
| AMD Boost | 1.17 | 297768 | 39246 | 14136 |
| Intel Mojo | 6.71 | 331496 | 118340 | 52092 |
| Intel Boost | 2.53 | 378252 | 40790 | 13876 |

Both hosts recorded 900 and 1,332 aligned calls in the reduced
native runs with one and two repetitions. See
`profiling/F380/{amd,intel}/trial1`, including `recheck`, and
`profiling/blue0/dec29/w95`.
