# F381–F384 · Property tree child order and copies

[Contract](../property-tree.md#f381--reverse-the-children-of-one-node) · [Controls](../references.md#property-tree-sibling-edits) · [Verification](verification.md)

## Order and identity

Only sibling IDs move during reversal and sorting. Name sorting
is stable, so every name keeps its first child. Reversal and
projected sorting can change that child and rebuild the lookup.
A fallible projection finishes before the first move. Erasure
visits each doomed descendant once. A detached copy builds its
own handles with parent links in the new tree. Explicit work
stacks handle depth 30,000 in native checks.

The Boost.PropertyTree controls agreed on 3,920 reversals, 15,680
erasures and 3,920 copies. For the 7,840 sorts the primary order
and permutation always agreed. Boost reordered ties in 3,892
name sorts and 640 projected sorts. Comparing positions as the
last key in Boost made all 7,840 orders identical. Native checks
require stability even for equal names with different values.

AMD at `1f533ab` passed 1,603 exports, 880 runners with 3,635
cases, 878 examples, ten package and export checks, 130 portability
jobs and 312 optimized driver builds. Intel passed the focused
tests, examples, builds and package clients.

## Measured edits

The [procedure](../references.md#property-edit-timing-procedure)
uses independent copies for each edit. All 96 variants agreed on
checksums. Median ± MAD below in µs for 4,099 direct children,
21 samples per cell. Modes 10–13 include the 64-byte prefix.

| Mode and size | AMD Mojo / Boost | Intel Mojo / Boost |
|---|---:|---:|
| 0 4099 | 32.8±0.05 / 5.47±0.09 | 34.4±0.48 / 5.38±0.14 |
| 1 4099 | 251±0.57 / 188±1.7 | 249±2.9 / 246±15 |
| 2 4099 | 40.7±0.1 / 12.3±0.25 | 42.8±0.52 / 15.9±0.23 |
| 3 4099 | 249±1.2 / 767±3.1 | 332±4.4 / 1e+03±8.4 |
| 10 4099 | 53.4±0.95 / 4.61±0.15 | 66.6±0.74 / 6.05±0.15 |
| 11 4099 | 910±1.8 / 247±1.5 | 843±4 / 294±2.4 |
| 12 4099 | 61.9±0.16 / 14±0.15 | 79.7±0.57 / 18.5±1.2 |
| 13 4099 | 294±0.85 / 827±1.7 | 414±6.2 / 1.18e+03±6.5 |

Cloning including destruction (3) favored the indexed native tree
on both hosts. Reversal (0) and erasure (2) favored Boost. Long
names increased sort cost (1) particularly for the native String
comparisons. The stable secondary comparison in Boost and the
first-match index in Kiln matter when interpreting these results.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.96 | 339860 | 68722 | 17920 |
| AMD Boost | 0.91 | 253128 | 26983 | 11520 |
| Intel Mojo | 5.02 | 346016 | 68669 | 25712 |
| Intel Boost | 1.76 | 283776 | 26200 | 13792 |

The reduced native runs reported 839 and 1,485 aligned allocation
calls on each host with one and two repetitions, including setup.
Raw results are under `profiling/F384/{amd,intel}/trial1`.
