# Compiled KMP matching

`KMPPattern[T]` owns a sequence snapshot and its prefix table.
`T` must be `Copyable & Deinitable & Equatable`; equality must be a stable
reflexive, symmetric, transitive relation. In particular, NaN equality is
not a suitable relation. Lists and spans are accepted without copying the
corpus. `KMPStringPattern` accepts `StringSpan` (including strings and literals)
and uses the same engine over UTF-8 bytes.

```mojo
var pattern = KMPStringPattern("ana")
var positions = pattern.find_all("banana")  # [1, 3]
var first = pattern.find_first("ananas")    # Optional[Int](0)
```

## Public contract

- Construction copies only live pattern elements, independent of source
  capacity. The source can subsequently change or be destroyed.
- `len(pattern)` returns the number of sequence elements, or UTF-8 bytes for
  the string wrapper. It costs O(1), including for empty patterns.
- `find_first(corpus)` returns the earliest zero-based offset as `Optional[Int]`,
  or `None` if absent. An empty pattern returns `Some(0)`, even for empty input.
- `find_all(corpus)` returns an owned list of ascending offsets, including
  overlapping occurrences. No match returns an empty list. An empty pattern
  matches every boundary `0..n`, yielding `[0]` for empty input.
- All searches borrow the corpus, preserve both inputs, and expose no references
  into either input. Results remain valid independently. Span results are offsets
  relative to the supplied view, not its backing collection.
- String lengths and offsets are bytes. There is no Unicode normalization,
  case folding, or grapheme processing. For an empty string pattern, even byte
  boundaries inside a multibyte encoding are reported. Embedded NUL is ordinary
  data. Use a sequence of codepoints/tokens when element offsets are desired.
- Copies are independent owning copies; moves transfer ownership. There is no
  public pattern mutation API. As elsewhere in this library, underscore fields
  are implementation details and must not be modified by callers.

## Correctness and bounds

Foundation: CLRS, *Introduction to Algorithms*, **third edition**, §32.4
(the Knuth–Morris–Pratt algorithm). No textbook implementation is copied.
For pattern prefix ending at `i`, `_prefix[i]` is the length of the longest
proper prefix also equal to its suffix. Preprocessing extends the preceding
border, following strictly shorter borders until extension succeeds or length
zero is reached. Every candidate skipped cannot be a border, so this computes
the longest possible border inductively. `compute_prefix_function(span)`
returns this table for any equatable elements, and
`pattern.prefix_function()` lends the one already compiled.

During search, `matched` is the length of a pattern prefix equal to the current
corpus suffix. On mismatch, every possible shorter match is on the prefix-table
border chain. After a full match, report its starting position and retain its
longest proper border; this preserves all possible overlaps. The corpus index
never moves backwards, so offsets are complete, unique, and ascending.

Each successful extension increases `matched` by one; each fallback strictly
decreases it. Total fallback steps are bounded by total increases. Thus
preprocessing performs O(m) comparisons and each search O(n) comparisons.
Construction plus search is **O(m+n+1)** worst-case algorithm work; all-matches
also emits k offsets in O(k) total amortized append work. Here k <= n+1, so the
combined bound stays linear. This is an algorithmic bound, not a speed claim.

Persistent storage is O(m+1); first-match auxiliary space is O(1). All-matches
uses O(k+1) output capacity and O(1) additional space, without allocating a
corpus copy. Construction/copy/destruction cost O(m+1); moves cost O(1).
Bounds assume constant-time element equality, copy, destruction, and standard
allocation costs. Owned variable-size elements add their storage/copy costs;
expensive equality multiplies the comparison bound. The search is scalar. See the [stream measurements](text-operations.md#stream-measurements)
for the effect of chunk size.

## Standard library and Boost

Mojo 1.3.0 `String.find` delegates to `StringSpan.find`, whose byte search
calls `_memmem`. It returns `None` on absence and accepts a byte start offset.
`List` and `Span` supply owning storage and borrowed views; the inspected
`algorithm` exports emphasize map/tiling/vectorization. This API adds an owning,
reusable generic compiled pattern and explicit all-overlap semantics; it does
not claim stdlib string search is slower or lacks efficient searching.

Boost.Algorithm `knuth_morris_pratt` is the original external comparison target.
Unlike this implementation, its compiled object retains pattern iterators,
requiring the caller to preserve the pattern. It returns an iterator pair for
one match. See [pinned sources and comparison protocol](references.md#kmp-matching).

## Validation

`pixi run test-kmp` compares all binary patterns of lengths 0..5 against all
binary corpora of lengths 0..7: 16,065 pairs, using an independent naive model.
Other cases cover long fallback chains, periodic prefixes, embedded NUL, UTF-8,
empty/absent/terminal matches, owned String elements, sliced spans, independent
copies/results, and oversized source capacity. Tests run in `pixi run test`.
`pixi run example-kmp` demonstrates repeated string searches and integer
sequences. Ignored external-comparison runners are not required by native tests.
## C11 · Incremental matching

`KMPMatcher[T]` takes a compiled `KMPPattern[T]` by value or compiles a
borrowed span into a new owned pattern. Move the pattern to transfer it
in O(1). Copying or compiling m elements takes O(m+1) time and space.
The matcher also owns the consumed element count, current border length
and whether an empty pattern has emitted boundary zero. Its copies are
independent including any partial match.

`feed(chunk)` borrows the chunk for one call. It returns an independent
list of absolute start offsets of matches ending during that call.
The offsets count elements, so feeding bytes gives byte offsets even
when a UTF-8 code point straddles a cut. For an empty pattern, the
first feed emits zero even when empty. Every consumed element then
contributes one boundary. Later empty feeds never repeat boundaries.
`consumed()` returns the element count in O(1). `reset()` restores all
stream state in O(1), reusing the pattern. Reject offset or result
count overflow before changing state with `KMPError.offset_overflow`.
As for the other searches, output storage must be allocatable.

The invariant in CLRS fourth edition §32.4 applies across cuts. After
each element, retain the longest proper prefix matching a suffix of
the **entire** stream. After a match, follow its border link even on
the last element of a chunk. Induction on feeds gives the same states
and emissions as scanning the concatenation. If c calls consume n
elements and emit k offsets, total work is O(c+n+k). Include the
initial border length in the cost of an individual call since one
element can trigger O(m) failures. Beyond the owned pattern and
returned lists, space is constant. The implementation retains no
part of the corpus.

See the [tests and measurements](text-operations.md#c11--chunk-matching)
and [Boost adapter](references.md#c11--chunk-matching).
