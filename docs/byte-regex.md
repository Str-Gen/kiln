# Byte regular expressions

Use `ByteRegex` for regular languages over arbitrary bytes, including
NUL. Text overloads use the underlying UTF-8 bytes. For example, two
dots match the two bytes of π. For Unicode scalar wildcards use the
[whole-string matcher](search-replace.md). For exact byte sequences
see [literal search](byte-search.md).

| Task | Example | Focused test |
|---|---|---|
| F101 | [Compile a pattern](../examples/byte_regex.mojo) | `pixi run --locked test-byte-regex` |
| F102 | [Match an entire input](../examples/regex_match.mojo) | `pixi run --locked test-regex-match` |
| F103 | [Locate disjoint hits](../examples/regex_search.mojo) | `pixi run --locked test-regex-search` |
| F104 | [Replace matched bytes](../examples/regex_replace.mojo) | `pixi run --locked test-regex-replace` |

For numbered subexpressions, optional spans and checked replacement
references see [capture operations](regex-captures.md). These use the
same whole-match ordering. Written order breaks ties between capture
paths.

## Pattern language

`ByteRegex(pattern)` takes a `StringSpan` or `ImmSpan[UInt8, _]`.
Compilation owns all information required by later calls. A copy
also survives the original. Queries borrow the compiled expression
and input for one call. Only offsets and owned output escape.

