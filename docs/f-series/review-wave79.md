# F313–F316 · Property XML

[Contract](../property-xml.md) · [Boost.PropertyTree controls](../references.md#xml-property-trees) · [Verification](verification.md)

## Round trips and boundaries

Decoding consumes one complete reference or reports its original
offset. The scanner preserves borrowed spans. The reader releases
them as it builds owned names and content. Both tree paths use
explicit stacks. The writer validates the tree shape and checks the
byte limit before returning a document. The shared escaping kernel
also backs the GraphML writer.

Tests cover scalar and six wider specializations, unaligned tails,
mixed content, CDATA coalescing, line normalization, a 12,000-level
tree, budget failures and malformed fragments. Names are compared
literally. DTDs and external entity expansion are outside the subset.
Boost controls agreed on 6,859 decoding cases and 4,096 cases each
for token observations, ordered tree contents and serialized bytes
on the common subset.

At `1835a1f` AMD checked 1,543 exports, 812 runners with 3,406 passing
tests, 810 examples, ten package and export checks, 95 portability jobs
and 295 drivers. Focused Intel checks passed on all four changes
including package builds and examples. See `profiling/blue0/dec29/w79`.

## Cost of scanning and materialization

Use the [XML procedure](../references.md#property-xml-timing-procedure)
with [property_xml.mojo](../../benchmarks/property_xml.mojo). All 100
timing variants agreed on 28 operation and size checksums across hosts.
For n = 4,099, each row reports median ± MAD in µs over 21 samples
for widths 1, 16 and 64 followed by Boost where comparable. Its full
reader and writer include stream setup.

| Workload | AMD | Intel |
|---|---|---|
| One entity | 5.01±0.0037 / 0.661±0.0033 / 0.284±0.003 | 5.18±0.12 / 0.648±0.002 / 0.42±0.002 |
| Dense entities | 35±0.02 / 33.7±0.39 / 35.7±0.15 | 31.3±0.057 / 30±0.055 / 31.1±0.15 |
| Short tags, lexer | 215±0.28 / 213±1.1 / 216±1.1 | 287±1.7 / 277±1.3 / 277±1.4 |
| Short tags, read | 835±1.3 / 841±4.6 / 861±1.7 / 2.52e+03±8.9 | 1.07e+03±7.1 / 1.07e+03±3.2 / 1.07e+03±3.5 / 2.56e+03±20 |
| Short tags, write | 327±0.76 / 329±8.5 / 306±2.1 / 539±3.5 | 317±2.9 / 283±0.9 / 287±1.6 / 619±4.7 |
| Long text, read | 7.1±0.01 / 1.17±0.011 / 0.721±0.01 / 7.06±0.075 | 7.93±0.024 / 1.16±0.019 / 0.926±0.008 / 7.32±0.11 |
| Long text, write | 41.3±0.029 / 1.08±0.005 / 0.566±0.005 / 5.96±0.02 | 42.3±0.44 / 1.05±0.0075 / 0.697±0.0075 / 5.07±0.034 |

One long field gives the vector scan room to skip runs of ordinary
text. Width 64 reduced median decode time from 5.01 to 0.284 µs on
AMD and 5.18 to 0.420 µs on Intel. With a reference every six bytes
the advantage disappeared. For thousands of short tags, compare
whole read and write costs separately from token inspection.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 5.55 | 379484 | 242009 | 23552 |
| AMD Boost | 1.54 | 291308 | 102570 | 14912 |
| Intel Mojo | 10.73 | 403580 | 241025 | 29988 |
| Intel Boost | 3.51 | 341660 | 104555 | 15328 |

The reduced allocation workloads counted 843 and 1,203 aligned
calls at one and two repetitions on both hosts. See raw results in
`profiling/F316/{amd,intel}/trial1`.
