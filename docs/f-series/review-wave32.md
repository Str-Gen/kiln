# F125–F128 · Composing parsers

[API](../byte-parser.md) · [Comparison](../references.md#boostparser-recognition) · [Driver](../../benchmarks/byte_parser.mojo)

## Position and progress

The standard library supplies `ImmSpan`, byte access to string
spans, explicit moves and compile-time specialization. The
parser owns the grammar and returns two values, offset and
expectation. Every attempt runs with a local position. The
only write to the caller's cursor follows a checked success.
This also covers a nested rule whose position is out of range.

A repeated success must consume at least one byte, so the input
length bounds the number of successes even with `Int.max` as
the count limit. A mismatch before the minimum fails the whole
rule. A later mismatch returns the last committed boundary.

## Checks

Tests cover every byte, embedded zeros, byte positions inside
UTF-8, nested rules, rejected custom positions, both orders of
ambiguous alternatives, short-circuiting, no-progress checks
and all positions of a mismatch on offset spans through 517 bytes.
Widths 1, 8, 16, 32 and 64 agree. Two compile probes rejected
widths 3 and 128.

Across 65,536 inputs and nine grammars, all 589,824 pairs of
prefix and full decisions agreed with Boost.Parser, including
every successful end offset. Boost advanced the supplied iterator
on 13,640 failed prefixes. Kiln keeps the incoming cursor on all
failures. A NUL also matched Boost's `char_("ab")` when passed
as an array including its terminator. The comparison uses a
two-byte set in both libraries.

## Measurements

On a pinned Threadripper PRO 9955WX logical CPU use Mojo 1.3.0
(`421b1046`), release defaults, and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Prepare
the rules first. Start one byte into `!` followed by 7, 65, 257
or 1,027 copies of `ab7`. Use three processes per build with
two warmup and seven measured batches of max(2,⌊16384/n⌋)
prefix attempts. All 2,016 checksums agreed. Values are median
± median absolute deviation in ns for 3,081 bytes.

| Rule | Original scalar | Final scalar | Width 64 | Boost |
|---|---:|---:|---:|---:|
| Literal | 602 ± 2 | 594 ± 1 | 19 ± 0 | 633 ± 8 |
| Repeated nested choice and sequence | 6,230 ± 2 | 6,568 ± 49 | Same grammar | 6,499 ± 57 |
| Repeated closed range | 3,984 ± 1 | 621 ± 1 | 21 ± 0 | 815 ± 7 |
| Repeated byte set | 7,433 ± 7 | 977 ± 1 | 30 ± 0 | 1,370 ± 12 |

`first_mismatch` skips equal groups. A range or set repeated
directly uses the existing first-failed-lane search. Both enforce
the original bounds. Small inputs pay for some extra decisions.
At 21 bytes the literal took 7 ns at width 64 against 5 ns
originally. A direct one-byte literal check reduced the nested
grammar from 9,729 ns in the first SIMD build to 6,568 ns, still
about 5% slower than the original. The nested grammar repeats
a choice of literal `b` or class `a` followed by literal `b`
and a digit. The executable including all widths had 77,605
text bytes.

## Integration

Eight focused tasks took 4.1 seconds on four workers. Eight package
clients took 3.8 seconds on five. Formatting left 1,421 files
unchanged. The package measured 5,285,657 bytes. The lock stayed
unchanged. All 846 tasks passed in 317.7 seconds with seven workers.
The 424 runners covered 2,000 reported cases and three standalone
checks, alongside 422 examples. Generic x86-64 passed the 13
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 668 relative links.
