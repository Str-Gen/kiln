# Borrowing groups of elements

These views use [pinned Span slices](references.md#grouping-borrowed-ranges)
and share indexed traversal with the [zip adapters](zip-adapters.md).
The source must remain live and stationary until the last derived
span, row, reference or cursor is gone. Moving or resizing an owner
can invalidate its storage. The origin of each returned span tracks
that storage. No view owns or copies an element.

## F309 · Sliding windows

`sliding_windows(data, width, step=1)` borrows a contiguous read-only
span. Both width and step must be positive, even on empty input.
Check width first. Raise `ViewError.invalid_width` or
`ViewError.invalid_step`. Width greater than n produces no windows.
Step may exceed width. Omit an incomplete tail. A width of one
with the default step visits each element once.

Window i borrows [i·step, i·step+width). A complete window starts
at most at n−width. For n ≥ width the count is therefore
1 + floor((n−width)/step). Computing this quotient before
multiplication keeps every valid endpoint representable. The
subscript rejects negative and out-of-range indices with
`ViewError.index_out_of_bounds`.

Construction, view copies, `len`, indexing, cursor creation,
`bounds()` and each iterator step cost O(1) time and space. A
borrowed or consuming iterator visits increasing indices and
reports the exact remaining count. The consuming iterator moves
only the view. Reading every cell of each window costs O(width)
per window, including repeated reads of overlaps.

[Example](../examples/sliding_windows.mojo) · [Tests](../tests/test_sliding_windows.mojo)
