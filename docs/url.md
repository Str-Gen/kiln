# URI byte components

Use `pixi run example-url` and `pixi run test-url` with the pinned
environment. The public operations live in [url.mojo](../src/datastructures/url.mojo).
The pinned stdlib supplies byte spans, string search, splitting,
formatting and integer parsing. No corresponding URI codec or parser
was found. All offsets are zero-based byte positions in the original
span. All scans are scalar. No input is changed.

## C21 · Percent escapes

`percent_encode(bytes, allowed=...)` returns a new byte list. The default
alphabet is URI unreserved ASCII. A caller may repeat visible ASCII
characters or remove all of them. A percent sign, space, control or
non-ASCII byte in the alphabet fails at its own position even for
empty input. A fixed 128-entry membership table and a length pass give
exactly n + 2e output bytes for n input bytes with e escapes. Each
addition checks Int capacity. An alphabet of size a costs O(a+1) to
prepare. Emission takes O(n+1) time with constant scratch and writes
the high nibble before the low one, using uppercase hex.

`percent_decode` reads each literal once and each escape as exactly
three bytes. It accepts both hex cases and arbitrary binary results.
Consequently `%2520` yields `%20` and a plus stays a plus. No form,
Unicode or normalization rules apply. Literal percent must itself be
escaped. The first bad digit wins, even before a missing second digit.
Truncation points at the initial percent. No partial result escapes on
error. The scan uses O(n+1) time, O(1) scratch and at most n bytes of
owned result capacity. Both operations preserve empty input.

Check all single bytes and their concatenation against a linear search
and stdlib `hex`, then compare all 65,536 digit pairs with a direct
digit lookup and stdlib `atol` for valid pairs. Include both truncation
points, multibyte input and 258 guarded round trips. The length overflow
check is reviewed arithmetically since its input is impractically large.

## Measurement method

The [driver](../benchmarks/url.mojo) and [external comparison](references.md#c21--percent-escapes)
preflight complete results before timing. Use the [Horizon CPU protocol](horizon.md#verification-method)
with two warmups and seven measurements, max(2, min(4096, ⌊65536/max(1,b)⌋))
calls per batch for b input bytes unless specified. Report median ns/call
(MAD), native / Boost. Each encode includes alphabet setup. Boost uses
a prebuilt constant table. Both include result construction and release.
Decode pre-encoded inputs and use b equal to the original length for
both operations. Consume output length plus its middle byte if present.

| 65,537 raw bytes | Intel | AMD |
|---|---:|---:|
| Unreserved encode | 50800 (4) / 46800 (72) | 60600 (15) / 75600 (280) |
| Mixed decode | 335000 (490) / 357000 (170) | 300000 (1100) / 331000 (1500) |
| Binary encode | 576000 (1700) / 166000 (970) | 507000 (2300) / 163000 (860) |
| Binary decode | 337000 (1500) / 247000 (4.4) | 313000 (2700) / 244000 (4200) |

The ranking varies with input and CPU. Encoding empty input still pays
for validation (86.8 ns Intel and 25.8 ns AMD). Binary encoding is a
candidate for future work. No vector path is selected here.

## C22 · Ordered query pairs

`QueryPairs(bytes)` validates the complete encoded query before
publishing a view. Omit the URL's leading question mark. Any question
mark supplied is data. The alphabet comprises unreserved bytes,
`!$&'()*+,;=:@/?` and complete percent escapes. This excludes raw
square brackets. An escape never contains a literal separator.
Consequently splitting on literal ampersands and the first equals sign
of each field is unambiguous. Repeated keys retain order. For `x&x=`
both values have zero length and only the second has `has_value` set.
Use C21 on a field after splitting if decoded bytes are needed.

Construction takes O(n+1) time and O(1) space. A nonempty query has
one field plus the checked ampersand count, including trailing empty
fields. Empty input yields zero. The cursor always points at the first
unconsumed field or the end. Its remaining count distinguishes a final
empty field from exhaustion. `len` and iterator copies take O(1).
Each step moves past one complete field in O(field length + 1) time.
An exhausted cursor raises `StopIteration`. Returned `QueryPair` key
and value spans and half-open offsets refer to the original bytes,
excluding separators. The origin keeps that storage live and immutable
during use, independently of the cursor's lifetime.

Check every word up to seven bytes over `a&=+` against stdlib
`StringSpan.split`, including positions, pointer equality, fresh
iteration and explicit cursor exhaustion. Also test 65,536 fields,
escaped delimiters, invalid characters and malformed late escapes.
The [external comparison](references.md#c22--query-pairs) documents
the bracket difference.

Time validation separately from a full walk of a checked view. Consume
the pair count or the total encoded key and value lengths plus the
number of equals delimiters. With 4,096 repetitions of each pattern,
the [same method](#measurement-method) gives these results.

| Operation | Intel | AMD |
|---|---:|---:|
| Check plain | 57600 (47) / 31500 (40) | 79600 (25) / 19700 (0) |
| Walk plain | 32500 (28) / 57000 (15) | 33700 (5) / 40300 (2500) |
| Check escaped | 61300 (91) / 37300 (130) | 55500 (100) / 27300 (4.5) |
| Walk escaped | 38400 (30) / 44500 (25) | 36400 (10) / 26500 (760) |

Boost validated faster. A prevalidated native view walked the plain
fields faster on both hosts. The escaped walk changed order on AMD.

## C23 · Encoded path segments

`PathSegments(bytes)` validates a relative or absolute path using
C21 escapes and the query alphabet without a literal question mark.
An empty path and `/` both have zero segments. `is_absolute()`
distinguishes them. Skip exactly one leading slash and split the
nonempty remainder on literal slashes. Preserve empty segments
(including the last), dot segments and encoded slashes. Thus `//`
gives two empty segments and `a%2fb` gives one segment. Neither
decoding nor dot resolution occurs here.

A nonempty remainder after a leading slash has at most n−1 bytes.
Otherwise its first byte must be a non-slash. In both cases the
number of separators plus one fits n, so the count cannot overflow.
Consume one field and at most one following delimiter per step,
with the same final-empty invariant as C22. Construction and a full
traversal each take O(n+1) time with constant space. Length, absolute
flag and iterator copy cost O(1), advance O(segment bytes + 1).
Each `PathSegment` contains an immutable span and half-open byte
offsets relative to the original path, including any leading slash.
No byte is copied. A segment survives cursor advance and drop, but
cannot outlive its source or survive a conflicting mutation.

Check stdlib splitting and span addresses over 21,845 short inputs,
invalid characters and escapes, 65,536 slashes and retained segments
from a subslice. Two negative consumer builds on AMD confirmed that
borrowing from a local value into a longer origin and mutating a
source before using the view both fail at compile time.

For the [repeated paths](references.md#c23--path-segments), consume
the segment count at validation and total encoded length during
a separate walk. The [same timing protocol](#measurement-method)
at 4,096 repeats favored native scans on these inputs. The leading
dot rule is outside these timing fixtures.

| Operation | Intel | AMD |
|---|---:|---:|
| Check plain | 37300 (9) / 92900 (260) | 31300 (85) / 95200 (70) |
| Walk plain | 15900 (86) / 49200 (43) | 16700 (5) / 45400 (0) |
| Check escaped | 40900 (37) / 274000 (840) | 29600 (25) / 279000 (910) |
| Walk escaped | 17000 (8) / 37400 (210) | 15900 (0) / 34100 (10) |
