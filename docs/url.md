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
