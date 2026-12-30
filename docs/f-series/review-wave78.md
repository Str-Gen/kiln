# F309–F312 · Borrowed groups

[Contract](../span-groups.md) · [Boost.Range controls](../references.md#grouping-borrowed-ranges) · [Verification](verification.md)

## Lifetimes and order

A window or chunk computes its start from the row index. Neighbor
pairs keep one span and two offsets so both cells can be borrowed
without duplicating a mutable origin. Flattening distinguishes a
list's interior from a span's data origin. The two iterator types
agree on order and skip empty rows. The compiler rejected the four
attempts to outlive storage. Native tests include move-only cells,
tail handling, repeated traversal and shifted stdlib zip.

Boost comparisons agreed on all 21,845 windows, 8,738 chunk cases,
3,598 neighbor cases and 1,024 ragged inputs. At `09d4695` AMD
checked 1,536 exports, 808 runners with 3,390 passing tests, 806
examples, ten package and export checks, 94 portability jobs and
294 benchmark drivers. Focused Intel checks passed on all four
changes, including packaged examples. See `profiling/blue0/dec29/w78`.

## Traversal costs

Use the [group procedure](../references.md#borrowed-group-timing-procedure)
with [span_groups.mojo](../../benchmarks/span_groups.mojo).
All 60 timing variants agreed across hosts for 20 operation and
length pairs. Each cell shows median ± MAD in µs over 21 samples
for direct Mojo loops, the Mojo adapter and the Boost composition,
in that order. Each input has 65,539 cells.

| Operation | AMD | Intel |
|---|---|---|
| Windows | 42.3±0.02 / 38.7±0.03 / 30.2±0.03 | 36.3±0.26 / 32.6±0.026 / 29.9±3.3 |
| Chunks | 21.2±0.0067 / 14.7±0.0067 / 12.1±0.0067 | 16.9±0.028 / 15±0.18 / 21.6±2.5 |
| Pairs | 24.2±0.0067 / 24.2±0.0097 / 3.8±0.0033 | 25.8±0.0037 / 25.8±0.0033 / 14.5±1.2 |
| Flatten | 12.2±0.0033 / 124±0.3 / 20.7±0.0067 | 12.9±0.0047 / 132±2.7 / 17.3±1.2 |

Windows and chunks reduced the measured time relative to the direct
loops on these large inputs. Pair sums tracked the direct loop. The
five-row flatten cursor took about ten times as long as a nested
loop on both hosts. That workload spends most of its time inside
three long rows. Prefer a nested traversal for contiguous reductions
where a single iterator is unnecessary. The comparison does not
establish an advantage for the adapters on other length distributions.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.63 | 333092 | 54417 | 12032 |
| AMD Boost | 0.80 | 282888 | 10402 | 12032 |
| Intel Mojo | 4.92 | 346472 | 55273 | 17256 |
| Intel Boost | 1.58 | 356964 | 8142 | 13788 |

Both hosts counted 40 aligned allocation calls at one and two
repetitions, consistent with no additional allocations for the
second traversal. Raw runs are under `profiling/F312/{amd,intel}/trial1`.
