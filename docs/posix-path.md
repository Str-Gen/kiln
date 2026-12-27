# Lexical POSIX paths

[`PosixPath(text)`](../examples/posix_path.mojo) owns a copy of
a UTF-8 path. Construction and edits reject a NUL byte with
`PosixPathError.embedded_nul`. All operations work on text alone.
They never consult a current directory, resolve links or check
file existence.

`String(p)` and equality preserve the spelling, including repeated
slashes. `is_absolute()` checks the first byte in O(1). A leading
run of slashes always denotes one absolute root, including exactly
two slashes. Backslashes are ordinary characters. Windows drive
letters and network roots have no special meaning.

## Components and edits

`parts()` returns a list of borrowed string spans. It includes a
single leading `/` on absolute paths, skips extra separators and
preserves the empty filename after a trailing slash. Empty input
has no components. A bare root has just the root component.

`filename()`, `stem()` and `extension()` borrow from the same
owner. Finish using those views before replacing, moving or
dropping the path. The final dot starts an extension unless it is
the first character of the name or the complete name is `..`.
`parent_path()` returns an independent path. A root is its own
parent.

| Input | Parent | Filename | Stem | Extension |
|---|---|---|---|---|
| `a//b.csv` | `a` | `b.csv` | `b` | `.csv` |
| `a/b/` | `a/b` | empty | empty | empty |
| `/a/.env` | `/a` | `.env` | `.env` | empty |
| `archive.tar.gz` | empty | `archive.tar.gz` | `archive.tar` | `.gz` |
| `x.` | empty | `x.` | `x` | `.` |

The [edit methods](../examples/path_edits.mojo) return new paths.
`join(text)` appends a separator if needed. An absolute right operand
replaces the left one. An empty right operand adds a slash after a
nonempty filename. `replace_filename(text)` removes the last name
and joins the replacement. `replace_extension(text)` removes the
last extension and supplies a leading dot when needed. Omit the
argument to remove the extension.

## Normal and relative paths

[`lexically_normal()`](../examples/path_normalize.mojo) removes extra
separators, `.` elements and cancellable `name/..` pairs. A parent
above an absolute root is discarded. Other unpaired parents stay.
A final directory marker stays after an ordinary name, including
one exposed by cancellation. Empty input stays empty. A nonempty
relative path that cancels completely becomes `.`.

[`target.lexically_relative(base)`](../examples/path_relative.mojo)
returns an optional path. The operation compares components as
written. Normalize both inputs first if that is the intended
interpretation. Count ordinary names in the unmatched base suffix
and subtract its parent components. A negative count or different
root kinds preclude a route. Otherwise prepend that many `..`
elements to the target suffix. Equal paths give `.`.
`lexically_proximate(base)` returns the original spelling if no
relative route exists.

All operations take at most linear work in the input and output
lengths. Name views need constant auxiliary storage. Parts,
normalization and relative routes use O(k) temporary entries for
k input components. Owned results have independent storage.

[Design and measurements](f-series/review-wave31.md) ·
[Boost.Filesystem](references.md#boostfilesystem-lexical-paths)
