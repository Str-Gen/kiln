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

## F399 · Product of three ranges

`cartesian_triples(a,b,c)` borrows three spans or three
StridedView values under the same ownership, aliasing and
invalidation rules as the pair view. Each row has `first()`,
`second()` and `third()`. The last factor advances fastest.
The product is empty when any factor is empty, even if the
other two sizes would overflow on their own.

`cartesian_size(m,n,p)` rejects negative lengths first, then
checks for zero and finally checks each multiplication.
`cartesian_index(view,i,j,k)` returns (i·n+j)·p+k and
`cartesian_coordinates(view,position)` reverses the mapping
by splitting off the final coordinate and then the second.
All three coordinates must be valid before multiplication.
Construction, copies, checked indexing, conversions and each
iterator step take O(1) time and space. Traversal takes O(1+mnp)
time. Error cases and empty behavior follow F397 and F398.

## F400 · Write a bounded page

Use [project_rows_into](zip-adapters.md) for arbitrary borrowed
pairs or triples. Its scalar callback visits rows in flat order,
retaining completed writes and stopping at the first error.
`project_product_into[width](view,output,operation,start=0)`
specializes numeric products for a pure LanePairTransform or
LaneTripleTransform with matching dtypes. Select width 1 (the
default), 2, 4, 8, 16, 32 or 64. Each lane must compute the
same result as an independent width-one call. Do not rely on
the number or order of vector calls.

Borrow fixed input ranges and a disjoint initialized mutable
output span. The zero-based start must be in [0,len(view)] or
`ViewError.invalid_start` is raised before writing. Return the
smaller of the output length and the remaining number of rows.
Write only this prefix, preserving the rest. No input reads or
writes occur on an empty page. Resume at start plus the returned
count. No views, borrows or element addresses are invalidated.

Split the page at every rollover of the fastest factor. Broadcast
the other cells, read full groups in logical order using the
signed-stride kernel, and handle each partial tail at width one.
A group never crosses a row boundary. For k outputs use O(1+k)
work with linear-time lane operations and O(width) temporary
space. This includes unaligned starts and reversed inputs.
