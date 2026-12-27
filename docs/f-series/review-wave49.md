# F193–F196 · Fields and quoting

[API](../text-fields.md) · [Panel](../references.md#boostnowide-and-boostalgorithm-fields) · [Driver](../../benchmarks/text_fields.mojo)

Quotation writes the runs between ASCII markers directly. Every
substring starts and ends at a UTF-8 boundary. The reader copies
one run per escape plus a final run. Writer scratch is O(width),
reader scratch O(1) beyond the output. The pinned string writer
handles storage and the native full-field formatter checks the
writer independently.

For short patterns, compare up to eight shifted vectors to identify
complete matches in parallel. Every surviving lane represents a
valid start. After a match, shrink the active range by its full
length in scan order. For longer patterns, reuse KMP, reversing the
needle when searching from the right and resetting the matched
length to zero at each full match. Only a zero matched length allows
skipping directly to a possible first byte. Work is O(1+n+m) for
n bytes and a pattern of length m, scratch O(m+width). Computing
the reverse skip count as −(index+1) covers the smallest signed Int.

Join records accepted indices once and uses the ordinary checked
join-size calculation. Work is O(1+fields+output bytes) plus calls,
with one index per accepted field. The initial reverse-search test
exposed a confusion between an absolute lane offset and the number
of bytes scanned. The regression uses competing overlapping matches.

All 1,607,320 fields matched both Boost and an independent model.
Native tests also cover invalid byte boundaries, truncated fields,
source aliasing and exact predicate order. Two invalid widths were
rejected at compile time.

## Timing

Median nanoseconds for 4,096 input bytes on AMD Threadripper PRO
9955WX, CPU 3. Three runs with two warmups and seven measured batches
gave 2,940 stable checksums over five lengths and both native builds.

| Operation | Boost | Width 1 | Width 8 | Width 16 | Width 32 | Width 64 |
|---|---:|---:|---:|---:|---:|---:|
| Write | 13496 | 3195 | 1918 | 1915 | 1843 | 1795 |
| Extract | 15987 | 2501 | — | — | — | — |
| Erase | 2211 | 3576 | 426 | 310 | 276 | 360 |
| Join | 1908 | 1645 | — | — | — | — |

The reference path cases include standard stream and path construction.
A short-pattern pass reduced width-32 erasure from 3,588 to 276 ns.
Boost led scalar erasure. This case selected a reverse occurrence
of a three-byte literal, which favors simultaneous candidates.
