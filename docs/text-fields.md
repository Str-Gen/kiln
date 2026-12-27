# Paths and selected fields

[Write a path](../examples/quote_path.mojo) with
`write_quoted_path[width](writer, text)`. This emits a pair of double
quotes and escapes every double quote and backslash. A writer can
receive the spelling directly alongside other text. Unicode, whitespace
and NUL are preserved. No filesystem operation occurs.

[Read one field](../examples/read_quoted_path.mojo) with
`read_quoted_path(text, start=0)`. The result owns `text` and gives
the absolute byte index `next`. Start at a UTF-8 character boundary.
Skip ASCII space and bytes 9 through 13. A leading double quote
opens a quoted field where a backslash escapes any following character.
The closing quote ends the field immediately. A bare field ends before
whitespace and treats backslashes literally. For a strict complete
field with restricted escapes use `unquote_field`.

`QuotedPathError` reports an invalid starting byte, a missing field
after whitespace, the offset of a dangling escape or the end of input
when a closing quote is missing. Both operations run in time linear
in the spelling they consume. They retain no references.

## Byte lists

[Erase one occurrence](../examples/erase_nth.mojo) with
`erase_nth[width, fold_ascii](data, pattern, index)`. Zero selects
the first disjoint match from the left. Minus one selects the last
from the right. For example, removing `aba` from `ababa` leaves
`ba` from the left and `ab` from the right. An empty or missing
pattern returns an independent copy. Folding is off by default and
affects only ASCII letters during comparison. The input spans may
overlap. The result preserves all untouched bytes.

[Join selected fields](../examples/join_if.mojo) with
`join_bytes_if(fields, separator, accept)`. The predicate receives
each byte list once in order. Even an empty accepted field gets its
separator when it has a neighbor. No selected fields yield an empty
list. Length overflow raises `TextError.size_overflow` after selection.
All output is independently owned.

The writer and erasure support widths 1 (default), 8, 16, 32 and 64.
[Complexity, reference cases and timings](f-series/review-wave49.md)
