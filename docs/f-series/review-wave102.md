# F405–F408 · Live LRU changes

[Contract](../cache-edits.md) · [Controls](../references.md#live-cache-edits) · [Verification](verification.md)

Keyed removal and eviction transfer stored representatives
through the same unlink operation. Reduce count by the exact
excess. For weights, trim the shortest sufficient prefix. During
a write the temporary total excludes the new tail. Only trim
older weights to the budget minus the new charge, then add it.
This handles replacement at the UInt64 maximum and preserves
zero-weight suffixes at zero budget.

Against a Boost.MultiIndex composition the results agreed on
4,420 keyed removals, 21,450 oldest-first steps, 6,630 count
changes and 23,725 weight changes. The independent List and
Dict traces include intervening writes. The pin rejects stale
peek borrows across removal and budget changes. A named List
of move-only entries uses consuming iteration or indexed reads.
The pin requires Copyable for ordinary borrowed List iteration.

AMD at `4c44854` passed 1,613 exports, 904 runners with 3,715
cases, 902 examples, ten package and export checks, 136 portability
jobs and 318 optimized drivers. Intel passed the focused tests,
examples, builds and clients.

## Measured edits

With the [cache procedure](../references.md#cache-edit-timing-procedure)
all 60 timing variants per CPU matched checksums. Below are
median ± MAD values for Kiln / Boost in µs for 65,539 entries
and ns for seven. Each sample measures one batch per repetition.

| Mode and size | AMD | Intel |
|---|---|---|
| 0 65539 | 3.33e+03±29 / 361±4.4 | 4.08e+03±1.5e+02 / 1.15e+03±19 |
| 1 65539 | 3.61e+03±18 / 317±5.6 | 9.88e+03±3.6e+02 / 1.02e+03±24 |
| 2 65539 | 1.73e+03±6.3 / 165±1.2 | 4.84e+03±1.3e+02 / 563±10 |
| 3 65539 | 1.54e+03±37 / 353±1.2 | 4.26e+03±2.3e+02 / 1.16e+03±9.1 |
| 4 65539 | 3.21e+03±32 / 704±3.2 | 8.87e+03±3.1e+02 / 1.33e+03±14 |
| 5 65539 | 0.131±0.1 / 0.02±0 | 0.186±0.015 / 0.025±0.001 |
| 2 7 | 202±4.3 / 32.4±0.27 | 234±10 / 54.7±0.35 |

Boost was faster on all large removal batches. The native
implementation reuses OrderedIndex. Each removal unlinks a
sequence node, probes a separate hash directory, releases a
stable-handle owner and recycles a slot. The Boost composition
erases directly through an iterator and stores each entry as
one indexed node. The timing includes returning victims and
does not identify the cost of each part. Mode 5 changes a limit
without evictions and is sensitive to clock overhead and noise.
The reduced process profiles counted 1,828 and 3,656 aligned
calls on each host, including construction.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.74 | 329080 | 63735 | 45420 |
| AMD Boost | 1.07 | 257032 | 63357 | 12032 |
| Intel Mojo | 4.98 | 339780 | 64986 | 54184 |
| Intel Boost | 1.96 | 288028 | 36010 | 13792 |
