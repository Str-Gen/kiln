# F273–F276 · Reading and writing INFO

[Contracts](../property-info.md) · [Boost fixtures](../references.md#boostpropertytree-info) · [Verification](verification.md)

## Order, ownership and escaping

Boost agreed on 1,025 token pairs, the ordered contents of
1,024 trees, all 16,384 ordered ASCII pairs and 25,600 serialized
lines. These comparisons passed before and after the grouped
scan change. Boost's writer can emit a directive-like key or a
value mistaken for a continuation. Its reader rejected both
fixtures. Kiln adds quotes in these cases. Native tests also
cover malformed offsets, a deep chain, 4,098 joined fragments,
a borrowed token's lifetime and a 625-pair round trip.

At `4f71a9e`, AMD passed 1,497 unique exports, 772 runners
(3,263 tests), 770 examples, ten package and export checks,
72 portability jobs and 284 benchmark builds. At `db95eb1`
the package and portability checks passed again, including
the new adjacent-delimiter test. Intel passed the four focused
pairs, build and packaged examples on both revisions. See
`profiling/blue0/dec29/{w69,w69opt}/`.

## Reusing delimiter positions

The original scan discarded the remaining positions in a group
at its first hit. On densely escaped data the next load could
overlap almost all of the preceding load. Retaining a mask of
pending positions avoids that work. The decoder now reserves
space for a first escaped fragment once and copies protected
quotes, apostrophes and backslashes directly.

Run the [driver](../../benchmarks/property_info.mojo) following
the [timing procedure](../references.md#info-timing-procedure).
The initial Intel runs varied between processes, so the table
uses a longer paired run on each host. Alternate old and new
binary order for ten rounds with Boost once per round, discard
round one and retain seven samples per process. Checksums and
repetition counts agreed. Values are median ± MAD across 63
samples in microseconds at 4,099 entries.

| Host and work | Original width 32 | Revised scalar | Revised width 32 | Boost |
|---|---:|---:|---:|---:|
| AMD read short | 194±1.4 | 200±1.6 | 199±1.7 | 855±3.1 |
| AMD write short | 105±1.1 | 104±0.8 | 122±1.2 | 278±1.7 |
| AMD read sparse | 565±3.5 | 947±14 | 424±1.9 | 3,030±67 |
| AMD write sparse | 310±1.0 | 1,380±93 | 298±1.3 | 3,580±13 |
| AMD read dense | 3,370±19 | 2,490±12 | 2,210±9.8 | 2,350±34 |
| AMD write dense | 1,690±12 | 1,820±32 | 1,490±10 | 2,540±15 |
| Intel read short | 228±1.6 | 237±4.4 | 240±4.2 | 2,100±14 |
| Intel write short | 97.7±0.5 | 96.8±3.0 | 101±2.2 | 422±2.1 |
| Intel read sparse | 596±13 | 1,160±28 | 462±7.1 | 4,850±34 |
| Intel write sparse | 310±9.8 | 1,210±11 | 288±2.9 | 4,430±9.0 |
| Intel read dense | 7,380±95 | 4,970±270 | 4,550±46 | 4,390±41 |
| Intel write dense | 3,390±22 | 3,600±230 | 3,000±21 | 2,560±17 |

Both CPUs improved on long escaped fields. Short values provide
little work to amortize grouping. The revised width-32 writer
cost more on short AMD values. Keep scalar as the default. On
Intel the dense width-32 read varied from 2.07 to 4.55 ms across
the two shorter paired runs and this one. Between-process CPU
frequency readings varied from 1.24 to 1.96 GHz. The reported
MAD describes this run only. Small differences and the ranking
against Boost on that host are sensitive to run conditions.

| Host | Revised build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.77 / 1.51 | 129,920 / 109,530 | 26,880 / 12,564 |
| Intel | 7.38 / 3.63 | 129,408 / 108,482 | 32,176 / 13,712 |

The reduced one- and two-repetition workloads went from
5,581 and 8,345 aligned allocations to 2,701 and 4,025 on each
CPU. See `profiling/F276/{amd,intel}/{trial1,trial2}/` and their
`long1` directories. The two shorter Intel comparisons are
`paired1` and `paired2`.
