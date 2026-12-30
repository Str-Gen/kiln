# XML and ordered property trees

The UTF-8 subset follows [XML 1.0, fifth edition](https://www.w3.org/TR/REC-xml/)
for characters, references, line endings and quoted attributes.
Do not declare or expand other entities. No files, network access,
DTDs or namespace resolution enter these operations. Names, including
prefixes, are compared by exact UTF-8 bytes.

## F313 · Decode character and entity references

`unescape_xml[width=1, attribute=False](text)` borrows a valid UTF-8
StringSpan for the call and returns an independent String. Empty
input returns empty text. Recognize amp, lt, gt, quot and apos
with their ampersand and semicolon delimiters and decimal or
lowercase-x hexadecimal character references. Decode once, so
`&amp;lt;` becomes `&lt;`. All referenced characters must be valid
XML characters, including those from numeric references.

A literal CR or CRLF becomes one LF. In attribute mode each resulting
literal tab or line break becomes one space. Referenced whitespace
keeps its value. This operation does not choose a surrounding quote
or remove delimiters. Reject literal less-than in either context
and literal `]]>` outside attributes. An encoded less-than is fine.

`XMLError.reference` points to the source ampersand of a malformed,
unknown or forbidden reference. `character` points to the first
byte of a forbidden literal. `markup` points to the first byte
of a forbidden delimiter. Offsets count bytes from zero.

Choose a power-of-two scan width from one to 64. One uses the scalar
loop. Larger widths retain ordered matching lanes, skip hits already
consumed by a reference or CRLF, and handle a final short block
without reading past it. At each step the result is the normalized
prefix before the next unexamined byte. A reference consumes through
its semicolon or fails, with the numeric accumulator bounded by
0x10FFFF before the next digit. Every chunk advances and expansion
never exceeds source bytes. Time and result storage are O(1+b) for
b input bytes with O(1) auxiliary space for fixed width.

[Example](../examples/xml_entities.mojo) · [Tests](../tests/test_xml_entities.mojo)

## F314 · Borrow XML tokens

`XMLLexer(source)` borrows UTF-8. Copying a lexer forks its position.
`next[width]()` returns the next `XMLToken` or None on empty or
exhausted input. A failed pull leaves the position unchanged. Keep
the source live and stationary through its last token or slice.
Each token has half-open byte bounds `start` and `end`, plus `name`,
`raw` and the absolute byte index `raw_start`. Absent fields are
empty spans. The following table uses `XMLTokenKind` cases.

| Kind | Source | Name | Raw |
|---|---|---|---|
| declaration | Initial XML declaration, optional after a UTF-8 BOM | | Whole declaration |
| opening | Less-than and element name | Element | |
| attribute | Name through closing quote | Attribute | Value without quotes |
| end_open | `>` | | |
| empty_end | `/>` | | |
| closing | Complete closing tag | Element | |
| text | Data up to the next less-than | | Source text |
| cdata | Delimited CDATA section | | Literal content |
| comment | Delimited comment | | Literal content |

Names use the XML 1.0 Name grammar. A declaration requires version
1.0, then optional encoding UTF-8 (ASCII case insensitive) and
optional standalone yes or no, in that order. Reject DTDs and
processing instructions. XML spaces may surround an equals sign.
Require spaces before successive attributes. Reject internal
double hyphens in comments. `syntax` reports a misplaced or missing
character, `unterminated` reports input length, `unsupported` the
opening delimiter and `declaration` the bad declaration's start.

The lexer recognizes boundaries. `token.decoded[width]()` validates
and owns the raw content, using the original byte offsets on error.
It normalizes line endings even in CDATA and comments, without
interpreting ampersands there. For declarations it returns the exact
declaration. Invalid references and literal characters in content
are diagnosed when decoding. Element nesting and attribute uniqueness
belong to document parsing.

Cursor construction and copies take O(1). A pull examines at most a
constant number of delimiters in addition to the bytes consumed or
rejected. The cursor advances only after a complete token, either in
markup or inside one start tag. A full pass costs O(1+b) time and
O(1) scratch for fixed width. Decoding costs O(1+raw bytes) time and
result storage. Width choices match `unescape_xml`.

[Example](../examples/xml_tokens.mojo) · [Tests](../tests/test_xml_tokens.mojo)

## F315 · Read one document

`read_property_xml[width=1](source)` borrows UTF-8 only during the call.
It returns a new [PropertyTree](property-tree.md) with automatic kinds.
There is exactly one element immediately under the unnamed tree root.
Preserve surrounding comments. Ignore the optional declaration, BOM
and allowed XML space outside the element. Empty input fails.

* Element nodes keep their name, empty value and ordered children.
  Repeated sibling names are distinct.
* If attributes exist, put them in the first child named `<xmlattr>`.
  Its children are unique name/value leaves in attribute order.
* Store nonempty character data as `<xmltext>` leaves. Coalesce
  adjacent text and CDATA into one decoded value, without trimming.
  Ignore empty CDATA. An empty element has no text leaf.
* Comments use `<xmlcomment>` leaves, including empty comments.
  A comment separates two text runs.

Use nonnegative keyword limits `max_bytes=1048576`,
`max_nodes=65536` and `max_depth=256`. Count all input bytes,
all stored nodes except the unnamed root, and element nesting
starting at one. Reject a negative limit first, then an oversized
input at byte `max_bytes`. Check depth at an opening tag and node
capacity at the token creating each node. A new attribute group
counts at the first attribute's offset. No partial tree escapes.

Errors include `no_root` and `missing_close` at input length,
`multiple_roots` and `mismatched_close` at the offending tag,
`duplicate_attribute` at the repeated name and `outside` at
the first non-space data byte or a CDATA opener outside the root.
Lexical and content errors keep their source offsets.

The current element's parent chain is exactly the unmatched opening
tags. An empty terminator or matching close removes one. Each stored
node appends once. The existing per-parent index checks attribute
uniqueness. For b bytes, total expected time and storage are O(1+b)
with amortized list and string growth. Hash collisions can cost
O(1+b²) time. Parsing and teardown are iterative and need no
recursion proportional to nesting.

[Example](../examples/property_xml.mojo) · [Tests](../tests/test_property_xml.mojo)
