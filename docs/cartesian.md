# Borrowed Cartesian products

## F397 · Pair two ranges

`cartesian_pairs(a,b)` borrows two spans or two
[StridedView](lazy-ranges.md) values. It visits every pair in
nested-loop order, advancing b fastest. No source value is
copied. Each row lends the original cells through `first()` and
`second()` with the mutability of the respective inputs. Both
columns may hold move-only records. Copies of rows and views
alias the same cells. A write through one occurrence is visible
in every other occurrence. Keep both owners alive and their
storage stationary until the last borrow ends. Respect exclusive
access for mutable sources.

`cartesian_size(m,n)` returns the number of rows for two
nonnegative lengths. Negative lengths or products above Int.max
raise `ViewError.size_overflow`. The same check applies before
constructing a view. An empty factor means no rows. The check
uses division before multiplication. The shared indexed view
exposes `len`, exact remaining iterator bounds and zero-based
`view[k]`. Invalid indices raise `ViewError.index_out_of_bounds`.
For a valid k, quotient and remainder by n are the first and
second logical indices. In particular n cannot be zero on a
valid access. Construction, copying, indexing and each step
use constant time and space. Full traversal takes O(1+mn)
time, with no row storage beyond the current item.

## F398 · Convert positions and coordinates

`cartesian_index(view,i,j)` maps two zero-based logical positions
to the index of the borrowed row. Pass the result to `view[k]`
to borrow both original elements. `cartesian_coordinates(view,k)`
does the inverse. Coordinates follow each factor's traversal
order even for reversed or sparse strides. Out-of-domain positions,
negative indices and any access to an empty product raise
`ViewError.index_out_of_bounds`. Neither operation visits an
element or changes a borrow. Both use O(1) time and space.

For inner length n the flat position is i·n+j. Both coordinates
are checked before arithmetic, so every intermediate result fits
the checked total size. The unique quotient and remainder by n
recover the pair for each valid flat index.
