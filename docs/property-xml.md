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
