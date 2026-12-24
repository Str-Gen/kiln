# Hexadecimal bytes

[Example](../examples/hex_codec.mojo) · [Code](../src/datastructures/hex_codec.mojo) ·
[Tests](../tests/test_hex_codec.mojo) · [Benchmark](../benchmarks/hex_codec.mojo)

Use `hex_encode(data)` to turn bytes into an owned lowercase ASCII String.
Each byte gives exactly two digits, most significant nibble first. For
example, bytes 0 and 254 produce `00fe`. Use `hex_encode[16, True]`
for uppercase and 16 bytes at a time. No prefix, separators or locale
rules are involved. `hex_decode(text)` accepts either case, even within
a single pair, and returns a fresh `List[UInt8]`. Pass a byte span or
`text.as_bytes()`. Empty input gives an empty result in either direction.

Both functions borrow only during the call. They leave the source
unchanged. A failed operation returns no partial result. The public
`HexError` cases have the following meanings.

| Case | Condition |
|---|---|
| `length_overflow()` | Twice the input byte count would exceed Int.max |
| `invalid_digit(i)` | First byte outside 0–9, a–f and A–F, including a space, NUL or a prefix letter x |
| `incomplete_byte(i)` | Valid final digit at position i with no partner |

Offsets start at zero in the supplied span. An invalid final digit takes
precedence over the incomplete pair. For example, `0ag` fails at 2 as
an invalid digit, while `0af` fails at 2 as an unpaired digit.

## Blocks and tails

Width 1 selects scalar processing. Widths 2, 4, 8, 16 and 32 each
handle that many binary bytes. The encoding loop widens lanes to UInt16,
packs the high and low nibbles into adjacent bytes in native memory
order and maps both digits to ASCII. Each pair writes two initialized
ASCII bytes into a fixed-length string. The inverse loop classifies
2w bytes, pinpoints the earliest bad position only in a failing block,
and combines pairs into w bytes by the inverse shift and mask. Both
loops leave the final incomplete group to the scalar implementation.
Full groups use byte-aligned addresses. No access crosses the span.

After k pairs, the first 2k text bytes correspond to exactly the first k
binary bytes. Each iteration preserves that invariant independently for
each pair. This is the loop-invariant method of CLRS, fourth edition,
chapter 2. Total time is O(n), including allocation, for n input bytes.
Output occupies 2n bytes on encode or floor(n/2) bytes on successful
decode plus container metadata. Scratch at a fixed width is O(1).

The [shared classifier](../src/datastructures/_ascii_digits.mojo) maps
ASCII alphanumeric bytes to values 0–35 and all other bytes to 255.
Hex, URL escapes, UUIDs and JSON escapes accept only values below 16
and report their own contextual errors. The standard `hex` function
formats a single number. The native suite uses that function with an
empty prefix and explicit zero padding to check every two-byte input.

See the [Boost.Algorithm procedure](references.md#byte-text-panels)
and [wave review](f-series/review-wave02.md).
