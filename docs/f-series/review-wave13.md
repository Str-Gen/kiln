# F049–F052 · Byte tokenization

The [API guide](../tokenization.md) covers empty inputs, separator
ties, borrowing, lifetime and work bounds. Follow the
[tokenization panels](../references.md#tokenization-panels) for
source revisions, input generation and comparison formats.

## Exact results

All matched Boost outputs and native widths agreed byte for byte
with independent models. For literals scan for the next exact
slice and resume after it. For separator sets walk one byte at a
time, emitting gaps before retained separators. For offsets advance
an integer by each requested width after checking the remaining
space. For run compression defer emitting the first matched byte
or the replacement until another nonseparator appears.

| Driver | Boost rows per run | Native rows | Native output compared |
|---|---:|---:|---:|
| [F049](../../benchmarks/literal_search.mojo) | 10,392 | 51,960 | 2,383,210 ranges |
| [F050](../../benchmarks/char_tokens.mojo) | 10,392 | 51,960 | 5,014,355 ranges |
| [F051](../../benchmarks/offset_tokens.mojo) | 20,784 | 83,136 | 4,090,920 ranges |
| [F052](../../benchmarks/trim_runs.mojo) | 20,784 | 103,920 | 25,887,565 bytes |

### One byte short

The raw F051 strict pass had 633 disagreements with wrap and
129 without. The [Boost test](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp#L400-L402)
rejects a partial field if `i < c−1`, where i is the actual length
and c the requested length. With two bytes and schedule [3], Boost
returns [0,2) even when partial fields are disabled. The independent
model reproduced every raw result with that condition. The matched
adapter rejects any short field in strict mode. Kiln checks
`requested > remaining`. The [regression test](../../tests/test_offset_tokens.mojo)
retains both strict and partial outcomes for the two-byte input.

### Lifetime and boundaries

An initial iterator over a literal borrowed just the plan address.
A compile probe showed that replacing the plan in place still
compiled, which would let pending matches refer to the old literal.
Borrowing the owned byte span as well now invalidates such an
iterator. Replacing the plan and then pulling another match or gap
fails to compile. Offsets already returned survive the iterator.

The [shared iterator oracle](../../tests/token_ranges.mojo) checks
bounds at each step and repeats the final exhausted pull. Other
native cases cover zero-length fields, nonprogressing schedules,
the highest mask bit, an entire block of dropped separators with
a preceding field, overlap between the separator sets and binary
fill that aliases the input.

## Timing procedure

Use the Intel Core Ultra 7 255H with AVX2, powersave, fixed to P
core 3. Use pinned Mojo 1.3.0 (421b1046), G++ 16.2.1, the
[array protocol](../references.md#array-and-matrix-panels) and
`mojo build -O3 --fp-mode contract=off -I build` after packaging.
Build each C++ adapter with C++17, `-O3 -march=x86-64-v3
-ffp-contract=off -DNDEBUG`. Check the dependency file against
the pinned include roots.

Use n = 7, 257, 4,099 and 65,521, offset 1 and seed 379. Timed
mode is 100 times the operation plus the input group. Operations
use the comparison numbering. In F049 and F050 add operation 2
for the first three results of operation 0, or all if fewer exist.

| Driver | Modes |
|---|---|
| F049 | 0, 1, 2, 3, 4, 6, 8, 9, 10, 11, 101, 103, 109, 203, 209 |
| F050 | 0, 1, 2, 3, 4, 7, 10, 11, 101, 102, 103, 110, 111, 203 |
| F051 | 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 102, 107, 208, 211, 301 |
| F052 | 0, 3, 6, 9, 10, 11, 100, 103, 110, 111, 210, 310, 311 |

Prepare the inputs, the F049 compiled pattern, F050 byte sets,
length schedule and F052 fill outside the timer. Measure creation,
traversal and destruction of each iterator. F049 uses Boost's
`first_finder` over a ready pattern and Kiln's precompiled search.
The cost of constructing a reusable search table is excluded. F050
copies the policy into the iterator. F051 includes schedule validation
in Kiln, construction of the Boost separator with an owned schedule
and strict adapter checks in C++. Neither side materializes token
strings. F052 starts from a ready byte span or string, includes
allocating and returning the compressed result and keeps it visible.
A C++ string can store short results inline.

Use [token_consumer](../../benchmarks/token_consumer.mojo) and
[value_timing](../../benchmarks/value_timing.mojo). Start at three,
then update by `257*score + 65537*start + stop + 1` per range. For
F052 use result length plus one and, on nonempty results, add the
first, middle and last unsigned bytes with weights 1, 257 and 65,537.
Each sample sums max(2,⌊16384/n⌋) queries modulo 2⁶⁴. Validate against
the independent model. Keep the input opaque and the result observable.

Take two warmups and seven samples per case, rotating the first
width at each sample. Warm the host with an extra native process.
Repeat three times with Boost first in round two and Mojo first in
the other rounds. Report the median of process medians in ns per
complete query. For paired trials rotate versions within each
width, using widths 1, 16 and 32. Compare process medians within
each of three runs. Encode version v in the width field as 100v+w.

- F049 starts with the shared short-pattern mask cursor and an
  ordinary iterator call. In `trial` inline the pull, then add a
  direct check for an immediately matching one-byte literal. In
  `fast` compare the baseline, the second candidate and the final
  version with a [group search](../sequence-queries.md) for singleton
  misses and an interior borrow of the pattern.
- F050 starts with the 32-byte array, two pointer loads and an
  ordinary pull. Inline the pull, then use an inline SIMD table
  with constant slices, then skip complete dropped groups where
  the preceding field is empty and no empty token is requested.
- F052 starts with XOR transitions and span extensions. The first
  variant specializes one-byte appends and empty fill and copies
  the trimmed range directly when unchanged. The second handles
  start and end masks separately.

## Intel results

All 28,308 final timing checksums matched. The paired trials added
21,168, 14,112 and 11,340 checks. Mid and wide below mean widths
16 and 32 for byte data, 4 and 8 for length schedules. Spread gives
the smallest and largest process median at the wide setting. Pair
gives the range of baseline time divided by selected time at that
width. F051 has no paired variant.

| ID | Mode | n | Scalar | Mid | Wide | Boost | Spread | Pair |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| F049 | 203 | 257 | 17.6 | 5 | 5.7 | 16.9 | 5.7–5.8 | 1.832–1.897 |
| F049 | 1 | 65,521 | 81,025 | 80,974.5 | 81,081 | 153,129.5 | 76,511.5–81,435.5 | 2.197–2.228 |
| F049 | 2 | 65,521 | 21,066.5 | 850.5 | 648.5 | 54,891.5 | 595–653.5 | 2.001–2.030 |
| F049 | 4 | 65,521 | 211,848 | 34,933 | 22,148 | 282,309 | 21,490.5–22,242 | 1.084–1.122 |
| F049 | 6 | 65,521 | 47,417.5 | 35,306 | 22,433 | 28,000 | 22,301.5–22,460 | 1.122–1.145 |
| F049 | 9 | 65,521 | 43,150.5 | 73,425 | 73,115 | 69,227 | 72,982–77,627 | 1.003–1.136 |
| F049 | 203 | 65,521 | 27.5 | 11 | 11.5 | 19.5 | 11.5–13 | 1.808–1.864 |
| F050 | 203 | 257 | 7.4 | 7.2 | 7.3 | 41.4 | 7.3–7.6 | 20.810–21.249 |
| F050 | 1 | 65,521 | 53,727.5 | 5,042.5 | 2,573 | 142,905.5 | 2,573–2,579 | 11.155–11.494 |
| F050 | 3 | 65,521 | 77,352.5 | 55,582 | 53,603 | 407,359.5 | 53,582–53,971.5 | 31.321–31.562 |
| F050 | 7 | 65,521 | 495,247.5 | 4,666 | 3,070.5 | 336,458 | 2,892–3,078 | 16.287–16.458 |
| F050 | 10 | 65,521 | 74,296.5 | 14,119.5 | 18,778.5 | 181,585.5 | 18,761.5–18,796 | 3.762–4.012 |
| F050 | 102 | 65,521 | 134,153 | 136,430 | 135,823 | 454,463.5 | 135,812.5–135,847 | 1.095–1.096 |
| F050 | 111 | 65,521 | 352,133.5 | 21,743.5 | 12,428 | 875,327 | 12,162.5–13,164.5 | 1.612–1.795 |
| F051 | 102 | 257 | 7.6 | 8.4 | 8.2 | 58.8 | 8.2–8.2 | — |
| F051 | 0 | 65,521 | 63,779.5 | 63,718 | 63,779 | 325,347 | 63,777–63,803 | — |
| F051 | 3 | 65,521 | 3,581 | 3,451.5 | 3,582.5 | 24,925 | 3,582–3,584 | — |
| F051 | 11 | 65,521 | 5,889.5 | 5,870 | 5,862 | 52,568 | 5,857–5,875 | — |
| F051 | 102 | 65,521 | 12.5 | 16 | 17 | 70 | 14.5–20 | — |
| F051 | 211 | 65,521 | 4,763.5 | 5,248 | 5,013.5 | 44,393.5 | 5,011–5,017.5 | — |
| F052 | 3 | 257 | 172.1 | 29 | 25.3 | 250.5 | 25.1–26.7 | 3.311–3.610 |
| F052 | 0 | 65,521 | 39,848.5 | 3,392.5 | 2,223.5 | 2,579.5 | 2,217–2,339 | 0.930–1.025 |
| F052 | 3 | 65,521 | 39,840.5 | 3,387 | 2,225 | 82,861.5 | 2,177–2,373 | 7.924–8.105 |
| F052 | 10 | 65,521 | 72,049.5 | 6,749 | 4,705.5 | 19,636 | 4,682–4,775.5 | 0.997–1.013 |
| F052 | 103 | 65,521 | 71,144 | 24,822.5 | 19,936 | 70,219.5 | 19,901.5–22,405.5 | 0.962–1.071 |
| F052 | 311 | 65,521 | 97,805.5 | 34,475.5 | 31,797.5 | 61,449.5 | 28,901.5–32,900 | 0.955–0.991 |

F049 benefits from checking for a match at the cursor before
starting a vector search on a single byte. This keeps the cost
of returning every comma close to the scalar time and reduces
work for long misses. The 65-byte literal on nearly identical
input (mode 9) is a counterexample to choosing the widest search.
The scalar path also beat Boost there.

Inline the F050 pull and table lookup and skip groups of dropped
separators. The latter helps on commas. When each byte is kept
and adjacent fields may be empty (mode 102), producing two
outputs per byte dominates. The short whitespace runs in mode 10
favor width eight here at 13,143 ns. F051 only vectorizes schedule
validation. Width one stays the default since result boundaries
depend on the previous stop, and the number of lengths to check
can be tiny compared with the number of output fields.

Use the first F052 variant. Long inputs already in canonical form
can avoid many short copies (mode 3). The improvement varies with
the replacement, with little change on mode 10 and a slight cost
on mode 311. The trials include allocation and timing overhead.
The two-call samples at the largest size limit resolution for
very short prefix queries.

GNU `size` reported 83,907, 51,077, 52,484 and 80,260 text bytes
for the native drivers in ID order, including all widths, timing
and input generation.

## Verification

Intel passed 91 cases across 14 runners. The 13 examples had
identical output from source and package. Seventeen invalid uses
were rejected at compile time. Nine generic x86-64 runners passed
58 cases. Cross compilation covered generic AArch64, Cortex-A78
and Zen 5. Execution on blue0 remains pending.

The clean Intel run left all 1,195 files unchanged under formatting.
The compiled package occupied 4,573,767 bytes. All 348 test tasks
passed, with 1,748 cases in 345 runner summaries, no skipped cases
and three standalone assertion programs. All 346 examples ran.
The existing unused loop variable warning in the linked deque test
remains. The source manifest matched before and after the run.
