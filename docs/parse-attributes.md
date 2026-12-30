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
