# Search and replace

[Source](../src/datastructures/search_replace.mojo) ·
[example](../examples/search_replace.mojo) ·
[tests](../tests/test_search_replace.mojo) ·
[driver](../benchmarks/search_replace.mojo)

Run `pixi run test-search-replace` and `pixi run example-search-replace`.
Use the locked compiler and [verification protocol](horizon.md#verification-method).
The tables give median ns per call (MAD), seven timed batches
after two warmups on CPU 3. Alternate two fixtures prepared
outside timing, including result allocation and destruction.
Keep whole results and verify them before timing. Memory counts
exclude allocator overhead. See [fixture definitions](references.md#c81--z-array).

## C81 · Z array

`z_array(data[,equal])` returns the longest prefix shared with
each suffix, including n at position zero, or no entries for
empty input. Use stable equivalence, defaulting to equality.
Borrow input without mutation, copying symbols or saving views.
Check that the 8n-byte result is representable before comparing.

Maintain a half-open interval [l,r) matching the prefix, with
the furthest end reached so far. For i inside it, transfer the
match at i−l up to r−i symbols. If that match ends earlier,
its mismatch transfers too. Otherwise test beyond the known
prefix and extend r. For i outside, start from zero. The same
prefix information that avoids rescanning in string matching
(CLRS fourth edition, chapter 32) here describes each suffix
directly. Successful comparisons beyond the interval advance
the frontier, at most n−1 times. Each noninitial suffix incurs
at most one failed comparison. Thus O(1+n) time and constant
scratch besides the owned result, assuming O(1) equivalence.

Compare all 29,524 ternary words through length nine with literal
scans. Check String symbols, pinned `startswith` on ASCII slices,
independent result ownership and comparison counts for 65,539
values under six periodic equivalences. On Intel the
[Boost.Range mismatch oracle](references.md#c81--z-array)
agreed on every Z value for the 29,524 ternary words. This
comparison is pending on AMD. The oracle can take quadratic
time.

For n=4097, repeated symbols make many literal scans long.
Across five sizes on AMD the Z algorithm beat literal scans in
7/15 groups. It lost all five four-symbol groups, where most
literal scans end quickly. On Intel it won 9/15, including the
four-symbol singleton, and lost on all three length-17 inputs.

| Fixture at n=4,097 | AMD native | AMD literal | Intel native | Intel literal |
|---|---:|---:|---:|---:|
| Four symbols | 4.26e+03 (2.1) | 2.85e+03 (9.4) | 5.72e+03 (64) | 2.92e+03 (18) |
| Equal | 7.32e+03 (5) | 1.69e+06 (4.4e+02) | 1.01e+04 (24) | 1.76e+06 (1.4e+03) |
| Period five | 4.42e+03 (5) | 3.44e+05 (3.8e+02) | 3.61e+03 (6) | 3.49e+05 (3.3e+02) |

## C82 · All matching rotations

`rotation_offsets(source,target[,equal])` returns increasing left
offsets. Different lengths give no offsets and two empty sequences
give the single identity [0]. Otherwise consider offsets 0…n−1.
Use C81's stable equivalence and ownership rules.

Index the virtual concatenation of target, source and the first
n−1 source symbols. At n+k the next n symbols are precisely the
rotation by k. Thus a Z value **at least** n is necessary and
sufficient, even when it extends through the target boundary.
No sentinel, symbol copies or allocations for concatenation.
The Z loop passes indices in increasing order, so its second
index being in the target implies both are. Guard n before
forming 3n−1. At most 6n−4 comparisons, O(1+n) time, 8(3n−1)
temporary bytes for equal positive lengths plus an owned list
of at most n offsets. Length mismatch costs O(1).

Test all 21,845 equal-length binary pairs through seven with
pinned `Deque.rotate(-1)`, unequal lengths, strings and a
65,536-symbol case under modular equivalence. Compare all
87,381 pairs through eight by [physical Boost.Range rotations](references.md#c82--rotation-offsets).
All 90,968 count and offset rows matched on each CPU.

On both CPUs at n=4095 direct scans win for four symbols where mismatches
are frequent. This held at all five sizes. The linear algorithm
won 8/15 groups overall, all on the two repetitive inputs.

| Fixture at n=4,095 | AMD native | AMD literal | Intel native | Intel literal |
|---|---:|---:|---:|---:|
| Four symbols | 1.94e+04 (26) | 6.08e+03 (1.3) | 2.02e+04 (1.3e+02) | 8.76e+03 (2.2e+02) |
| Equal | 3.04e+04 (96) | 1.24e+07 (2.5e+03) | 3.52e+04 (6.9e+02) | 2.3e+07 (4e+06) |
| Period five | 1.99e+04 (15) | 2.49e+06 (1.2e+03) | 3.76e+04 (8.6e+02) | 8.41e+06 (2.4e+03) |

## C83 · Reusable wildcard patterns

`WildcardPattern(pattern).matches(text)` matches whole strings
of Unicode scalars. A question mark takes one scalar including
newlines. An asterisk takes any number. Backslash quotes any
following scalar. A dangling escape reports its byte offset
even if a match could already be ruled out. No normalization
or path separators are assumed.

Preflight token count and syntax before allocation, then emit
literal scalars and two negative operator codes. Adjacent stars
collapse since any split of a sequence between them is allowed.
A quoted star stays literal. For m pattern scalars retain 8t
bytes for t≤m tokens and no source references. Each piece between
two stars that has no question mark is also compiled as a
[KMP pattern](kmp.md) over its UTF-8 bytes. Construction takes
O(1+m) time and space. Copies cost O(1+t), moves and token count O(1).

Match the tokens before the first star at the start of the text
and those after the last star at its end, without overlap. In
between, find the pieces from left to right and take the leftmost
occurrence of each. An exchange argument shows that this is safe.
Moving a piece's occurrence left only leaves more text for the
rest. A UTF-8 encoding never occurs at a position inside another
scalar, so byte offsets from KMP are scalar boundaries.

For b text bytes this takes O(1+b+t) worst-case time if no
question mark lies between two stars. A piece with question marks
is compared at each start, for O(1+t+b(1+u)) time in general, where
u is the longest such piece. Scratch is constant. No recursion or
mutation of the compiled pattern.

Exhaust 3,906 patterns through length five over a, b and the
three special symbols. Reject 651 dangling escapes. Compare
507,780 matches against direct recursive expansion on all texts
through length three over the same alphabet. Check literal,
prefix, suffix and substring overlap with the pinned String API.
Compare 24,000 seeded matches with a table of reachable positions
using scalars of one to four bytes. Include combining marks, NUL,
source replacement and 65,539 adjacent stars. The [Boost.Regex comparison](references.md#c83--rolling-wildcard-matching)
on Intel also matched 260,400 decisions on a finite alphabet
including β, LF and 😀 and 130 invalid markers. This check is
pending on AMD.

These timings describe an earlier table-based matcher. At n=17 the
patterns retain 16, 528 and 8 token bytes respectively. Reuse won 14/15 groups on each CPU. For the
escaped question mark at 65,539 scalars, fresh construction
had the lower median by 60.5 ns on AMD and 989.5 ns on Intel.
The AMD difference was smaller than either MAD.

| Fixture at n=17 | AMD fresh | AMD reuse | Intel fresh | Intel reuse |
|---|---:|---:|---:|---:|
| Escaped | 129 (0.16) | 110 (0.065) | 197 (1.8) | 174 (1.6) |
| Repeated star and a | 1.25e+03 (0.25) | 590 (0.17) | 1.97e+03 (39) | 781 (19) |
| Star run | 1.37e+03 (0.13) | 85.4 (0.036) | 1.92e+03 (83) | 219 (0.89) |

## C84 · Original-offset edits

Pass a mutable String and a borrowed sequence of
`TextEdit(start,stop,replacement)` to `apply_text_edits`.
Ranges are half-open in original UTF-8 bytes. The first
start must be nonnegative and each start must be at least
the preceding stop. Thus insertions at a common position keep
their order and may precede a replacement beginning there.
Reject out-of-order, reversed or out-of-range edits and endpoints
inside scalars with `invalid_edit(i)`. In valid strings only
continuation bytes are interior. Empty edits preserve the source,
including on empty input, subject to the same size check.

First reject a negative `max_bytes`, then check each edit before
sizing its gap and replacement. Guard the final tail too. Test
against remaining room before each sum. Count only retained bytes,
so deleting a large input into a small budget works. The effective
limit is at most Int.max−15 to allow the pinned String's eight-byte
capacity rounding and reference-count header. Report `output_limit`
on excessive size. Only after all checks reserve the resulting
length and append gaps and replacements once in order. Each prefix
is the edited original through the latest exclusive stop. Replace
the input after adding the remaining suffix. On failure it is
unchanged. Successful edits invalidate prior text views. Edits
own their replacement strings and retain no input references.
For e edits and b output bytes use O(1+e+b) work, constant
scratch plus the result alongside the input.

Check pairs of ranges through length eight against reverse-order
splicing with exact and one-byte-short budgets. Check Unicode,
NUL, repeated insertion, invalid ordering and pinned `replace`
for equal literal replacements. [Boost.Algorithm](references.md#c84--range-replacements)
matched all 114,114 length and byte rows on each CPU over nonempty
replacement ranges. Zero-length ranges and validation rely
on native tests.

For 4,097 input bytes the table includes building the output.
One forward build won 13/15 groups on each CPU. Reverse splices were faster
on one-byte replacement and deletion. Each full suite passed
667 cases and the three extra runners.

| Fixture at n=4,097 | AMD native | AMD reverse splices | Intel native | Intel reverse splices |
|---|---:|---:|---:|---:|
| Replace | 4.05e+03 (9.5) | 6.18e+04 (2.2e+02) | 7.92e+03 (15) | 1.37e+05 (4.5e+02) |
| Insert twice | 7.03e+03 (20) | 1.34e+05 (2.9e+02) | 1.4e+04 (1.7e+02) | 3.21e+05 (1.4e+03) |
| Delete | 4.57e+03 (1.4e+02) | 4.52e+04 (2.2e+02) | 6.31e+03 (48) | 1.06e+05 (9.9e+02) |
