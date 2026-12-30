# Editing URI authority fields

Use [URIEditor](uri-editor.md) on an absolute or relative URI.
Inputs are already encoded byte spans without delimiters. The editor
copies the bytes, keeps percent spelling and case, and never holds
the caller's storage. A failed edit leaves all fields intact. Error
offsets refer to the supplied field. Earlier encoded snapshots remain
independent.

Setting a field creates a missing authority, inserting `//` and
prefixing a nonempty rootless path with one slash. Removing a field
never removes the authority. Use `remove_authority()` for that.
A missing field's removal is a no-op.

For an old authority of a bytes and a replacement of k bytes each
setter takes O(a+k+1) worst-case time and temporary space plus
O(p+1) if a path of p bytes needs the leading slash. Removals cost
O(a+1) time and space. A valid authority contains at most one raw
`@`. Its first preceding raw colon, if present, separates user from
password. Escaped delimiters therefore never change field boundaries.
The editor replaces one contiguous byte interval. Checked total lengths
and field validation precede publication.

## F301 · Encoded user

`set_encoded_user(value)` accepts unreserved bytes, sub-delimiters
and percent triplets. Encode a literal colon as `%3A` and an at
sign as `%40`. Empty still creates userinfo. Replacing the user
preserves the password and its delimiter. `remove_userinfo()` drops
both fields and the terminating `@`. To retain a password with no
user text, set the user to empty instead.

[Runnable example](../examples/uri_user.mojo) ·
[Boost.URL comparison](references.md#uri-authority-field-edits)

## F302 · Encoded password

`set_encoded_password(value)` preserves user text and replaces
everything from its first raw colon up to the at sign. A password
may itself contain colons. A missing user becomes empty and an
empty password retains its colon. `remove_password()` removes only
the colon and password, retaining the user and `@`, even when empty.
All storage is ordinary URI text. The editor performs no redaction.

[Runnable example](../examples/uri_password.mojo)

## F303 · Encoded host

`set_encoded_host(value)` takes an encoded registered name, including
an empty one, or a complete bracketed IPv6 or IPvFuture literal as
in URIView. IPv4 text fits the registered name grammar. Do not pass
a port or userinfo. `remove_host()` clears only the host text of a
present authority. An authority always has a host, possibly empty.
Host edits skip a complete bracketed literal before looking for a
port, so embedded colons never split the host.

[Runnable example](../examples/uri_host.mojo)

## F304 · Port spelling

`set_port(value)` takes the raw ASCII digits following a colon,
preserving leading zeros. There is no numeric conversion or 16-bit
limit. An empty value creates an explicit colon. `remove_port()`
removes it along with the digits and leaves the host unchanged.
A non-digit, even a percent-encoded digit, is an error.

The port scan uses the editor's width. Width one tests each byte.
A full SIMD group advances only if every unsigned byte minus 48
modulo 256 is less than ten. The first failing mask bit identifies
the same byte a forward scalar loop would reject. A final short
group is scalar. Complete authority and URI validation use this
same scanner with offsets into the complete input. No alignment
or padding is required.

[Runnable example](../examples/uri_port.mojo)
