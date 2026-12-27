# F129–F132 · Searching and rewriting

[API](../byte-parser.md#searching-and-editing) · [Comparison](../references.md#boostparser-range-operations) · [Driver](../../benchmarks/parse_search.mojo)

## Progress and bounds

For arbitrary parsers a mismatch at position i only rules out
that start. Jumping straight to its reported failure position
could skip a match beginning at i+1. Advance by one on a miss.
Only disjoint matched ranges and empty successes advance the
shared scan state. Keep the position for copying unchanged
bytes separate from the position for finding a new match.
This preserves the byte after every empty match. The end
position uses a completion flag to avoid forming n+1.

For a repeated single-byte test with positive minimum, find
the next member and count the run up to the maximum. All
suffixes of a too-short run are too short too. Skip them and
their first following nonmember. Reuse the lane search with
the selected repeat width and handle the first few bytes of
each run directly. No candidate can require more than constant
work per skipped byte at fixed width. For zero minimum the
first position always works.

Rewriting checks each piece against the remaining capacity
before appending it. Callback effects are visible on failure
and previously appended bytes are discarded. A compile probe
rejected capturing the borrowed input mutably in a replacement
callback. The standard library provides borrowed byte views,
growing lists, literal splits and literal replacement.

## Checks

Compare directly against standard string splitting and replacing
on shared cases. Cover non-ASCII offsets, overlapping patterns,
empty matches at both ends, bounded expansion, callback order,
callback errors and binary replacement using a subspan of the
input. Check all starts on offset data and forced widths 1, 8,
16, 32 and 64 against exhaustive candidate checks. Include a
65,536-byte run one short of the required length. The independent
Boost.Parser panel matched all 32,768 rows including the 238,947
matched ranges, 271,210 fields and both complete outputs. Empty
match policies use native checks because the view interface can
use an empty range for a miss.

## Measurements

Use the [previous wave's configuration](review-wave32.md#measurements),
7 through 1,027 copies of `log123..45;` and nonempty digit runs.
For sparse search use 11n copies of `a` followed by `0`. Start
one byte into each buffer. Materialize all ranges or output bytes
in both drivers. Use `#` or the run's ASCII digit count as the
replacement. All 1,512 checksums agreed. Values are median ±
median absolute deviation in ns at 1,027 repetitions.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Sparse digit | 3,523 ± 1 | 67 ± 1 | 13,021 ± 31 |
| Collect matches | 17,370 ± 30 | 12,633 ± 52 | 96,126 ± 192 |
| Collect fields | 17,480 ± 39 | 12,353 ± 41 | 95,978 ± 93 |
| Fixed replacement | 19,720 ± 47 | 15,769 ± 58 | 96,932 ± 154 |
| Callback replacement | 43,533 ± 120 | 39,178 ± 155 | 155,344 ± 199 |
| Sparse run | 15,189 ± 35 | 68 ± 0 | 56,073 ± 255 |

At seven repetitions match collection went from 203 ns to 136 ns.
The first lane implementation took 18,441 ns for the large dense
case. Reusing the first matched byte and handling short runs
before a vector scan brought the result below the initial time.
The executable text measured 54,680 bytes.

## Integration

Eight focused tasks took 4.5 seconds on four workers. Eight package
clients took 4.2 seconds on five. Formatting left 1,431 files
unchanged. The package measured 5,304,972 bytes. The lock stayed
unchanged. All 854 tasks passed in 320.4 seconds with seven workers.
The 428 runners covered 2,010 reported cases and three standalone
checks, alongside 426 examples. Generic x86-64 passed the ten
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 679 relative links.
