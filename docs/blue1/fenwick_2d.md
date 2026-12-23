# D73 · Dense two-dimensional Fenwick tree

[Example](../../examples/fenwick_2d.mojo) · [Native contracts](../../tests/test_fenwick_2d.mojo)

`Fenwick2D(rows, columns)` creates a zero matrix. A third
argument supplies a borrowed List of exactly rows × columns
Int64 values in row-major order. Require nonnegative dimensions
and representable internal byte counts. Either dimension may
be zero. Copies, input and results are independent. There are
no live views.

* `shape()` returns (rows,columns). `get(r,c)` reads one cell.
* `set(r,c,value)` replaces a cell. `add(r,c,delta)` adds to
  one cell, raising if that cell would leave the Int64 range.
  These operations and get require 0 ≤ r < rows, 0 ≤ c < columns.
* `prefix_sum(r,c)` returns the sum over [0,r) × [0,c).
  `rectangle_sum(top,left,bottom,right)` uses [top,bottom) ×
  [left,right). Bounds must be ordered within the dimensions.
  Empty rectangles give zero.

Invalid input raises before mutation. Returned sums must fit
Int64. Overflow of a larger prefix does not invalidate a
representable subrectangle. Every intermediate is exact under
the size bounds below.

## Product of Fenwick intervals

For zero-based i, define L(i) = i AND (i+1). The node at
(r,c) stores the sum over [L(r),r+1) × [L(c),c+1). Build the
[Fenwick blocks](../fenwick-tree.md) of each row by forwarding
each completed partial sum once to i OR (i+1) if present.
Those blocks partition each parent's contributing children.
Repeat vertically to form the products. An edit visits exactly
the ancestors containing its row and its column by the same
two progressions. A prefix drops the lowest set bit of each
endpoint to partition each axis into disjoint suffix blocks.
Taking all products covers every cell in the prefix exactly
once. Subtract top from bottom prefixes, then subtract the
left strip to isolate a rectangle.

Use one Int64 per cell for direct reads and one signed
128-bit scalar per node. Check both dimensions by division
before multiplication. With 64-bit Int at most ⌊Int.max/16⌋
cells fit. Even the sum of absolute cell values is below
2¹²², and signed 128-bit arithmetic also covers a change
from Int64.min to Int64.max. Updates touch only in-range
ancestors and narrow the proposed cell before writing.
Narrow a rectangle only after the two wide strip differences.
Unlike the one-dimensional wrapping policy, overflow here
raises. Allocation requires available memory.

## Bounds and review

Construction, independent copy and storage are O(1+RC) for
R rows and C columns. Zero-product shapes bypass both passes.
Shape and get cost O(1). On a nonempty grid edits and sums
take O(log(R+1) log(C+1)) worst-case time by the bit steps
above. Bounds checks and empty sums take O(1). No operation
requires extra space proportional to a dimension after build.

Test all rectangles of every shape through 5 × 5 after each
forward addition and reverse replacement (seed 7301). Compare
4,097 edits on a row and a column, and 2,048 mixed edits on
a 31 × 65 rectangle with independent one-dimensional trees.
Cover overreserved input, independent copies, cancellation
across unrepresentable prefixes, extreme replacements, failed
edits, inverted and invalid bounds, checked allocation products
and very large empty dimensions. No corresponding pinned
stdlib grid solver identified. See [measurements](horizon.md#d73).
