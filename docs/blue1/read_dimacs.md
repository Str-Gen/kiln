# D107 · Bounded DIMACS flow reader

[Example](../../examples/read_dimacs.mojo) · [Native contracts](../../tests/test_read_dimacs.mojo)

Call `read_dimacs(text, max_vertices, max_edges, max_bytes)`
on a borrowed UTF-8 StringSpan. Limits are optional nonnegative
Ints, defaulting to Int.max. Set smaller budgets for untrusted
sizes. Size checks also enforce the [max_flow](../maximum-flow.md)
graph limits and require room for the line after the input.
The returned `DimacsFlow` owns its `vertex_count`
and zero-based terminal IDs `source`, `sink` and an independent `edges`
List of CapacityEdge records in input order. Vertex count is
the number of vertices. Constructing the record directly does
not validate it.

## Accepted records

1. A single `p max V E` header with V at least two and E
   nonnegative.
2. Exactly one `n id s` and one `n id t` record in either
   order, with distinct terminals.
3. Exactly E records of the form `a from to capacity`. Preserve
   zero capacities, self-loops, parallel and antiparallel arcs.

Use decimal ASCII digits, allowing leading zeros. Every vertex
ID must be in [1,V] before subtracting one. Capacities fit
nonnegative Int64. Spaces and tabs separate tokens. Accept LF,
CRLF and a final unterminated record. Ignore blank lines and
lines whose first token is `c`. Unknown records, extra fields,
signs, overflow, empty input and missing records raise with
a one-based line number. Report the next line at premature EOF
and line one for global limits. No partially parsed result escapes.

The scanner bounds every token by its physical line. A new
digit d fits exactly when the previous value is at most
floor((Int.max−d)/10). Reject out-of-range digits before this
subtraction. Consume each byte a bounded number of times.
Time O(1+input bytes), O(1) scratch apart from growing the
returned List. Only actual complete arc fields cause appends.
No reserve based on untrusted declarations. Pinned StringSpan
and ImmSpan provide checked byte access. Tests check line
locations, extreme decimal values, zero arcs, counts, comments,
loops and known flow optima. See [comparison](horizon.md#d107).
