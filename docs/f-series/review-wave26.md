# F101–F104 · Byte regular expressions

[Contract](../byte-regex.md) · [Boost setup](../references.md#boostregex-byte-expressions) · [Driver](../../benchmarks/byte_regex.mojo)

## Compilation and execution

Reuse `BitSet[256]` from the standard library, the package's ASCII
digit decoder, byte ranges, literal match iterator and lane search.
Compilation has an explicit group stack. A fragment stores an entry
and a linked list of exits within the unfinished program. Choice
concatenates exit lists in constant time. Concatenation fixes one
list to the next entry. Repetition adds a split and either a back
edge or a bypass. No exit is patched twice. Each term costs bounded
work apart from list patches and reading the pattern bytes. A
class expands ranges over at most 256 values each.

Compile concatenations in both directions. Forward paths carry
start positions, earliest first. A path reaching a state later at
the same input boundary cannot improve the start of any future
match. A visited stamp per state also stops epsilon cycles. Follow
forks with an explicit stack and propagate at most one continuation
per consuming state. Once any path succeeds, stop starting new ones.
Finish earlier paths and paths with the same start to obtain the
longest hit at the earliest start. Whole matches use one start only.

Finding all hits by restarting the forward search would rescan long
suffixes on `a|a*b` against a run of a bytes. Scan in reverse once,
starting a new path at each possible end. Decreasing end order
keeps only the furthest reachable end per state. Reverse the
resulting sequence of candidate ranges and greedily accept the
first permitted start. A shorter candidate at that position could
never win. Requiring a strictly later end than the previous match
also guarantees progress on nullable patterns.

Whole matches of a single repeated bracket class can scan directly.
For a required byte, concatenate by keeping either requirement,
take only a shared byte across alternatives and drop requirements
through optional paths. Absence of the byte rules out every match.
The target byte width, bounded by 64, applies to this test and to
plain literal matching. The branch and visited-state logic remains
scalar. Copies share an immutable literal plan or copy both programs.

## Independent checks

The [small language model](../../tests/regex_model.mojo) recognizes
15 languages directly. Check all 1,093 words of length through six
over a, b and c. For lengths through five also check each starting
position with an exhaustive longest-substring search. Include
deletion, limits and literal replacement of the first or all hits.
Other checks compare to `StringSpan.find`, exercise all 256 byte
values, 8,192 nested groups, 50,000 ambiguous bytes, errors after
UTF-8 input and shifted tails of lengths up to 270.

The first Boost panel agreed on whole matches, first offsets and
first replacement. The 9,167 differences in iteration and repeated
replacement were all from empty hits adjacent to previous hits.
Boost's POSIX iterator sets `match_not_initial_null` even after
a nonempty match. Applying that rule avoids a duplicate trailing
insertion after matching an entire nonempty value.

After that change all five results matched on 48,271 rows. Use
35 patterns over the 1,093 words above, every single byte and
32 longer inputs of length 1+7i. Omit the longer inputs for two
ambiguous repeated patterns in the external backtracker. Reset a
64-bit state to 20261227 per pattern and use the generator from
[Wave 25](review-wave25.md#external-agreement). Keep the high byte
at indices 1 modulo 5 and map the others to a, b or c by remainder.
The literal replacement is `24 31 5c 00 fe` in hex. Another 190,575
rows agreed for 15 by 15 pairs of fragments in seven combinations
over every word of length through four.

## Measurements

Use Mojo 1.3.0 (`421b1046`), default release build, and g++ 13.3
C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG` on
one pinned Threadripper PRO 9955WX logical CPU. Two warmups, seven
samples in each of three processes and max(2,16384//n) repetitions
per sample gave 1,323 matching checksums. Times are median ± MAD
in ns per call on shifted inputs.

| Operation | n | Reverse only | Final | Boost |
|---|---:|---:|---:|---:|
| Compile | 37 | 155 ± 4 | 348 ± 10 | 2,368 ± 11 |
| Compile | 8,195 | 14,677 ± 140 | 31,262 ± 346 | 728,218 ± 8,057 |
| Match one repeated class | 8,195 | 37,126 ± 26 | 3,060 ± 5 | 3,406 ± 16 |
| First token | 37 | 410 ± 8 | 101 ± 4 | 83 ± 0 |
| First token | 8,195 | 71,318 ± 346 | 130 ± 0 | 100 ± 6 |
| Missing delimiter | 8,195 | 38,644 ± 1,252 | 40 ± 5 | 22,669 ± 40 |
| All tokens | 1,027 | 8,582 ± 124 | 8,604 ± 114 | 12,186 ± 298 |
| All tokens | 8,195 | 65,960 ± 646 | 64,953 ± 536 | 93,937 ± 857 |
| Replace tokens | 8,195 | 67,552 ± 862 | 66,305 ± 410 | 98,288 ± 942 |
| Literal labels | 8,195 | 26,014 ± 105 | 1,622 ± 15 | 22,870 ± 110 |

Build the pattern from floor(n/7) copies of `(a|b)c?`. Query prebuilt
expressions against repeated `id:abc-k123456:-aa-`. Collect all
hits as owned pairs. Replace by a literal # into a new buffer.
The second program costs compilation time and storage. It improves
early exits. The missing-byte and literal results depend on the
particular pattern and data. The benchmark text measured 71,061 bytes.

## Integration

Eight focused tasks took 2.4 seconds with four workers. Eight
package clients took 4.5 seconds with five workers. The package
measured 5,115,530 bytes. Formatting left 1,356 files unchanged.
The lock stayed unchanged.

All 798 tasks passed in 301.6 seconds with seven workers. The
400 runners include 1,924 reported tests and three standalone
checks, alongside 398 examples. Generic x86-64 ran all thirteen
focused tests. The eight clients and benchmark compiled for
generic Linux AArch64. Intel and Arm execution are pending.
