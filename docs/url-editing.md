# URI normalization, editing and resolution

[Normalize a URI](../examples/normalize_uri.mojo) · [Edit a query](../examples/query_editor.mojo) · [Edit a path](../examples/path_editor.mojo) · [Resolve a reference](../examples/resolve_uri.mojo) · [Measurements](f-series/review-wave19.md)

All four operations take byte spans. Use `text.as_bytes()` for text.
A URI, path, query or encoded field must be ASCII with valid escapes.
Decoded inputs to editors can contain any octet. The output of
`encoded()`, `normalize_uri` and `resolve_uri` is an owned ASCII string.
No operation opens a connection or applies a scheme-specific policy.

## Spelling

`normalize_uri[width](input)` accepts absolute and relative references.
It folds ASCII letters in the scheme and host, decodes unreserved bytes
and writes remaining escapes with uppercase hex. It preserves user
information case, port digits, query order and explicit empty delimiters.
A reserved delimiter stays encoded. For example,
`HTTPS://Ex%41mple.COM/a/../%7eowner/a%2fb?flag#` becomes
`https://example.com/~owner/a%2Fb?flag#`.

Remove dot segments after recognizing escapes for the unreserved dot.
A parent cancels the last ordinary segment, including an empty one.
Unmatched parents survive. A final dot or canceled parent leaves the
directory slash when one is needed. A path without an authority must
remain a path when read again. Thus `x:/a/..//b` becomes `x:/.//b`.
Removing a prefix can also expose a colon. `a/../b:c` becomes `b%3Ac`
to keep the first segment relative.

## Query fields

Construct `QueryEditor()` or pass encoded query bytes **without** the
leading `?`. Index fields from zero in input order. Repetitions and
empty fields count. `key(i)` returns decoded bytes and `value(i)` returns
optional decoded bytes. In `tag&tag=`, the first value is missing and
the second is present and empty. A plus is literal. Space becomes `%20`.

- `append(key)` adds a flag. `append(key,value)` adds a pair. The two
  `replace(i,…)` overloads replace exactly one field. Embedded `&` in
  either argument and `=` in the key are escaped.
- `append_encoded(field)` and `replace_encoded(i,field)` take a complete
  already-escaped field, including a literal `=` if desired. A literal
  ampersand is invalid inside one encoded field.
- `erase(i)` removes one field. `encoded()` joins fields with `&`.
  Empty input denotes zero fields. A single empty name without a value
  has no distinct rendering. An edit that leaves exactly that state
  raises `URLError.ambiguous_query()`. A single `=` is representable.

## Path segments

`PathEditor()` starts relative. Construct with `"/".as_bytes()` for
an empty absolute path. `is_absolute()` records the root slash.
`segment(i)` returns a decoded byte list. `append(data)` and
`replace(i,data)` escape slashes inside a segment. `append_encoded` and
`replace_encoded` check an already-escaped segment, rejecting a literal
slash. `erase(i)` removes a segment. `encoded()` quotes literal colons
in the first relative segment even if a deletion just made it first.

The editor reserves a leading `./` or `/./` as syntax. This allows
`./` to express one empty segment and `/.//x` to express an empty
first segment followed by `x` under a root slash. It also distinguishes
a leading literal dot with followers by writing an extra dot prefix.
The [borrowed PathSegments cursor](url.md) splits every literal slash
and exposes the prefix dot. Editing leaves the spelling of untouched
escapes intact. Calling `normalize_uri` afterwards can remove dots.

## Reference resolution

`resolve_uri(base, reference, strict=False)` validates the
scheme-qualified base before the reference. Each syntax error carries
its byte offset in the failing input. An authority replaces the base
authority and path. An absolute path replaces the base path. A relative
path appends to the base directory. An empty path with no new scheme
or authority inherits the old path and, unless supplied, the old
query. A fragment always comes from the reference. For example, `?`
clears a nonempty query but retains a query marker. An empty reference
drops the base fragment.

| Rule | Default, matching Boost.URL | `strict=True` |
|---|---|---|
| Explicit identical scheme | Treat as relative | Replace |
| Encoded dot in a dot segment | Recognize | Keep encoded |
| Parent above the root | Retain | Discard |
| Inherited path | Reduce dots | Preserve original spelling |

Neither mode performs general percent normalization. Both protect
against an accidental authority prefix. For `s://h/a/b?old` the
reference `s:sub` gives `s://h/a/sub` by default and `s:sub` under
strict resolution. With `../../sub` the results are `s://h/../sub`
and `s://h/sub` respectively.

## Cost, ownership and widths

`URIView(bytes)` still requires a scheme. Pass `allow_relative=True`
to admit references, including the empty one. The view and C22–C23
cursors borrow their source. All four new operations retain no caller
storage. Editor copies own independent fields. Lookups return copies.
An invalid index raises `URLError.invalid_index(i)` before validation
of replacement bytes. Erasing shifts following indices. Validation
errors leave the editor unchanged. Unrepresentable sizes raise
`length_overflow`.

Parsing, normalization and resolution take O(1+input bytes) time and
space. Each surviving path slice is pushed and popped at most once.
An editor copy takes O(1+stored bytes+fields). Append is amortized
constant plus new bytes, replacement and reading are linear in the
field length, and erase is linear in following fields. Rendering costs
O(1+output bytes) time and space. `len` is constant.

Width defaults to one. The normalization, resolution and editor
constructors also accept 2, 4, 8, 16, 32 and 64 byte lanes. For example,
`QueryEditor[32](bytes)` validates and splits on load. The borrowed
`URIView`, `QueryPairs` and `PathSegments` take width after the origin.
SIMD checks full groups only. A percent sign is complete if the next
two positions are hex digits. The first exceptional lane returns to
scalar validation, including a valid escape straddling a boundary.

Use [URIEditor](uri-editor.md) to edit the scheme, authority, path or
query of an entire reference and guard component boundaries. The
individual editors here work on segments or pairs.
