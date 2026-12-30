# Typed byte parser attributes

Use these rules with the [byte parser](byte-parser.md). Input is a
borrowed immutable byte span or the UTF-8 bytes of a StringSpan.
Offsets count bytes, including NULs and individual bytes inside UTF-8.
The pinned standard library supplies Optional, Tuple, List and span
slicing. It has no matching grammar engine. See the [Boost.Parser
protocol](references.md#boostparser-attributes).

## F277 · Capture and decode

`byte_capture(parser)` takes ownership of a ByteParser. On each
successful match it produces an independent half-open ByteRange in
coordinates of the input. The offsets survive dropping the source.
Use them only with the corresponding bytes. Empty successes, including
at the end of empty input, have equal endpoints.

For typed values pass a second argument conforming to ByteDecoder.
Declare Value and implement decode(data, hit). The decoder owns any
policy state and borrows the original bytes only during the call.
A successful recognition calls it exactly once, even if an enclosing
rule later fails. It can return a move-only value or raise a
ByteParserError. No decoder runs for a failed recognition. Keep
side effects local when rollback matters.

An AttributeParser is also a ByteParser. Its associated Attribute
type can be any movable, destructible type. Implement read(data, start)
for a valid position. Return an AttributeResult with a ByteParse
result and an Optional value, present exactly on success. A success
at end e can be constructed with AttributeResult[T].match(e, value).
For a mismatch use AttributeResult[T].miss(failed_parse). The default
step method drops any attribute after validating the result. Thus
an attributed rule also works in existing recognition and search APIs.

`parse_attribute(p, data, start=0)` returns this result without mutating
the input. Test it as a Bool. On success use value.value() to borrow
the attribute or value.take() to move it out once. This empties the
optional and leaves the original diagnostic unchanged. With entire=True,
a successful prefix that stops early becomes end_of_input failure
at that position and its attribute is destroyed.
`parse_attribute_next(cursor, p, data)` accepts the same entire option
and changes the integer cursor only on success. Invalid entry positions
raise invalid_start. Out-of-bounds reported positions or inconsistent
attribute presence raise invalid_result. A mismatch or error leaves
no partial attribute with the caller.

Composition owns the child and decoder. Capture adds constant work
and space beyond the attempted parser, projection, attribute storage
and their move and drop costs. Calls are statically dispatched.

## F278 · Tuples and branch rollback

`attribute_sequence(a, b, ...)` owns zero or more AttributeParsers.
Attempt each parser once, in order, at the end of its predecessor.
Success returns a Tuple containing one value per rule. It preserves
repeated types and nested tuple boundaries. An empty sequence
succeeds at the start with an empty tuple. An empty child match
is allowed since this rule has a finite number of children.
On the first mismatch return just that child's failure. An error
propagates. Neither case publishes earlier values.

A compile-time map of the parser types gives the attribute types
and a parallel tuple of Optional slots. Exactly the successful
prefix is initialized at any failure. A successful sequence moves
those slots into the output tuple in index order. No attribute
needs to be copyable or default constructible. Setup and match
overhead are O(k) for k children, plus their moves and attempted
work. Scratch holds at most k attributes and the index cursor.

`attribute_first(a, b)` takes two rules with the same attribute type.
It owns both. Return the first success, including an empty one.
Only after a mismatch try b at the original position. When both
fail, return the farther failure, with ties left. Errors propagate
immediately. A later entire-input check never retries a branch.
Cost is O(1) beyond moves, drop costs and attempted rules. Neither
combinator retains the input or reverses decoder side effects.

## F279 · Optional fields

`attribute_optional(parser)` owns a rule and attempts it once.
On a child success it returns a present Optional holding that
attribute and keeps the child's end. A failed requirement becomes
a successful absent Optional at the original start, even if the
child had inspected later bytes. A child error propagates.
A child that matched zero bytes is present, including at the
end of empty input.

The enclosing AttributeResult still has its own optional value.
Check that result before borrowing the field. For example, an
absent field followed by unconsumed input fails an entire match.
No later mismatch retries a previously successful optional as
absent. Setup and parsing add constant overhead beyond moves,
the child call and space for one optional attribute.

## F280 · Repeated attributes

`attribute_repeat[width](parser, minimum=0, maximum=Int.max)`
owns a child. Require 0 ≤ minimum ≤ maximum, otherwise raise
invalid_count. Return one List of owned attributes in input order,
including one tuple or optional per match when used with those rules.
A zero maximum gives an empty list without a child call. Empty input
otherwise follows the same rules as any other position.

An attempt begins at the last committed end. A mismatch before
the minimum returns the failed diagnostic and destroys the matched
prefix. Thereafter it ends the run at its previous position.
Stop at maximum without another attempt. Child errors propagate.
Any attempted empty success raises no_progress, even when minimum
is zero. A later rule or entire match cannot shorten the list.

After k matches the first k entries own exactly those k results
and the cursor has advanced by at least k. Thus for b bytes left,
there are at most min(maximum, b+1) attempts. Work is the sum of
attempted costs plus amortized O(1+k) list operations, including
moves and drops at their actual costs. Result or rollback storage
holds O(1+k) attributes beyond the child scratch space.

Width one calls every child in order. Other byte parser widths
(8, 16, 32, 64, default target width capped at 64) can specialize
a direct raw capture of ByteBetween or ByteClass. These two rules
are pure one-byte tests. Use the existing bounded repetition scan
and form exactly one adjacent unit range per successful byte.
Only a successful run allocates the list buffer in that path.
All custom projections, nested rules and other parsers retain
sequential calls and errors at every width.
