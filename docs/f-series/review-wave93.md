# F369–F372 · Copying graphs and transporting properties

[Contract](../graph-copy.md) · [Boost.Graph controls](../references.md#graph-copies-and-property-transport) · [Verification](verification.md)

## Two directions of numbering

A permutation supplies a new ID per original vertex. A selection
supplies original IDs in their new order. The copy records both
directions, with a missing label for each omitted vertex. Prefix
sums of all original degrees identify the exact source position
of each arc, including loops and identical parallel arcs. Only
selected adjacency rows need to be traversed. A synthetic graph
checks this with 50 million arcs in an excluded row. In a reachable
copy the list of original IDs also serves as the BFS queue.

The external comparisons checked 12,288 permutations, 33,280
ordered selections, 2,048 searches and 4,096 dense and sparse
property copies. All agreed. With GCC 13.3 the three-argument
Boost copy_component failed to compile because two helpers lacked
namespace qualification. The named-parameter overload let us
supply the copiers explicitly and use the unchanged headers.

AMD passed 1,599 exports, 868 test runners with 3,596 cases, 866
examples, ten package and export checks, 125 portability jobs
and 309 optimized drivers at `7948ae0`. This also exercised the
revised bitset append loop from wave 92. Intel passed the focused
tests, examples, builds and package clients.

## Construction and gathering

The [timing procedure](../references.md#graph-copy-timing-procedure)
includes conversions needed for equivalent results. In particular
the Boost builders temporarily allocate an adjacency_list and
pack it into CSR. Kiln writes CSR directly. These are end-to-end
costs for that output format. For 65,539 vertices the median
± MAD in µs over 21 measured samples was as follows.

| Operation | AMD Mojo | AMD Boost | Intel Mojo | Intel Boost |
|---|---:|---:|---:|---:|
| Relabel | 1,090±1 | 9,420±51 | 1,510±13 | 22,300±860 |
| Induce | 568±2.6 | 2,100±65 | 645±9.5 | 4,400±330 |
| Reachable | 1,560±8.4 | 9,430±74 | 1,820±57 | 16,200±680 |
| Gather scalar | 80.7±1.1 | 106±1.4 | 119±0.94 | 385±1.3 |
| Gather width 8 | 83.2±0.78 | 106±1.4 | 113±0.61 | 385±1.3 |

The gather uses prebuilt maps. At 4,099 vertices width eight
took 3.71 µs on AMD and 3.40 µs on Intel, against scalar 3.81
and 4.52 µs. At seven vertices the Boost control took 19.8 ns
on AMD and 15.5 ns on Intel, beating the corresponding scalar
37.4 and 41.3 ns. Width one stays the default. All 60 variants
agreed on their mode and size checksums.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.57 | 316204 | 55395 | 29440 |
| AMD Boost | 1.67 | 441052 | 40862 | 44272 |
| Intel Mojo | 4.78 | 328704 | 57454 | 40304 |
| Intel Boost | 3.50 | 538228 | 42614 | 47608 |

Both hosts recorded 328 and 480 native aligned calls in the
one and two repetition probes. See `profiling/F372/{amd,intel}/trial1`
and `profiling/blue0/dec29/w93`.
