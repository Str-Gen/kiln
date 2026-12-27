# F069–F072 · Ordered configuration

[API](../property-tree.md) · [Comparison](../references.md#property-tree-panels) · [Driver](../../benchmarks/property_tree.mojo)

## Correctness

The tree uses the existing generational arena. Sibling order belongs to
a list. An auxiliary first-name dictionary on long lists follows the
hashing model of CLRS, fourth edition, chapter 11. The native tests
compare a separate list model over 1,200 edits, cross the 32-sibling
index boundary, invalidate a whole subtree and check copies, moves
and foreign keys. A 20,000-edge copy and a 12,001-part path exercise
explicit traversal. The INI reader uses `Dict` iteration order.
Path tests exercise the standard library's literal separator splitting.

INI round trips cover empty sections, globals, ordering, malformed
keys, duplicates, nesting and limits. JSON tests check 6,000 open
arrays, empty names, duplicate keys, number lexemes, control bytes,
Unicode, every escape width and truncated output budgets. The ordinary
JSON serializer shares the single-byte escape routine and its original
tests ran again.

All 1,332,648 bytes agreed with Boost on the 97 matched input sizes.
The formats have different expressive limits. Kiln retains empty INI
sections and distinguishes an empty array, empty object and empty
string with explicit hints. It also writes an explicit text root.
The comparison covers only shapes where both representations agree.
Path selection is deterministic in Kiln even for repeated parents.

## AMD measurements

Mojo 1.3.0 (`421b1046`), default optimized build, and g++ 13.3,
C++20 `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG` ran on one
logical CPU of a Threadripper PRO 9955WX. Each process warmed twice,
then collected seven samples of `max(2,512//n)` calls. All 2,205
checksums were stable across three processes and matched for shared
work. Median ± median absolute deviation in ns per call at n=509
follow. The original implementation searched sibling lists linearly.

| Operation | Original | Indexed | Boost |
|---|---:|---:|---:|
| Build | 60,126 ± 155 | 75,274 ± 346 | 134,683 ± 546 |
| Copy | 31,618 ± 100 | 53,530 ± 310 | 97,873 ± 1,302 |
| Resolve all 509 paths | 168,214 ± 1,693 | 6,494 ± 5 | 39,084 ± 336 |
| Parse INI | 161,638 ± 1,768 | 188,490 ± 1,482 | 280,032 ± 926 |
| Write INI | 108,614 ± 215 | 109,926 ± 566 | 39,480 ± 100 |
| Parse and project JSON | 176,100 ± 2,604 | 223,667 ± 2,558 | 389,618 ± 1,367 |
| Write JSON | 27,902 ± 100 | 30,085 ± 330 | 89,034 ± 651 |
| Project parsed JSON | 37,346 ± 176 | 53,701 ± 336 | — |

The index trades construction, copies and memory for repeated lookups.
At seven sections the lookup medians were 77 and 78 ns. At 67 they
were 3,580 and 814 ns. INI writing still costs more than Boost here.

Escaping an 8,144-byte plain string took 9,660 ± 100 ns scalar and
596 ± 5 ns at width 64. One LF every 16 bytes changed those numbers
to 8,764 ± 176 and 3,290 ± 56 ns. Width 16 took 2,804 ± 50 ns there.
These results include whole writes and show a dependence on string
length and escape frequency. Width one stays the portable default.

## Verification

Staged source `7a3c19daa88c9e7ace031c2bd27cca4dc98a9040` used the
unchanged lock. Formatting left 1,264 files unchanged. The package
measured 4,796,143 bytes and benchmark text 207,379 bytes. The ten
focused source programs ran in 7.9 s and their package counterparts
in 7.9 s including compilation. The full AMD check passed 368 test
runners, 366 examples, 1,827 cases in 365 summaries and three assertion
programs. A separate compilation rejected escape width 128. Generic
x86-64 repeated 28 focused cases. All ten programs and the driver
compiled for generic Linux AArch64. Intel and ARM execution are pending.
