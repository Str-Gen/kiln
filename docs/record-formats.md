# Record formats

[Source](../src/datastructures/record_formats.mojo) ·
[example](../examples/record_formats.mojo) ·
[tests](../tests/test_record_formats.mojo) ·
[driver](../benchmarks/record_formats.mojo)

Run `pixi run test-record-formats` and `pixi run example-record-formats`.
Follow the [verification protocol](horizon.md#verification-method).
Report median ns per operation (MAD) on CPU 3, seven batches
after two warmups. Alternate two fixtures prepared before timing.
Memory counts exclude allocator overhead. Delivery callbacks borrow
their records only for the duration of a call. A saved copy owns
its fields. No callback or source chunk is retained by a reader.

## C85 · Quoted CSV input

Feed `CSVReader` arbitrary bytes with a nonthrowing callback
and finish once. Each `CSVRow` has its absolute `start`, ordered
`fields` and exact `ending`. A `CSVField` stores its original
start, including any opening quote, and unescaped bytes. Comma
separates fields. No trimming, backslash escapes or UTF-8 check.
Empty input emits nothing. A blank physical line has one empty
field. A trailing comma starts an empty field and a trailing
break creates no extra row.

Use [C80](stream-text.md#c80--lossless-line-reader) for physical
lines. Inside quotes restore each original CR, LF or CRLF.
Outside quotes terminate the row. After an opening quote, copy
ordinary bytes until a quote. That quote either closes the field
before a comma or break, or pairs with another quote and yields
one literal quote. Thus every delivered field has an unambiguous
original interval. Preserve already delivered rows on failure
and suppress all subsequent deliveries, including in the same
chunk. Report absolute offsets for a quote inside an unquoted
field, junk after closing, or EOF in quotes. Detection can wait
for a physical line ending or finish. Reset reopens at zero
after closure or failure.

For b bytes over c feeds total time is O(1+b+c) plus callbacks.
One feed may process a pending line. Buffer the longest physical
line, pending fields and their bytes. Retained capacity is
O(1+largest record), which may span the entire input. Saved
copies cost O(1+fields+bytes). Reset can destroy all pending
fields. Reader moves and initialization cost O(1).

A separate complete-input parser consumes entire quoted fields
by lookahead. Check every split of 3,906 words over a, quote,
comma, CR and LF through length five, plus malformed and
multiline fixtures, comparing exact payloads, starts, breaks
and errors. Compare plain fields with pinned `split(",")`.
No matching Boost streaming reader was identified.

At 4,097 rows, whole feeds had lower medians for all three
shapes. They won 10/12 groups overall. Seven-byte chunks won
on one plain row and one row of empty fields. Intel is pending.

| Fixture | AMD whole | AMD seven bytes |
|---|---:|---:|
| Plain | 1.6e+05 (5e+02) | 1.91e+05 (3.5e+02) |
| Multiline | 6.08e+05 (3.9e+02) | 6.57e+05 (8.1e+02) |
| Empty fields | 8.8e+04 (5.8e+02) | 1.04e+05 (1.8e+02) |
