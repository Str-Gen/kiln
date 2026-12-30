# F321–F324 · Intrusive treap

[Contract](../intrusive-treap.md) · [Boost.Intrusive controls](../references.md#intrusive-treap) · [Verification](verification.md)

## Slot identity and heap order

AVL and treap views now share a record trait, exclusive span claims,
upper-bound insertion, rotations, bound search, traversal and clearing.
The fourth hook field holds AVL height or treap subtree count. Only the
balancing policy updates it. Removal rotates the better child up,
choosing the right child on ties, before splicing out the target.
Both search and repair remain iterative even on a 12,000-record chain.

The independent model checks every link, count, heap edge, rank and
selection against a stable sort of surviving arrivals. Compiler probes
reject bound priority edits and stale cursor copies. The Boost control
agreed on 8,385 binding observations, 3,600 insertion states, 43,920
range records and 432,000 deletion states. Boost lacks the exclusive
span claim, so overlap rejection is checked separately in Mojo.

At `1dee74e` AMD checked 1,555 exports, 820 runners with 3,438 tests,
818 examples, ten package and export checks, 99 portability jobs
and 297 drivers. Intel passed each focused check with corresponding
examples and package builds. The AVL regression suite also passed.
See `profiling/blue0/dec29/w81`.

## Fixed-record timing

Use the [treap procedure](../references.md#intrusive-treap-timing-procedure)
with [intrusive_treap.mojo](../../benchmarks/intrusive_treap.mojo).
All 96 timing variants agreed across hosts for 60 operation and size
pairs. The table shows median ± MAD in ms over 21 samples for 65,536
records, Mojo then Boost. Only Mojo provides rank and selection.
Its rank traversal precedes removal and can change cache state.

| Workload | AMD | Intel |
|---|---|---|
| Insert sorted | 2.58±0.0051 / 0.852±0.0043 | 5.9±0.057 / 2.51±0.018 |
| Insert shuffled | 10.2±0.016 / 6.51±0.011 | 21.3±0.11 / 12.4±0.071 |
| Insert duplicates | 11.2±0.013 / 7.1±0.0069 | 22.4±0.14 / 14.1±0.089 |
| Ranges, unique | 6.29±0.0034 / 2.56±0.013 | 13.4±0.021 / 6.5±0.016 |
| Ranges, duplicates | 1.68±0.0023 / 0.902±0.0045 | 3.91±0.012 / 2.31±0.0039 |
| Unlink unique | 0.912±0.0014 / 0.41±0.0015 | 1.98±0.0066 / 0.932±0.0052 |
| Unlink duplicates | 3.86±0.0033 / 1.03±0.0039 | 8.76±0.047 / 2.63±0.008 |
| Rank and selection | 11.7±0.014 | 24.9±0.078 |

Boost had lower medians for all shared stages shown. The native
implementation maintains a subtree count, supports checked slot
access and uses indices over borrowed spans. These differences
preclude attributing the gap to any one of them. The workload uses
a fixed priority generator and does not establish a height guarantee.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.68 | 320028 | 54980 | 15616 |
| AMD Boost | 0.54 | 180436 | 7771 | 12032 |
| Intel Mojo | 5.12 | 335580 | 55820 | 23644 |
| Intel Boost | 0.58 | 205932 | 7626 | 13788 |

Both hosts counted 24 aligned allocation calls for each repetition
setting, consistent with the record and permutation lists for 12
cases and no allocation during tree edits. Raw runs are under
`profiling/F324/{amd,intel}/trial1`.
