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
