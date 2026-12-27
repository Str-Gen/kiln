# Formatting text

[Patterns](../examples/positional_format.mojo) · [Numbers](../examples/integer_field.mojo) · [Quotes](../examples/quoted_field.mojo) · [Joining](../examples/write_join.mojo) · [Review](f-series/review-wave34.md)

## Reusable patterns

`PositionalFormat(pattern)` owns and parses a UTF-8 string. A reference
such as `%2%` inserts the second value. Write `%%` for one literal percent.
Use decimal indices starting at one, without leading zeros. Every other
character is literal. Indices may repeat or skip earlier positions.

```mojo
from datastructures import PositionalFormat


def main() raises:
    var plan = PositionalFormat("%2% used %1%%% of %2%")
    print(plan.format(25, "disk"))  # disk used 25% of disk
    var buffer = String("today ")
    plan.format_to(buffer, 60, "memory")
    print(buffer)  # today memory used 60% of memory
```

`argument_count()` is the largest index, or zero. Supply exactly that
many `Writable` values. Both operations check arity before output and
render each value once, including unused values. `format` allocates a
fresh result of the measured size. `format_to` appends to a caller's
`Writer` and retains no references. Plans are reusable and copyable.

Preparation takes linear time and at most linear space in pattern
bytes. One large index takes one slot in the plan. Expansion takes
time proportional to the piece count, argument rendering and emitted
bytes, plus any writer costs. Scratch holds the rendered arguments.
`FormatError` identifies malformed markers and overflowing indices by
zero-based byte position. Arity errors carry expected and actual
counts. `format` rejects a result too large for a terminated string.

## Integer fields

Use `integer_field(Int64(-42), width=6, zero_pad=True)` to get
`-00042`. Signed and unsigned scalar integers of 8 to 64 bits
use bases 2 through 36. Defaults are decimal, lowercase letters,
no positive sign and no padding. `upper=True` selects uppercase.
`show_plus=True` includes zero. A minus sign applies in every radix.
There is no base prefix.

Width is a minimum including any sign. Spaces precede the sign,
while zero padding follows it. Use `limit` to bound allocation for
untrusted widths. An invalid radix, negative width, or required length
above the limit raises `FormatError` before output allocation. The
result must leave room for a trailing zero. Work and output storage
are linear in the actual field length with constant scratch.

## Quoted fields

`quote_field` surrounds the input with delimiters and puts one
escape before each delimiter or escape in the input. The defaults
are double quote and backslash. Both markers must be distinct
single ASCII characters. UTF-8, separators and embedded zero bytes
round-trip without interpretation. `unquote_field` consumes exactly
one quoted field and rejects missing quotes, unknown escapes and
trailing bytes. Errors carry the first offending byte position or
the end position for a missing final quote.

Both operations take linear time and at most linear output space.
`quote_field[1]` counts escapes one byte at a time. Widths 8, 16,
32 and 64 count complete groups and finish with the same scalar
tail. The default uses the native byte width capped at 64.

## Writing a sequence

`write_join(writer, values, delimiter)` uses a fresh iterator.
`write_join_iter(writer, items, delimiter)` consumes an existing
iterator from its current position. Elements implement `Writable`.
Insert the delimiter between neighbors only. An empty sequence
leaves the writer alone. One pass takes constant extra space
beyond iteration, element rendering and writer storage. No value
or writer is retained. The standard library's `String.join` is
also useful when a new string is the desired result.
