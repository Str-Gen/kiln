# Byte search and replacement

[Compile a pattern once](../examples/boyer_moore.mojo) to reuse it across
buffers. [Replace matches](../examples/byte_replace.mojo) with the same
plan or a one-shot byte span. All operations accept arbitrary bytes and
borrow without mutation. String overloads count UTF-8 bytes, including
offsets inside a multibyte character. Select width 1 (default), 8, 16,
32 or 64 at compile time.

## Choosing an operation

| Operation | Result | Empty or invalid cases |
|---|---|---|
| `BoyerMoorePattern(needle)` | A copy of the pattern and its tables, independent of the input | Empty patterns are valid. `len(plan)` is the byte count in O(1). |
| `plan.find_first[width](input, start=0)` | `Optional[Int]` containing the earliest match starting at or after start | Empty patterns match at start. Missing matches and starts outside [0,n] yield `None`. |
| `plan.find_all[width](input, start=0)` | Owned ascending offsets including overlaps | An empty pattern matches all boundaries from start through n. Invalid starts and misses yield an empty list. |
| `replace_bytes[width](input, plan, replacement)` or the byte-pattern overload | New byte list with leftmost disjoint matches replaced | An empty pattern, missing match or empty input returns a fresh unchanged copy. An empty replacement deletes each match. |

The plan accepts a `StringSpan` or `ImmSpan[UInt8, _]`, as do both search
methods. Replacement uses byte spans and permits overlapping inputs.
For `aba` in `ababa`, searching returns 0 and 2. Replacing with `X` yields
`Xba`. Inserted bytes are never reconsidered. Use [text edits](search-replace.md)
if the byte positions are already known.

## Why the search works

The [matcher](../src/datastructures/boyer_moore.mojo) uses the prefix
function from [KMP](kmp.md) and the string matching argument in CLRS,
fourth edition, chapter 32. For m pattern bytes, preprocessing, storage
and independent copies cost O(m + 256). Moves cost O(1) with a fixed
byte alphabet. The plan retains the forward prefix table, one shift per
mismatch index and 256 last-occurrence indices. Construction also uses
O(m + 1) temporary storage for a reversed pattern and its prefix table.

At a complete candidate, check the last byte first. Inspect the remaining
bytes right to left. A SIMD mismatch mask returns the highest unequal
lane. A final overlapping block can recheck known equal bytes. Neither
input is read past its end. At the rightmost mismatch j take the larger
of two safe shifts.

- The bad-character rule aligns the differing text byte with its last
  occurrence in the pattern. If absent, shift past that byte. A
  nonpositive bound contributes no skip.
- The good-suffix rule uses the bytes already known equal after j. Start
  each bound at m minus the longest proper border of the entire pattern.
  A matching prefix overlapping only part of the suffix cannot occur
  sooner. For each prefix of length t of the reversed pattern, let b be
  its longest proper border. Lower the bound at `m - 1 - b` to at most
  `t - b`. This covers a complete suffix aligned farther left. On a
  full match, shift by the period from the forward prefix table to
  preserve overlaps.

For a direct proof of the complete-suffix case, let s = m − 1 − j.
Suppose a real match occurs d bytes later and d ≤ m − s. The reversed
prefix of length s + d has a border of length s. Choose the **smallest**
positive d giving such a border. A longer border would give a smaller
period and hence another alignment of s bytes, contradicting minimality.
The preprocessing loop therefore records this first possible alignment.
For s = 0 the length-one prefix gives shift one. Every chosen shift is
positive and skips only impossible matches.

### Worst-case bound

Charge one credit per newly compared position, starting with m. Restore
at most the distance skipped, capped at a balance of m. If the balance
goes negative after a shift, resume at that next candidate with KMP.
All earlier starts were matched or ruled out. Each block contains at least
one newly charged byte. With fixed width the total spent before switching
is at most the initial m, the distance advanced and one final window of
at most m positions. This bounds even periodic input. For valid start a
and n text bytes the worst-case work is O(n − a + m + 1) for the first
hit, or O(n − a + m + k + 1) to return k offsets. Search has O(1) scratch
and collection uses O(k) output.

One-byte needles and SIMD needles up to eight bytes use a separate
bounded scan. A lane denotes one candidate start. Test the final byte
of each candidate together and intersect shifted equality masks for
the remaining positions only if a lane survived. Every shifted load
fits because all candidate windows are complete. A pending mask yields
hits in order. A scalar tail checks the remaining starts. Width one
uses both shift rules for compiled patterns longer than one byte.

## Replacement bounds

The [replacement loop](../src/datastructures/byte_replace.mojo) advances
past each accepted match. Pending mask bits before the next permitted
start are discarded. Count matches first, then check `n - k*m + k*r` for
an r-byte replacement before allocating the output. The removed bytes
are disjoint so `k*m <= n`. Test multiplication against the remaining
capacity by division. An unrepresentable result raises
`TextError.size_overflow`. The second pass allocates exactly that many
uninitialized bytes. It writes each nonempty retained range and replacement
once with a disjoint copy. The input and replacement may overlap each
other. The output is fresh, and the same match cursor produces identical
offsets in both passes. No unwritten byte is read. Single-byte substitution
has known length and uses vector select with a scalar tail.

A successful search consumes its skipped prefix and m matched bytes.
Those portions are disjoint across the pass, paying for the fresh credit
at each restart. The last unsuccessful search examines at most the
remainder with one more m-byte allowance, and only runs when m fits.
Total work for z output bytes is O(n + z + 1) and scratch O(1) for a
compiled pattern. The byte-span overload goes straight to the bounded
scan for patterns up to eight bytes, even at width one. It requires O(1)
scratch on that path. Longer patterns add O(m + 256) work and space for
the shift tables and prefix function. Both overloads own O(z + 1) result
storage. See the [follow-up measurement](f-series/review-wave04.md).

## Checks and alternatives

Mojo 1.3.0 `StringSpan.find` checks valid byte starts. `StringSpan.replace`
checks valid text with nonempty patterns. The stdlib interleaves a
replacement for an empty pattern. Kiln follows Boost's copy behavior
in that case. The [search tests](../tests/test_boyer_moore.mojo) and
[replacement tests](../tests/test_byte_replace.mojo) compare independent
cursors, overlaps, offsets, periodic fallback, aliasing and size limits.
[KMP](kmp.md) supports generic elements. [Horspool](horspool.md) needs
only a bad-character table. See the [Boost comparison](references.md#searching-and-splitting-panels)
and [wave review](f-series/review-wave03.md) for measurements.