| Construct | Meaning |
|---|---|
| Ordinary byte | Match that value exactly |
| `.` | One arbitrary byte, including LF or NUL |
| `^` and `$` | Beginning and end of the entire input span |
| `[abc]`, `[a-z]`, `[^a-z]` | A set, an inclusive byte range, a complemented set |
| `(ab)` | A [numbered group](regex-captures.md) |
| `(?:ab)` | A [noncapturing group](#f385--noncapturing-groups) |
| `*`, `+`, `?` | Zero or more, one or more, zero or one |
| `ab` | Concatenation |
| `a\|b` | Alternatives competing for the longest outer match |

Repetition binds most tightly, then concatenation, then alternation.
Escape punctuation with a backslash. Use `\xHH` for exactly two
hexadecimal digits, or `\t`, `\n`, `\v`, `\f` and `\r` for bytes 9
through 13. In Mojo string literals double each pattern backslash.

`\d` means ASCII digits, `\w` ASCII letters, digits and underscore,
and `\s` bytes 9 through 13 plus space. Uppercase variants complement
the set. These escapes also work inside brackets. Only single bytes
can be range endpoints. Use `-` at an edge or escape it. Escape `[`
and `]` when used as members. Inside a class `^` negates only at the
very beginning. A dot in a class is literal.

The empty pattern matches at every boundary. Groups and alternatives
must contain a term. Quantify a single atom or a group. Directly
quantifying an anchor or stacking quantifiers is invalid. [Counted repetition](#f388--counted-repetition) requires an
explicit state budget. The grammar omits lazy repetition, pattern backreferences,
lookaround, inline flags, locale processing and POSIX named classes.

## Searching and replacing

`full_match(data)` checks the whole span. `find_first(data, start=0)`
returns an optional half-open `ByteRange`. The earliest start wins,
then the furthest end. On `abc`, the expression `a|abc` returns
`[0,3)`. The optional start is an absolute byte offset. It leaves the
anchor positions unchanged. An offset outside `[0,n]` gives no match.

`find_all(data, start=0)` returns an owned list in input order.
Resume at the previous end. The next match must end strictly later.
That allows adjacent nonempty hits and skips an empty match directly
after another hit. For `a*` on `baab` the ranges are `[0,0)`,
`[1,3)` and `[4,4)`. An empty input still permits one empty hit.
This follows the POSIX iteration rule in Boost.Regex.

`replace(data, replacement, first_only=False, limit=Int.max)` takes
two possibly overlapping byte spans. Use keyword arguments for the
two options. The result is a fresh `List[UInt8]`. Replacement bytes
have literal meaning, including dollar signs, backslashes and NUL.
The function never searches inserted bytes. An empty replacement
deletes matched bytes.

## Errors and bounds

`RegexError` reports offsets in the original pattern. `escape` names
a backslash, `bad_range` a hyphen, `bad_class` an opening bracket and
`group` an unmatched parenthesis. `empty_branch` names the offending
separator or closing parenthesis. `quantifier` and `unsupported` name
the offending byte. `invalid_limit()` rejects a negative output limit.
`too_large()` covers the pattern workspace bound and a result larger
than the limit. The result length is checked before allocating it.

For m pattern bytes, n input bytes and z output bytes, compile in
O(m+1) time and space over a fixed alphabet. Matching and search
take O((m+1)(n+1)) worst-case time. Full and first matches use O(m+1)
scratch. All hits and replacement use O(m+n+1) scratch. Replacement
adds O(z) time and space for the result. Plain nonempty literals use
the existing [Boyer–Moore matcher](byte-search.md) and linear scans.
See [Wave 26](f-series/review-wave26.md) for invariants, the tradeoff
between the two scan directions and the measured workloads.

Search over at least 64 bytes can skip gaps after two successive
empty frontiers. This avoids vector probes for isolated misses.
The entry closure follows all zero-width transitions, treating anchors
as always satisfied. A case-folded ASCII literal adds both spellings
to the set. If it reaches acceptance, a bracket or escape class, a wildcard or
more than three distinct literals, use ordinary scanning. Otherwise
every match must start with one of those literals in the direction
of the scan. Use a lane predicate to find the next candidate, working
backward from candidate ends when collecting all hits. No earlier
origin can cross the skipped gap because no consuming path survived.
This reuses the visit table and stack. The prepass costs O(m+1)
and the skipped regions are disjoint.

## F385 · Noncapturing groups

`(?:expression)` groups a nonempty expression for concatenation,
alternation and repetition without taking a capture number or
adding a replacement reference. The nearest enclosing numbered
group remains the parent of nested captures. Pattern positions
include every byte of the original spelling, including the
three-byte opener. The same empty-branch and unmatched-parenthesis
errors apply at the offending byte. Only this exact opener
introduces a noncapturing group.

The compiler pushes a frame carrying the nearest capture number
and emits no capture tags for this frame. Returning its completed
fragment preserves the expression language and branch priority.
Nesting stays iterative. Ownership, empty input, search order
and bounds follow the preceding sections and the
[capture rules](regex-captures.md).

## F386 · ASCII word boundaries

Outside a class, `\b` tests the boundary at the current position
without consuming input. It succeeds exactly when the byte on
one side is in `\w` and the other is not. ASCII letters, digits
and underscore are word bytes. Outside the complete input, use
nonword sentinels. An absolute search start never changes the
left neighbor. `\B` is the complement, so it matches on the
empty input. Non-ASCII UTF-8 bytes and NUL are nonword bytes.

Neither assertion can take a direct quantifier. Grouping and
capturing the zero-width result are allowed. The class grammar
still rejects these two escapes. For a literal backspace use
`\x08`. All matching passes test the original input at the same
absolute offset, including capture reconstruction. Each test
costs constant time and space. Empty hits use the normal disjoint
iteration rule, and failure leaves all borrowed inputs unchanged.

## F387 · ASCII case-insensitive patterns

`ByteRegex(pattern, ignore_case=True)` treats ASCII upper and
lowercase letters as equal, including literal bytes introduced
by hexadecimal escapes. The flag is keyword-only and false by
default for both constructors. Bracket ranges are interpreted
in the original byte order. Expand each positive class with the
opposite case of every ASCII letter present **before** applying
any complement. For instance `[^a-c]` excludes A through C too.
Escape syntax itself remains case-sensitive. Non-ASCII bytes,
whole-match ordering and word boundaries are unchanged.

The compiler builds membership masks for the affected literals
and classes in both programs. No lowercase copy of the input is
needed. Captured ranges, replacement references and unmatched
text refer to the original bytes. The fixed alphabet preserves
compilation, ownership and query bounds. Empty patterns continue
to match at every boundary.

## F388 · Counted repetition

A positive keyword `state_limit` on either ByteRegex constructor
permits greedy counts. `x{m}` matches exactly m copies, `x{m,n}`
from m through n copies and `x{m,}` at least m. Use nonnegative
ASCII decimal integers with no spaces. A leading zero is allowed.
An upper bound must be at least the lower bound. Counts bind to
one atom or group. Do not stack them with another quantifier or
apply them directly to anchors or word boundaries. Escaped braces
and braces inside character classes still denote literal bytes.

The default `state_limit=0` keeps the original uncounted grammar
and the unsupported brace diagnostic. A negative limit raises
`invalid_limit()`. With counts enabled, `bad_count(i)` points to
the opening brace of a malformed or descending count. A missing
operand or a stacked quantifier raises `quantifier(i)`. Decimal
overflow or an insufficient state budget raises `too_large()`.
No partial expression escapes on failure.

The limit counts compiled Thompson states in **each** direction,
including acceptance, atom and group states, alternatives and
forks. Even a zero count charges its original body, bypassing it
with an empty transition. Compile `a{2,4}` with at least seven
states, one for acceptance, four literals and two optional forks.
Keep the limit appropriate for the available memory. Allocator
failure follows the pinned collections.

A group is numbered once, independent of how many copies compile.
Repeated tags refer to the same group. The last participating
iteration supplies the span. A zero-count body never participates.
Whole-match preference, empty advances, original byte positions,
ownership and invalidation follow the existing rules. For m source
bytes and s emitted states, use O(1+m+s) compilation work and space
for the fixed alphabet. Replace m in query bounds by m+s. Comparisons
and captures do not expand the source expression at query time.
