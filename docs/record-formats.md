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
On Intel the [Boost.Regex adapter](references.md#c85--incremental-csv)
agreed on 4,000 valid rows and all 12,000 decoded fields.
The comparison covers complete records only and is pending
on AMD.

On both CPUs at 4,097 rows, whole feeds had lower medians for all three
shapes. They won 10/12 groups overall. Seven-byte chunks won
on one plain row and one row of empty fields.

| Fixture at n=4,097 | AMD whole | AMD seven bytes | Intel whole | Intel seven bytes |
|---|---:|---:|---:|---:|
| Plain | 1.6e+05 (5e+02) | 1.91e+05 (3.5e+02) | 1.62e+05 (4.8e+03) | 1.68e+05 (4e+02) |
| Multiline | 6.08e+05 (3.9e+02) | 6.57e+05 (8.1e+02) | 5.89e+05 (4.9e+03) | 6.21e+05 (3.8e+03) |
| Empty fields | 8.8e+04 (5.8e+02) | 1.04e+05 (1.8e+02) | 8.16e+04 (4e+03) | 1.07e+05 (3.2e+02) |

## C86 · Bounded CSV output

`CSVWriter(fields)` borrows a nonempty sequence for its lifetime.
Offsets are ignored. Quote precisely the fields containing a
comma, double quote, CR or LF. Double each embedded quote and
end the record with CRLF. Empty fields use zero bytes. One
empty field writes CRLF, so reject zero fields as ambiguous.

Before emitting each field, look ahead for a special byte.
Track the next source index and whether the next byte belongs
to quoting, payload, a separator or the final LF. Advancing
the input index on the first half of a doubled quote leaves
the second half pending. Likewise CR leaves LF pending.
Thus `write` can stop after any byte and resume with any
disjoint mutable span. Return the length of the written prefix.
An empty sink or completed row changes nothing. `done()` means
LF was written. Reset restarts the same borrowed row.

Use O(1) state and O(1) setup, reset, moves and status checks.
Each byte is scanned at most once for quoting and once for
output. A complete b-byte pass with c calls costs O(b+c),
though one call can scan the entire next field. No allocation
or destination borrow is retained. Test all 256 individual
bytes plus golden rows with empty ends, CRLF, Unicode, binary
data, consecutive quotes and spaces. Use all sink widths from
one to one beyond the result, interleave zero-width attempts,
check guard bytes and replay through C85. On Intel the
[Boost.Regex and Boost.Algorithm adapter](references.md#c86--bounded-csv-writer)
matched every byte for 1,000 triples at three sink widths.
This checks complete encodings and remains pending on AMD.

On AMD at all five sizes, whole
destinations won each of the three workloads. On Intel they won
12/15 groups. Five-byte destinations had lower medians on 17
quote-heavy bytes and on 257 and 65,539 bytes with a special
last byte. The 257-byte difference was under one nanosecond.

| Fixture at n=65,539 | AMD whole | AMD five bytes | Intel whole | Intel five bytes |
|---|---:|---:|---:|---:|
| Ordinary | 1.24e+05 (8.2e+02) | 1.6e+05 (1.2e+02) | 1.25e+05 (59) | 1.38e+05 (60) |
| Special last byte | 1.23e+05 (1.2e+02) | 1.6e+05 (75) | 1.39e+05 (70) | 1.38e+05 (92) |
| Many quotes | 1.17e+05 (30) | 1.73e+05 (50) | 1.38e+05 (1.2e+03) | 1.41e+05 (21) |

## C87 · Bounded INI sections

`parse_ini` reads a UTF-8 StringSpan into an owned nested
`Dict[String,Dict[String,String]]`. The empty section name
always holds root keys, even on empty input. Preserve empty
named sections. Treat case literally. Trim only ASCII spaces
and tabs around lines, keys, values and section names. Ignore
blank lines and lines beginning with # or semicolon after
trimming. A header must have a nonempty bracket-free name
inside brackets and nothing after it. Otherwise require a
nonempty key and split at the first equals sign. No inline
comments, quotes, escapes, interpolation or repeated sections.
Reject duplicate keys in a section, repeated headers and
collisions between root keys and section names.

All limits are inclusive and nonnegative. Check total bytes
(default 1,048,576) before [C80](stream-text.md#c80--lossless-line-reader).
Each physical line is buffered before checking its 65,536-byte
default limit excluding the terminator. Check syntax and
duplicates before the corresponding count limits (1,024 named
sections and 65,536 total entries). Report the first failing
line, one-based, for per-line errors. The local builder has
exactly one open dictionary and all preceding sections are
complete. Move it into place on a header or EOF. Keep root
keys separate until publication to avoid copying them on
each header. A failure prevents any dictionary escaping.
For b input bytes use O(1+b) expected time and storage,
O(1+b²) worst-case work under hash collisions. Names and
values use pinned String semantics and survive source changes.

Compare nested dictionaries generated for zero to 16 sections
with independently constructed keys and values. Cover bounded
counts, whitespace, case, malformed headers, root conflicts,
Unicode and physical line numbers. [Boost.PropertyTree](references.md#c87--bounded-ini)
matched 5,381 output and diagnostic rows per CPU on the common
dialect. Its parser can discard empty sections, accept trailing
header text and trim other whitespace.

For one entry on both CPUs Boost was faster in both layouts. The native
parser won the other six groups. Input and output construction
costs differ as described in the appendix.

| Fixture | AMD native | AMD Boost | Intel native | Intel Boost |
|---|---:|---:|---:|---:|
| Flat, one | 281 (0.94) | 195 (0.16) | 275 (2.1) | 203 (0.18) |
| Grouped, one | 352 (1.6) | 307 (1.3) | 349 (1.7) | 304 (2.9) |
| Flat, 1,025 | 8.7e+04 (2.4e+02) | 2.35e+05 (6e+02) | 9.11e+04 (1.6e+03) | 2.79e+05 (1.1e+03) |
| Grouped, 1,025 | 9.27e+04 (1.2e+02) | 1.89e+05 (1.4e+03) | 9.26e+04 (5.2e+02) | 2.14e+05 (6.4e+02) |

## C88 · JSON Lines

`JSONLinesReader(max_depth=128)` accepts arbitrary byte chunks.
Use [C80](stream-text.md#c80--lossless-line-reader) to find LF
and CRLF. Reinsert lone CR into the pending payload, since it is
JSON whitespace outside strings and never a line separator here.
Finish parses a nonempty unterminated tail, then closes. Empty
input and a final LF create no extra record. Empty physical
records fail. Reset discards pending bytes, retains the maximum
depth and restarts numbering.

Each `JSONLine` carries a one-based number, absolute byte start,
termination flag and exactly one of `document` or `failure`.
Use a fresh [JSONDocument](json.md) per payload with duplicate
rejection and lexeme preservation. Errors are record-relative.
Add the start to recover stream byte positions. No syntax error
can consume a subsequent record. Only negative depth, byte-offset
overflow or use after closure fails the stream API. A copy of
a delivered line owns the document. For n bytes in c feeds the
expected time is O(1+n+c) plus callbacks. Pathological dictionary
collisions can raise this to O(1+n²+c). Retain O(1+largest record)
storage. A single record can be the entire stream.

`JSONLineWriter(document)` borrows the document and delegates
the compact body to C19. Control bytes inside strings are escaped.
Write exactly one LF after the body, even if it filled the last
sink exactly. `done()` requires this LF. Empty sinks or further
writes leave storage unchanged. Preserve all bytes beyond the
returned count. Reset rewinds. Use documents with unique keys
to round-trip through the default reader. Writing b bytes over
c calls takes O(b+c) time and O(1+depth) storage.

Test every split against an independent LF scan and complete
per-record parse. Include BOM, bad UTF-8, duplicate names, depth,
consecutive failures, lone CR and a missing final LF. Check all
sink widths and guards against a literal compact record. The
[Boost.JSON adapter](references.md#c88--json-lines) agreed on
57,310 metadata and byte rows per CPU over the common dialect.

For 1,025 records whole feeds plus the larger sink won both
workloads on each CPU. They won all eight AMD groups and
seven Intel groups. On one valid record the Intel medians
differed by less than two ns. Both full suites passed 675
tests plus three additional runners.

| Fixture at n=1,025 | AMD whole | AMD chunked | Intel whole | Intel chunked |
|---|---:|---:|---:|---:|
| Valid | 3.12e+05 (1.9e+03) | 3.3e+05 (6.3e+02) | 3.26e+05 (5.2e+02) | 3.42e+05 (2.8e+03) |
| Mixed | 2.47e+05 (5.4e+02) | 2.64e+05 (5.7e+02) | 2.57e+05 (1.1e+03) | 2.69e+05 (1e+03) |
