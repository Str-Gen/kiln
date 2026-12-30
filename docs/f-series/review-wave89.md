# F353–F356 · Heterogeneous tuple sequences

[Contract](../tuple-sequences.md) · [Boost.Fusion controls](../references.md#tuple-sequence-control-procedures) · [Verification](verification.md)

## Ownership and typing

A slice consumes its tuple. It uses the permutation adapter's
optional slots and destroys omitted fields when those slots die.
Joining instead borrows both owners. The pinned compiler required
explicit immutable reference arguments to keep each origin across
a generic call. The private stdlib tuple trait and type list
concatenation determine field types. Negative probes cover both
owner lifetimes, invalid positions and inverted slices.

Paired traversal runs a specialized visitor for each position.
Folding moves a single accumulator from step to step. The changing
form takes an explicit list of prefix types and checks the transition
signature. Native tests include failures after transferring a
move-only state into an owned pointer. All fields and states were
released once. Unequal arities in either direction, incorrect state
counts and incompatible returns failed compilation as expected.

The Fusion controls agreed on 655,360 slices, 393,216 joins, 262,144
ordered visitor traces and 65,536 pairs of fold results. AMD at
`203f3c2` passed 1,592 export checks, 852 test runners with 3,549
cases, 850 examples, ten package and export checks, 118 portability
jobs and 305 optimized drivers. Intel passed the focused suites,
examples, package builds and package clients. See
`profiling/blue0/dec29/w89`.

## Record scoring

All six [workloads](../references.md#tuple-sequence-timing-procedure)
agreed on the same checksum per size, across implementations and
hosts. Each cell gives Mojo then C++ median ± MAD in µs for 65,539
records over 21 samples. The direct controls use field reads.
The remaining C++ cases use Boost.Fusion.

| Operation | AMD | Intel |
|---|---|---|
| Direct | 84.9±0.06 / 48.8±0.011 | 153±12 / 120±12 |
| Middle slice | 85.1±0.069 / 49.2±0.041 | 136±11 / 106±21 |
| Joint view | 85±0.11 / 49.2±0.021 | 119±11 / 92±4.9 |
| Paired visit | 85.1±0.04 / 61.9±0.24 | 108±7 / 88.7±3.4 |
| Fixed state | 60.6±0.03 / 48.6±0.05 | 78.8±1.6 / 77.3±0.028 |
| Widening state | 60.5±0.039 / 48.6±0.051 | 78.8±1.5 / 67.4±6.3 |

AMD gave similar medians for the first four native cases. Both
native folds were faster on this input. The direct expression
groups terms differently than the sequential folds. The layouts
also differ for the joint view and paired visit. These timings
alone cannot isolate the cost of the adapters. Intel showed more
variation among the first four cases.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.34 | 312856 | 30718 | 12544 |
| AMD Boost | 0.83 | 285996 | 14772 | 12032 |
| Intel Mojo | 4.34 | 331136 | 31217 | 17264 |
| Intel Boost | 1.44 | 355420 | 13238 | 13788 |

On both hosts the reduced native run made 12 aligned allocations
at one repetition and 12 at two. Raw data is under
`profiling/F356/{amd,intel}/trial1`.
