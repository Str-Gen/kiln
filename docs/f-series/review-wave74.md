# F293–F296 · Typed tuple calls

[Contracts](../tuple-calls.md) · [Boost fixtures](../references.md#boosthof-and-fusion-tuple-calls) · [Verification](verification.md)

## Types and transfer

Mojo 1.3.0 can forward borrowed argument packs. It cannot splat
a Tuple directly or concatenate an owned variadic pack. The
adapter instead prepends missing fields to a borrowed suffix.
At full length the type at every position is checked before
refining the call signature. This handles nullary calls and
prefixes of any length. The permutation takes ownership
independently, using a compile-time map from each destination
position to its field type. Invalid orders fail before use.

Four 65,536-row traces matched Boost.HOF and Boost.Fusion on
results and retained values. For partial application the C++
control uses a reference to a unique owner. Native tests verify
the stronger owning prefix contract. Tests also cover raising
and capturing callables, nullary and 12-field input, move-only
callback state and exact destructor counts. Seven probes reject
invalid prefixes, consuming signatures and bad permutations.

At `736c0dd` AMD passed 1,521 exports, 792 runners (3,332 tests),
790 examples, ten package and export checks, 87 portability jobs
and 289 optimized drivers. See `profiling/blue0/dec29/w74/`.
Intel passed the four focused pairs, two earlier pairs, build
and packaged examples.

## Calling cost

Run the [driver](../../benchmarks/tuple_calls.mojo) under the
[tuple procedure](../references.md#tuple-call-timing-procedure).
Each row's score contributes to an ordered rolling checksum.
All 40 cases agreed. These scalar measurements use four fields,
including a 32-bit value held by a unique owner in the last
two modes. Times are median ± MAD in microseconds per batch
of 65,539 records over 21 samples.

| Operation | AMD Mojo | AMD Boost | Intel Mojo | Intel Boost |
|---|---:|---:|---:|---:|
| Direct | 84.8±0.14 | 48.4±0.02 | 90.2±0.008 | 61.1±4.6 |
| Unpack | 84.9±0.17 | 48.6±0.051 | 90.2±0.009 | 59.7±6 |
| Permute then unpack | 72.7±0.01 | 48.6±0.11 | 77.3±0.012 | 51.7±0.12 |
| Reuse bound prefix | 72.6±0.049 | 60.5±0.071 | 77.3±0.029 | 51.5±0.018 |
| Fused | 84.7±0.051 | 48.5±0.1 | 90.2±0.005 | 51.5±0.013 |
| Bind per row | 84.7±0.02 | 48.6±0.09 | 90.2±0.003 | 51.5±0.012 |
| Create owner and call | 893±22 | 341±2.3 | 753±5.5 | 261±0.43 |
| Borrow prepared owner | 100±1.1 | 51.8±0.51 | 103±0.021 | 58.6±0.35 |

The direct, unpacked and fused Mojo loops have very similar
medians for the large input. For 17 records, direct and unpack
took 14.6 and 14.6 ns on AMD, 28.5 and 33.5 ns on Intel, with
4.4 and 6.2 ns MAD on Intel. The C++ loops are faster for
the large batches here. The compilers can eliminate temporary
argument objects, and layout and loop optimization can outweigh
the actual call cost. No general speedup follows from permuting.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.38 | 309944 | 33418 | 14336 |
| AMD Boost | 0.83 | 265800 | 20977 | 12032 |
| Intel Mojo | 4.43 | 337892 | 34093 | 21380 |
| Intel Boost | 1.19 | 320008 | 19352 | 13792 |

On both hosts the reduced workload made 577 aligned allocation
requests, 852 when doubling all modes and 577 when doubling
only the modes without fresh owner creation. The difference
matches the 275 newly owned fields. See
`profiling/F296/{amd,intel}/trial1`.
