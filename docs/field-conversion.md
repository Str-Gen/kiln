# Converting whole byte fields

Use a field converter after splitting a record. Pass an immutable byte
span. Each call accepts a whole field, returns owned data and retains no
view. For a number followed by units, use the [integer](integer-text.md)
or [decimal](decimal.md) prefix parser to locate the suffix.

| Example | What it shows | Focused test |
|---|---|---|
| [Integers and flags](../examples/lexical_integer.mojo) | Read a signed decimal and check a Boolean | `pixi run --locked test-lexical-integer` |
| [Finite real](../examples/lexical_real.mojo) | Scientific output and complete consumption | `pixi run --locked test-lexical-real` |
| [Conversion policy](../examples/field_converter.mojo) | Trim whitespace and choose a fallback | `pixi run --locked test-field-converter` |
| [Columns](../examples/convert_column.mojo) | Keep missing entries or require every conversion | `pixi run --locked test-convert-column` |

## F089 · Integers and Booleans

`IntegerField[.int32]()` reads base ten with at most one leading
`+` or `-` and at least one ASCII digit. Leading zeros are allowed.
Choose a signed or unsigned 8, 16, 32 or 64 bit type. Unsigned
conversion follows Boost.LexicalCast. Check the magnitude against
the unsigned maximum first, then negate modulo 2 to the bit width.
For `UInt8`, `-1` becomes 255 and `-256` fails. Eight-bit outputs
are numbers. The optional second type parameter selects a digit
scan width of 1 (default), 8, 16 or 32.

`BooleanField()` accepts signed zero or positive one, with optional
leading zeros. `-00` is false and `+001` is true. `-1`, `2` and `true`
fail. All converters here are locale independent. Whitespace, NUL
and digit separators count as ordinary bytes.

## F090 · Reals

`RealField()` adds a leading plus option to the [finite decimal
grammar](decimal.md#c13--parse-a-prefix) and requires full consumption.
Round once to nearest binary64, ties to even. Preserve signed zero
and subnormals. Reject NaN, infinity, overflow and any nonzero value
that would round to zero.

`format_scientific(value)` returns an owned ASCII string of at most
24 bytes. Use the [shortest round-trip digits](decimal.md#c14--shortest-round-trips),
one digit before the point, lowercase `e` and a signed exponent of
at least two digits. Omit the point for one significant digit.
The zeros are `0e+00` and `-0e+00`. Nonfinite input raises
`DecimalError.nonfinite()`. This operation takes bounded time and
space for binary64.

## F091 · Retrieval and policies

Implement `FieldConverter` with an associated `Output` conforming to
`Copyable` and `Deinitable`. Its `convert` method raises `FieldError`.
Each of the three convenience methods calls `convert` once.

| Call | On failure |
|---|---|
| `reader.convert(bytes)` | Raise the original typed error |
| `reader.try_convert(bytes)` | Return `None` |
| `reader.value_or(bytes, value)` | Return the already evaluated value |
| `reader.value_or_else(bytes, make_value)` | Invoke the nullary fallback once and return its result |

`FieldError.invalid_syntax(i)` points to a missing or invalid required
byte. `trailing_bytes(i)` points past the valid prefix.
`out_of_range(i)` counts all bytes of an unrepresentable numeric
prefix and takes precedence over a suffix. Offsets are zero based
and may equal the field length. For example, `12e+` gives a trailing
suffix at 2 and `+.` has a missing digit at 2.

`TrimmedField(reader)` owns a copyable converter. It trims ASCII
space and bytes 9 through 13 on both sides, then translates any error
back into offsets in the original field. An all-space field has an
empty remainder at its end. The built-in readers and trimming adapter
take O(n+1) time for n bytes and constant scratch. Account separately
for work, allocations or side effects in user code.

## F092 · Columns

Pass `data`, a span of half-open `ByteRange` values and a converter
to `convert_column` or `require_column`. Both borrow the inputs for
the call. Empty, duplicated, overlapping or reordered ranges are
valid. Check output size, then check every range in order before
calling the converter. A size overflow raises `ColumnError.size_overflow()`.
An invalid range raises `ColumnError.invalid_range(i)` at its first
index, even if an earlier field would have failed conversion.

`convert_column` returns a list of optionals in input order.
`require_column` returns all values or raises
`ColumnError.conversion(i, error)` at the first failed field with
its field-relative error. No partial list escapes. Prior callbacks
can have side effects. For k ranges, allow O(k+1) work and output
storage beyond the conversions. Overlapping ranges count their bytes
on each visit.

See the [comparison and timing notes](f-series/review-wave23.md).
