# Lexical Windows paths

Use `WindowsPath` for platform-independent handling of Windows path
text and [PosixPath](posix-path.md) for POSIX spelling. These types
do no I/O. They cannot check device validity, permissions, links,
current directories or the eventual location of a file.

## F341 · Drive and network roots

`WindowsPath(text)` copies a UTF-8 string in O(1+n) time and storage
for n bytes, rejecting embedded NUL. Empty text is valid. Equality
and writing preserve exact spelling including case, dot components
and mixed slashes. Both take O(1+n) time or less plus output cost.
Deep copies have the same bounds and moves take O(1).

`root_name()` borrows the drive or device name including its colon,
or the network prefix through the server and share. An ASCII letter
can start a device name, followed by ASCII letters, digits or dollar
signs. Two leading separators start a network root. Three or more
start a directory with redundant separators. Recognize device markers
such as `//?/` and `//./` and the NT prefixes `/??/` and `/Global??/`,
including their UNC form. Root parsing is lexical and accepts
incomplete prefixes. Both slash and backslash count as separators.

`root_directory()` borrows the first separator after the root name,
or an empty span. `root_path()` combines the two without inserting
bytes. `relative_path()` borrows everything after the root and all
redundant directory separators. `has_root_directory()` distinguishes
a directory-relative name from a path starting at a root directory.
As in [Boost.Filesystem v4](references.md#windows-lexical-paths),
`is_absolute()` requires both a nonempty root name and a directory.
All six accessors take O(1) time and storage. End all borrows before
owner move, replacement or drop.

| Input | Root name | Directory | Relative | Absolute |
|---|---|---|---|---|
| `C:log` | `C:` | empty | `log` | no |
| `D:///a/b` | `D:` | `/` | `a/b` | yes |
| `/a` | empty | `/` | `a` | no |
| `//host/share` | `//host/share` | empty | empty | no |
| `//host/share/x` | `//host/share` | `/` | `x` | yes |
