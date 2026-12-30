# F317–F320 · GraphML input

[Contract](../read-graphml.md) · [Boost.Graph controls](../references.md#reading-graphml) · [Verification](verification.md)

## Resolution, storage and scope

The reader indexes key and node declarations before resolving edge
endpoints. It keeps declared vertex order and repeated edges even
when edges precede all nodes. Missing references are errors. An
explicit property overrides a shared typed default for its scope.
A 2,048-key, 2,048-vertex default-only test stores zero explicit
values. The native suite exercises every supported scan width,
writer round trips, reordered declarations, invalid types, missing
nodes and admission limits.

The supported input is one flat graph. Namespaces are not resolved
and decimal conversion to Float32 goes through Float64, so double
rounding is possible. The Boost.Graph comparison uses reader callbacks
on the common subset. All 1,170 key, 1,028 vertex, 13,122 topology and
2,048 complete document observations agreed.

At `4a9dfa7` AMD checked 1,553 exports, 816 runners with 3,420 tests,
814 examples, ten package and export checks, 96 portability jobs and
296 drivers. The additional F281–F320 check passed 82 package and
export jobs and 312 portability jobs at this revision. Intel passed
each focused suite including builds and packaged examples. See
`profiling/blue0/dec29/w80` and `w80all`.

## Full read and indexing costs

Use the [reader procedure](../references.md#graphml-input-timing-procedure)
with [read_graphml.mojo](../../benchmarks/read_graphml.mojo).
All 60 timing variants agreed across hosts for 24 operation and
size pairs. These are median ± MAD in ms over 21 samples at 2,049
vertices and 2,049 edges. Each cell gives widths 1, 16 and 64 followed
by Boost. The latter constructs a string stream and records events.
Mojo retains declarations and bidirectional name lookup. The result
representations and allocation costs therefore differ.

| Document | AMD | Intel |
|---|---|---|
| Topology only | 1.08±0.002 / 1.08±0.0027 / 1.07±0.0035 / 1.14±0.0047 | 2.83±0.023 / 2.81±0.011 / 2.81±0.021 / 2.82±0.023 |
| Short fields | 1.4±0.0042 / 1.41±0.0023 / 1.4±0.0054 / 1.32±0.018 | 3.79±0.026 / 3.81±0.02 / 3.77±0.03 / 3.24±0.039 |
| Padded fields | 1.74±0.0085 / 1.53±0.0023 / 1.54±0.0023 / 1.52±0.0034 | 4.6±0.027 / 4.11±0.015 / 4.15±0.025 / 3.75±0.028 |

The padded input saw smaller medians at width 16 on both hosts.
There was little change for short fields or topology alone. On the
padded document, building the key and topology indices on a prepared
XML tree took 0.209±0.0009 ms on AMD and 0.571±0.0096 ms on Intel.
This narrower stage excludes XML parsing and property conversion.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 5.34 | 408688 | 218443 | 28416 |
| AMD Boost | 2.02 | 375908 | 105483 | 12032 |
| Intel Mojo | 10.74 | 418252 | 218934 | 34352 |
| Intel Boost | 4.42 | 455084 | 107658 | 13792 |

The reduced workloads recorded 4,654 and 6,635 aligned calls at one
and two repetitions on both hosts. Raw data is under
`profiling/F320/{amd,intel}/trial1`.
