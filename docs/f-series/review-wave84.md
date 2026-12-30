# F333–F336 · Graphviz DOT input

[Contract](../read-graphviz.md) · [Boost.Graph controls](../references.md#graphviz-input) · [Verification](verification.md)

## Reading named graphs

The lexer scans borrowed input and emits owned tokens. The parser
uses an explicit stack and restores attribute values through a log
of changes. A node takes its defaults when it first appears. Later
mentions can update explicit attributes without resetting the rest.
The reader flattens nested lexical scopes. The original subset
omits ports, HTML labels, subgraph membership and subgraph
endpoints. [Wave 107](review-wave107.md) adds opt-in port support.

Boost agreed on 4,096 token sequences, 4,096 nested default traces,
4,374 chains and 8,192 ordinary graphs. Strict graphs have separate
fixtures. Following the DOT rules, a repeated connection updates
explicit attributes and an undirected pair can be named either way.
Boost's reader can discard the updates, treat a reversed pair as
new and drop loops. Native checks include writer round trips and
16,000 levels of nesting.

AMD at `2dccc65` passed 1,570 export checks, 832 test runners with
3,482 cases, 830 examples, ten package and export checks, 104
portability jobs and 300 optimized drivers. Intel passed the focused
suites, examples, package builds and package clients. See
`profiling/blue0/dec29/w84`.

## Token and document costs

The [procedure](../references.md#graphviz-input-timing-procedure)
gave matching checksums in all 80 variants over 16 workload and
size pairs. Values below are median ± MAD in µs over 21 samples
at n = 4,099. Each cell gives widths 1, 16, 32, 64 then Boost.

| Workload | AMD | Intel |
|---|---|---|
| Sparse escapes | 2.20±0.005 / 1.46±0.005 / 1.37±0.010 / 1.36±0.005 / 70.9±0.63 | 2.51±0.041 / 1.48±0.009 / 1.40±0.015 / 1.40±0.009 / 171±20 |
| Dense escapes | 6.85±0.045 / 6.67±0.040 / 6.33±0.030 / 6.37±0.025 / 110±2.2 | 6.35±0.041 / 5.63±0.090 / 6.08±0.061 / 6.10±0.033 / 185±0.99 |
| Unlabeled cycle | 750±4.2 / 799±19 / 771±2.5 / 774±4.9 / 6830±8.4 | 856±7.1 / 846±6.3 / 845±3.5 / 845±5.4 / 13200±310 |
| Labeled cycle | 1790±14 / 1620±13 / 1570±4.4 / 1580±5 / 21100±40 | 1980±16 / 1760±44 / 1770±8.6 / 1700±6.9 / 45900±1600 |

Wider scans helped on long, lightly escaped values. For short numeric
names the complete reader saw little change or a small regression.
Boost uses a regex tokenizer and supports a larger language. Its
startup costs are especially visible on small tokens.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 4.48 | 371708 | 263888 | 20480 |
| AMD Boost | 4.36 | 606456 | 271753 | 12032 |
| Intel Mojo | 8.99 | 384964 | 261311 | 28132 |
| Intel Boost | 10.68 | 630984 | 276585 | 13792 |

Both hosts recorded 408 and 804 aligned allocations for one and two
repetitions of the reduced native run. Raw data is under
`profiling/F336/{amd,intel}/trial1`.
