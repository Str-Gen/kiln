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

## F342 · Borrowed components

Use `path.parts[width]()` to iterate once with O(1) initial time
and auxiliary storage. First yield the nonempty root name and, if
present, the original one-byte directory. Then yield nonempty names
between runs of separators. Keep dot names unchanged. A trailing run
after a name produces one empty component. Empty input yields none.
Each span borrows the path independently of iterator advancement.
Finish using spans and iterators before moving or replacing the path.

Width one is the default scalar scan. Powers of two through 64 select
a byte mask for both separators. Only complete groups are loaded.
Set bits are consumed from the lowest address and the last partial
group is scanned scalarly. Advancing past a separator run cannot hide
an intervening filename. Each byte belongs to a bounded number of
scans, for O(1+n) time over a complete traversal. A single advance
can visit a long name or separator run.

## F343 · Joining paths

`path.join(suffix)` rejects any NUL in the suffix before writing
and returns a new independent path. Both operands remain usable,
including an input span from the left operand. For lengths n and m
allow O(1+n+m) time and space. Recache root boundaries from the new
text because joining an incomplete network name can extend its root.

An absolute suffix or a different nonempty root name replaces the
whole path. Compare roots by exact spelling even for drive letters.
A root directory without a name retains just the left root name.
Otherwise append the relative suffix, skipping a repeated name.
Insert a backslash after a nonempty prefix unless it already ends
in a separator or colon. For a completely empty suffix append a
backslash only after a filename. Preserve other separators and dots.
Like Boost, these rules can complete a partial network root.

## F344 · Lexical normalization

`path.lexically_normal[width]()` returns a new path. Keep the
original root name, replace a root directory by a backslash and
collapse subsequent separator runs to backslashes. Discard dots.
Cancel a parent against the preceding ordinary name. Keep unmatched
parents only without a root directory. A trailing dot or separator
can leave a directory separator after an ordinary name. A colon
suppresses an inserted backslash as in joining. Nonempty relative
paths that reduce to nothing become a dot. Keep empty input empty.

Follow Boost.Filesystem v4 even when cancellation retains a separator
just after a surviving parent. For example, one pass over `../a/..`
produces two dots followed by a backslash. A second pass drops that
separator. Do not rely on idempotence or use this as a check for
filesystem containment.

The output string acts as a stack whose protected prefix is the
root. Truncate only at filename boundaries. A backward scan either
finds a two-byte parent or removes every byte it visits through the
previous name. Each emitted byte can be removed at most once.
For n input bytes use O(1+n) time and output capacity with O(1)
auxiliary storage, including the component scan. Widths match parts.

## F429 · Filename

`filename[width]()` borrows the final component of the original
UTF-8 spelling. Exclude the root, including a drive without a
directory and a complete UNC share. Empty paths, roots and
paths ending in either separator yield an empty span at the end.
Keep dot components literally. End the borrow before the owner
moves, changes or drops. Search the relative bytes backward in
O(1 + filename bytes + width) work and O(width) scratch using
1 (scalar default), 2, 4, 8, 16, 32 or 64 lanes.

## F430 · Parent path

`parent_path[width]()` borrows a prefix of the original path.
An empty relative path leaves the entire spelling intact, even
with repeated root separators. Otherwise remove the last name
and its preceding separator run, preserving the root name and
one root directory separator. A final separator means the name
is empty. Dot and dot-dot are ordinary names. No normalization
or drive lookup. End the borrow before the owner moves, changes
or drops. Use the same widths as filename. Time is O(1 + bytes
removed + width) and scratch is O(width).

## F431 · Stem and extension

`stem[width]()` and `extension[width]()` split the final filename
at the last dot after its first byte. Include that dot in the
extension. Treat dot and dot-dot as whole names. An empty name
yields two empty views. A leading dot alone does not start an
extension, a final dot can be the entire extension and dots in
a root or directory have no effect. Both views borrow the owner
with the same lifetime, widths and cost bounds as filename.
