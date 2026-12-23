# D75 · Sparse two-dimensional Fenwick tree

[Example](../../examples/sparse_fenwick_2d.mojo) · [Native contracts](../../tests/test_sparse_fenwick_2d.mojo)

`SparseFenwick2D(rows,columns,universe)` creates a zero
matrix with nonnegative dimensions. Borrow a List of
(row,column) pairs and accept edits only at declared pairs.
Validate all positions. Collapse duplicate declarations.
Empty universes, including zero-sized shapes, are valid.
Storage depends on the declarations. The product of the
dimensions need not be representable.

Use the [dense grid](fenwick_2d.md) shape, get, set, add,
prefix_sum and rectangle_sum conventions. `point_count()`
counts distinct declarations. `declared(r,c)` tests membership
at a valid position. Reading a valid undeclared cell gives
zero. Writing it raises, even for zero. No API grows the
universe. Reject invalid bounds, workspace sizes and Int64
overflow at any edited cell or returned sum. All validation
precedes mutation. Copy independently. No borrows escape.

## Compressed product invariant

Sort the declared pairs by column, then row, and discard
duplicates. Keep these pairs in a compact List with a parallel
Int64 array of current values. Binary search here distinguishes
a declared pair from a column present only in an ancestor's
other rows. Sort the distinct row coordinates. For each pair,
walk the [D73](fenwick_2d.md) row ancestors of its row rank,
appending its column once per block. Each block thus receives
a subsequence of the sorted pairs. Suppressing repeats yields
strictly increasing columns without a separate sort per block.

A row block stores a [D74](rectangle_weights.md) compressed
Fenwick tree over exactly the columns declared in its rows.
A valid edit changes the value and adds the wide difference
to that column in each row ancestor. Those nodes exist by
construction. To sum the rows below a threshold, lower-bound
the row threshold and decompose that many compressed rows
into disjoint prefix blocks. In each, sum only columns below
the column threshold. Lower bounds exclude equality and
work in coordinate gaps. D73's two strip differences give
the final rectangle. Only an edited cell or the final answer
is narrowed. The declaration count fits an array of Int pairs,
so even summing all absolute weights and a full-span replacement
fits signed 128-bit arithmetic.

## Bounds

For k declarations, u distinct sites and r distinct rows,
construction takes O(1+k log(k+1)) worst-case work. Sort
indices and capacities fit under checked List element limits.
Each site visits O(1+log(r+1)) blocks with amortized O(1)
append per block. The number of stored columns is at most
the total visits. Initial workspace includes O(k+1) temporary
sites. Retained space and independent copy work are
O(1+u log(u+1)), including spare bucket capacity. Allocation
requires available memory.

Shape and point_count read in O(1). Membership and point
lookup take O(1+log(u+1)). An edit or sum takes at most
O(1+log²(u+1)) worst-case time by binary search and a Fenwick
traversal for each row block. All post-build operations except
copy need O(1) auxiliary space.

## Review

Across all 512 possible subsets of a 3 × 3 grid, duplicate
every declaration and check every rectangle after each
attempted edit against D73. Repeat on eight compressed rows
and columns spread across dimensions of Int.max with 4,096
seeded attempts (7501), including prefix boundaries inside
coordinate gaps. Cover overflow and cancellation, undeclared
pairs sharing ancestor columns, duplicate and empty inputs,
overreserved storage, copies and 4,097 distinct rows sharing
one column. No matching pinned stdlib structure identified.
See [measurements](horizon.md#d75).

Inspect every bucket's sorted keys and all 33 prefix thresholds
on a 129-row patterned universe. Check retained site capacity
after collapsing 65,537 copies of one declaration.
