# Editing a complete URI

`URIEditor[width]()` starts with an empty relative reference.
`URIEditor[width](input)` copies a validated absolute or relative
[URI reference](url.md). Pass byte spans, using `.as_bytes()` for
strings. The default width is one. Widths 2, 4, 8, 16, 32 and 64
use the same grouped validation as `URIView`. Preserve the exact
ASCII spelling, including case, percent escape digits, empty fields,
dot segments and fragment. An edit does no normalization or I/O.

`len(editor)` gives the encoded byte count in O(1). `encoded()`
returns a detached ASCII String. Construction, storage and rendering
cost O(n+1) for n encoded bytes. Copies have independent value
semantics and use O(n+1) time and space at worst. There are five
owned strings. Store the delimiters with optional components so an
absent field differs from a present empty one. Their concatenation
must parse with those same boundaries.

Edits borrow their arguments without retention and commit only
after checking the replacement and any path adjustment. Validation
errors name byte offsets in the supplied argument. Check length sums
before committing and report `URLError.length_overflow()` for an
unrepresentable size. Earlier output strings remain valid.

## F237 · Scheme

[Example](../examples/uri_scheme.mojo) · [Tests](../tests/test_uri_scheme.mojo)

`set_scheme(name)` adds or replaces the scheme and its colon.
Supply the name alone. The first byte must be an ASCII letter and
each later byte a letter, digit, plus, minus or dot. Reject empty
names and invalid bytes with `invalid_scheme`. Retain the path even
if it starts with `./`. Time and new storage are O(k+1) for k name
bytes. No host is required.

`remove_scheme()` does nothing when absent. A rootless path could
otherwise become a new scheme. Escape each literal colon of its
first segment as `%3A`, leaving later colons and existing escapes
untouched. This also handles a path beginning with a colon. An
authority or leading slash already prevents ambiguity. Worst-case
time and extra space are O(p+1) for p path bytes.

## F238 · Authority

[Example](../examples/uri_authority.mojo) · [Tests](../tests/test_uri_authority.mojo)

`set_encoded_authority(value)` accepts the bytes between `//`
and the path, without the slashes. Validate the entire encoded
userinfo, host and port with the [URIView grammar](url.md).
Reject an unescaped path, query or fragment delimiter. Preserve
any present empty userinfo or port, and distinguish an empty
authority from no authority. Prepend a slash to a nonempty rootless
path because a path following an authority cannot start with a
segment. Empty and already absolute paths remain as written.

`remove_authority()` has no effect when absent. After removal, a
path starting with two slashes would be read as a new authority.
Prefix that path with `/.` to keep it a path. No other bytes change.
The removed delimiter provides the two bytes of length allowance.
Setting takes O(k+1) time and space for k input bytes, removal O(1),
plus O(p+1) time and space if the p-byte path needs a prefix.

To replace just one field, see [user, password, host and port edits](uri-fields.md).

## F239 · Path

[Example](../examples/uri_path.mojo) · [Tests](../tests/test_uri_path.mojo)

`set_path(data)` accepts arbitrary bytes. Preserve URI path characters
including literal slash separators. Escape every other byte as uppercase
`%HH`, including percent, question mark and hash. To keep a slash as
data within a segment, use `set_encoded_path` with `%2F` or construct
segments with [PathEditor](url-editing.md). `set_encoded_path(data)`
requires the exact encoded component grammar. Reject malformed escapes
and any illegal raw delimiter. Preserve the digits of valid escapes.
An empty input clears the path. Query and fragment stay separate.

With an authority, prefix a nonempty rootless path with one slash.
Without an authority, protect a leading double slash with `/.`.
When both scheme and authority are absent, protect literal colons in
a rootless first segment as in F237. These adjustments ensure that
reparsing leaves all other components intact. There is no dot-segment
reduction. Each path operation costs O(k+1) time and space for k input
bytes, regardless of the previous path length.

## F240 · Query

[Example](../examples/uri_query.mojo) · [Tests](../tests/test_uri_query.mojo)

`set_query(data)` accepts arbitrary bytes. Preserve legal query bytes
including slash, question mark, ampersand, equals and plus. Encode
all others, including a literal percent or hash, as uppercase `%HH`.
This edits the entire query. To encode a value containing a literal
ampersand, use [QueryEditor](url-editing.md) for individual fields.

`set_encoded_query(data)` takes the encoded bytes following the
delimiter. Retain escape spelling and reject malformed sequences,
raw fragment markers and other forbidden bytes. Either setter stores
an explicit `?` even when given zero bytes. A question mark in the
argument is query data, so it follows the delimiter. Cost O(k+1)
time and space for k input bytes. `remove_query()` takes O(1) and
drops both the delimiter and body if present. All three operations
leave the fragment, including an explicit empty one, intact.
