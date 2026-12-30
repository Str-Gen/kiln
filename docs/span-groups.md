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

## F310 · Disjoint chunks

`chunks(data, width)` lends consecutive nonoverlapping spans of
the source, including a final short span. `chunks[drop_remainder=True]`
omits it at compile time. Empty input yields no chunks. Require a
positive width or receive `ViewError.invalid_width`. A mutable span
allows writes through each chunk. A read-only span stays read-only.
Copying a view copies the borrow, so the same index in two copies
aliases the same chunk. It never grants independent ownership.

The first floor(n/width) chunks are full. If the remainder is
nonzero, include it exactly once under the default policy. Bound
the final length by the unused input before adding it to the start.
This handles even `Int.max` widths without overflowing. The F309
bounds on view operations and index errors apply. A full pass over
all returned elements costs O(n+1) time with O(1) scratch.

[Example](../examples/chunks.mojo) · [Tests](../tests/test_chunks.mojo)

## F311 · Adjacent pairs

`adjacent_pairs(data)` borrows a contiguous span or a
[StridedView](lazy-ranges.md) in logical order. For n elements
the count is max(0,n−1). Pair i lends logical cells i and i+1
through `first()` and `second()`. Both accessors preserve source
mutability and cost O(1). Pair copies alias both cells without
copying values. A write to the second cell is visible through
the first accessor of the next row. Read and write in traversal
order when updates depend on earlier results.

Each pair lies inside the logical domain, so both signed offsets
remain valid even for reversed views. Length zero or one issues
no position arithmetic. Index errors, iteration and cost per row
follow F309. A full pass takes O(n+1) time and O(1) scratch,
excluding any client operations.

[Example](../examples/adjacent_pairs.mojo) · [Tests](../tests/test_adjacent_pairs.mojo)

## F312 · Flatten one level

`flatten(rows)` accepts a span of lists, a chunk view or a window
view. It borrows the row storage and all yielded cells. It visits
rows in order, skipping empty rows, and visits each row from left
to right. No input rows or only empty rows give no elements.
Overlapping windows yield repeated references. Mutable lists or
chunks allow writes through a reference. Keep both outer and inner
storage live, with no row replacements or size changes throughout
the traversal.

Construction, view copies and starting a cursor cost O(1) time
and space. The cursor stores the next row and column. Exhausting
a row advances the row index once and resets the column to zero.
Thus a step takes O(e+1) time when it crosses e empty or exhausted
rows. All r rows with n logical cells take O(1+r+n) time in total
and O(1) scratch. `bounds()` reports zero and unknown until it
reaches the end, then exact zero. Exhaustion is permanent.

`count()` sums row lengths in O(1+r) time, raising
`ViewError.size_overflow` on an unrepresentable total. Subscript i
subtracts lengths through the row containing i and returns a
reference with the source origin. Raise `index_out_of_bounds` for
a negative or missing index. This costs O(1+r) time and O(1)
scratch. Use iteration for a full traversal.

[Example](../examples/flatten.mojo) · [Tests](../tests/test_flatten.mojo)
