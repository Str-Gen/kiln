# Hexadecimal floating-point text

[Implementation](../src/datastructures/hex_float.mojo) · [Boost.Charconv comparison](references.md#boostcharconv-hexadecimal-floats)

## E341 · Binary32 strings

`hex_float_string[width=1, upper=False](x)` returns
an owned ASCII string for a finite `Float32`.
Infinity and NaN raise `HexFloatError.nonfinite()`.
There are no borrowed results or input mutations.
The format has an optional minus, a hexadecimal
significand and a signed decimal power of two.
There is no `0x` prefix. Uppercase affects the
hexadecimal letters and the `p` exponent marker.

| Value | Output |
|---|---|
| Negative zero | `-0p+0` |
| One | `1p+0` |
| Next value above one | `1.000002p+0` |
| Smallest positive subnormal | `0.000002p-126` |
| Largest finite magnitude | `1.fffffep+127` |

Read the sign separately from the eight exponent
bits. A normal leads with 1 and uses the field minus
127. A nonzero subnormal leads with 0 and uses −126.
Zero keeps its sign and uses exponent zero. Append
one zero bit below the 23 fraction bits to get six
hexadecimal positions. Removing complete low zero
nibbles changes no value. Preserve leading zeros
after the point and omit the point if no fraction
remains. This is the shortest exact fraction under
these fixed exponent conventions.

The sign, leading digit, optional point and six
fraction digits, exponent marker, sign and three
decimal digits occupy at most 14 bytes. Conversion
takes O(1) work and space for this fixed type.
Choose width 1, 4 or 8 as a maximum digit group.
A shorter field can fall back to four or one lane.
The pinned standard library's integer `hex` is used
for independent digit checks. Its ordinary floating
formatting has a different grammar.

Run `pixi run test-hex-float32` for the
[exponent and arithmetic model](../tests/test_hex_float32.mojo)
and `pixi run example-hex-float32` for
[adjacent values](../examples/hex_float32.mojo).

## E342 · Binary64 strings

The same `hex_float_string` accepts a `Float64`.
Select the unsigned word, masks, bias and output
capacity from the input dtype at compile time. The
eleven exponent bits now have bias 1023, and the
52 fraction bits already make thirteen hexadecimal
digits. The minimum exponent for a nonzero subnormal
is −1022 under this convention. The largest possible
text uses 22 bytes, including both signs. The same
finite restriction, ownership, case controls, width
choices and O(1) bounds apply.

For example, the adjacent values around one are
`1.fffffffffffffp-1` and `1.0000000000001p+0`.
The least negative nonzero magnitude prints as
`-0.0000000000001p-1022`. Preserving its zero
leading digit is essential to the value.

Run `pixi run test-hex-float64` for the
[binary64 checks](../tests/test_hex_float64.mojo)
and `pixi run example-hex-float64` to
[inspect a stored tenth](../examples/hex_float64.mojo).

## E343 · Bounded output

`format_hex_float[width=1, upper=False](x, dst)`
writes the identical ASCII text into the start of
a borrowed mutable byte span and returns the byte
count. Leave all remaining bytes untouched. There
is no terminator or retained reference.

First classify the input and calculate the exact
length, including any minus sign. A nonfinite value
raises `nonfinite()`. For a finite value an empty
or short buffer raises
`HexFloatError.buffer_too_small(required)`. Both
errors leave every byte untouched. Once admitted,
the writer only fills slices of the computed length
and performs no further checks that can fail. The
fixed-precision operation uses O(1) work, O(1)
scratch and no output allocation.

Run `pixi run test-format-hex-float` for
[capacity and guard checks](../tests/test_format_hex_float.mojo)
and `pixi run example-format-hex-float` for
[writing into a buffer](../examples/format_hex_float.mojo).
