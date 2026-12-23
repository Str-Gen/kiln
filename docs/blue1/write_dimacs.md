# D108 · Canonical DIMACS flow writer

[Example](../../examples/write_dimacs.mojo) · [Native contracts](../../tests/test_write_dimacs.mojo)

`write_dimacs(flow)` borrows a [DimacsFlow](read_dimacs.md)
and returns an independent String. Validate graph sizes, distinct
terminals, all endpoints and nonnegative capacities before
emitting any text. No empty graph is valid. Two distinct
terminals with zero arcs are valid. Invalid inputs raise.

Write the header, source, sink and input-order arcs with one
ASCII space between fields and one LF after each record. Omit
comments, extra whitespace and leading zeros. Add one to validated
IDs, which are strictly below the graph limit. Preserve zero
capacities, loops, duplicates and input order. This exactly
inverts D107 on validated records. Formatting a parsed input
canonicalizes its text.

Each Int or nonnegative Int64 has at most 19 decimal digits.
Allow 128 bytes for the header and terminals and 62 per arc.
The maximum-flow arc limit is Int.max divided by four times
the size of a residual arc, so this maximum output length fits.
Use pinned String.write with geometric growth. O(1+output bytes)
time and space including the returned String. Tests compare
literal canonical records, 2,080 generated round trips, terminal
and endpoint errors, full capacity and the solved flow.
See [comparison](horizon.md#d108).
