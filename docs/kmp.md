# Compiled KMP matching

`KMPPattern[T]` owns a sequence snapshot and its prefix table.
`T` must be `Copyable & Deinitable & Equatable`; equality must be a stable
reflexive, symmetric, transitive relation. In particular, NaN equality is
not a suitable relation. Lists and spans are accepted without copying the
corpus. `KMPStringPattern` accepts `StringSlice` (including strings and literals)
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
the longest possible border inductively.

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
expensive equality multiplies the comparison bound. No SIMD implementation or
performance comparison is claimed.

## Standard library and Boost

Inspected Mojo 1.1.0 `String.find` delegates to `StringSpan.find`, whose byte
search calls `_memmem`. It returns `-1` on absence and has a start argument.
`List` and `Span` supply owning storage and borrowed views; the inspected
`algorithm` exports emphasize map/tiling/vectorization. This API adds an owning,
reusable generic compiled pattern and explicit all-overlap semantics; it does
not claim stdlib string search is slower or lacks efficient searching.

Boost.Algorithm `knuth_morris_pratt` is the sole external comparison target.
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
