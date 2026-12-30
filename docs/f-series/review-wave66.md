# F261–F264 · Composite keys and checked edits

[Contracts](../index-edits.md) · [Boost fixtures](../references.md#boostmultiindex-composite-lookups-and-edits) · [Verification](verification.md)

## Checking both views after every edit

The pinned Tuple already implements lexicographic keys. These
operations reuse MultiIndex and its insertion tickets. Compare
exact groups and shorter prefixes after 540 edits. Boost agreed
on 23,220 whole-key and 22,680 prefix observations. Independent
tests rebuild the primary Dict and sort secondary tuples. A
counted heterogeneous key checks comparisons and field copies.
The explicit arity guard prevents Mojo 1.3.0 from lowering an
invalid tuple subscript. A length probe and a separate type
probe exercise both compile-time diagnostics.

For copied edits, an abort discards the candidate. A live edit
runs undo on a conflict or thrown error. If undo loses either key,
only that row may be removed. Tests check both failures through
shrinks and hash collisions, including the destruction of a
move-only payload. Boost agreed on all 1,024 copied edits and
1,024 live edits in the matching subsets. The [contract](../index-edits.md#f264--modify-in-place-with-rollback)
spells out the caller's responsibility for restoring non-key fields.

At `8a80349` AMD passed 1,474 unique exports, 760 runners
(3,222 tests), 758 examples, ten package and export checks, 66
portability jobs and 281 optimized drivers. Intel passed the four
focused pairs and both multi-index and bulk-replacement regressions,
including build and packaged examples. See `profiling/blue0/dec29/w66/`.

## Costs of the two update paths

Use the [driver](../../benchmarks/index_edits.mojo) and the
[timing procedure](../references.md#index-edit-timing-procedure).
All checksums and repetition counts matched. Median ± MAD over
21 samples at 65,539 rows, in microseconds per build or traversal,
with the same numeric tuple keys and different internal layouts.

| Work | AMD Kiln / Boost | Intel Kiln / Boost |
|---|---:|---:|
| Build and drop | 10,600±62 / 5,570±14 | 12,500±410 / 5,660±53 |
| One-field group | 132±1.9 / 46.8±5.7 | 204±20 / 51±1.2 |
| Two-field group | 17.9±0.49 / 11.5±0.12 | 18.5±0.04 / 18±0.78 |
| Complete group | 7.27±0.06 / 5.65±0.10 | 9.21±0.02 / 6.93±0.05 |

At seven rows the one-field group took 4.77±0.002 / 3.20±0.004
ns on AMD and 8.60±1.7 / 6.58±0.26 ns on Intel. The table below
uses nanoseconds per edit sequence at 65,539 rows.

| Work | AMD Kiln copy / live, Boost copy / live | Intel Kiln copy / live, Boost copy / live |
|---|---:|---:|
| Change both keys and restore | 189±0.20 / 197±0.37, 82.9±0.47 / 82.7±0.21 | 207±2.2 / 217±5.8, 94.2±0.16 / 93.3±0.25 |
| Reject one conflict | 20.5±0.08 / 32.9±0.34, 5.89±0.03 / 13.4±0.01 | 39.4±0.51 / 46.4±0.89, 7.80±0.09 / 12.8±0.04 |
| Change payload and restore | 55.5±0.55 / 55.4±0.65, 14.5±0.01 / 16.6±0.02 | 64.4±1.3 / 66.1±1.0, 11.9±0.03 / 19.9±0.25 |

With these two-integer payloads copying is inexpensive. In-place
rollback on a conflict has to recheck the restored keys. Its main
advantage is support for move-only or expensive-to-copy values.
Results include point reads after each attempt. Hash functions,
allocation policies and physical storage differ. Boost was faster
at these sizes, with a much smaller process footprint.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.00 / 1.34 | 75,930 / 80,853 | 69,448 / 15,576 |
| Intel | 5.82 / 2.95 | 76,657 / 91,817 | 74,472 / 15,932 |

One and two repetitions of the reduced driver gave 758 and 1,137
aligned allocation requests respectively on both hosts. This
includes construction and teardown. See `profiling/F264/{amd,intel}/trial1/`.
