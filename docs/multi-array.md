# Fixed-rank arrays and tensor views

Use [MultiArray](../src/datastructures/multi_array.mojo) to own
elements and [TensorView](../src/datastructures/tensor_view.mojo)
to borrow them. The type fixes the rank. Each value supplies its
extents. Both types index from zero. For signed lower bounds and negative
steps at arbitrary rank see [IndexedTensorView](indexed-tensor.md).

```mojo
from datastructures import MultiArray, pack_tensor

def main() raises:
    var a = MultiArray[Float64, 3]([1, 3, 4], fill=0, padding=1)
    var odd = a.view().slice([0, 0, 1], [1, 3, 2], [1, 1, 2])
    var swapped = odd.permuted([0, 2, 1])
    swapped[0, 1, 2] = 9
    print(pack_tensor[2](swapped))
    print(a[0, 2, 3])
```

Run `pixi run example-multi-array` for
[batched addresses](../examples/multi_array.mojo) and
`pixi run example-tensor-view` for [slicing](../examples/tensor_view.mojo).
See also [dense matrices](dense-matrix.md) for two-dimensional views
with signed strides, and [sparse products](sparse-products.md) for
using rank-two tensors as multiple right-hand sides.

## F029 · Ownership and addressing

Write `MultiArray[T,r](shape, fill=x, padding=p)` for an owned
row-major array. T must be movable and deinitializable. Fill and
copy operations additionally require `Copyable`. Instead of fill,
pass a list as the second positional argument to transfer existing
storage, including move-only elements. A transferred list is
consumed even on rejection. Its length must equal the physical count.
The constructor retains its capacity on success.

Supply `shape` as an `Array[Int,r]` with r positive. Reject a negative
axis or negative padding even if another axis is empty. Padding
defaults to zero. If any axis has length zero, the logical and
physical counts are both zero. No potentially overflowing product
of the other extents is needed.

For a nonempty array let d be the innermost extent, p the padding
and H the product of all outer extents. Rank one has H = 1. There
are N = Hd logical cells and S = H(d+p) storage cells. Include
padding after the final row. The [layout](../src/datastructures/_array_layout.mojo)
checks that S and its byte count fit in Int before allocation. Enough
physical memory is a precondition. Treat private fields and internal
layout constructors as implementation details.

| Operation | Contract | Worst-case cost |
|---|---|---|
| Fill or copy | Initialize or copy every storage element, including padding | O(r+S) time and space |
| Transfer a list | Keep its allocation and capacity | O(r) time and extra space on success, plus destruction of the list on failure |
| `len(a)` | Logical count N, possibly zero | O(1) |
| `a.extent(i)` | Size of axis i in [0,r) | O(1) |
| `a.storage()` | Alias all S storage cells as a span, possibly empty | O(1) |
| `a.offset(point)` | Physical element index of a valid coordinate | O(r) |
| `a[i,j,…]` or `a[point]` | Borrow a cell, writable through a mutable owner | O(r) |
| `a.offsets(points)` | One physical index per lane, all points must be valid | O(rw) scalar work, O(w) scratch |
| `a.view()` | Borrow the same logical shape and padding | O(r) time and metadata |

Costs charge unit element copy, move and destruction. Copying follows
T's own copy semantics. Moving transfers ownership in O(r). An
owner retains O(r+capacity) space. Finish all borrows before moving
or replacing the owner. There is no resizing through a view or
storage span.

Every address operation requires exactly r coordinates, each in the
corresponding half-open interval. No negative indexing. Empty inputs
reject every point. Supply grouped coordinates as an
`Array[SIMD[.int,w],r]` where each SIMD vector holds one axis across
the points. Use widths 1, 2, 4, 8 or 16. A single invalid lane rejects
the whole request without changing any elements.

### Mapping invariant

Starting from the array representation in CLRS, fourth edition,
section 10.1, the last axis has step one. Multiplying the padded row pitch
by the sizes of successive outer axes gives each outer step.
The address is base + Σ point[i] step[i]. At each outer axis its
consecutive coordinate ranges are disjoint, since one step spans
an entire inner subarray. The largest mapped offset is S−p−1.
Every addition and multiplication of a checked coordinate therefore
fits. Grouped addressing uses the same calculation lane by lane.

## F030 · Borrowed transformations

`TensorView[T,r,_](span, shape, offset=b, padding=p)` starts at
b, an absolute element offset into the supplied span. Default b
and p are zero. Use the same shape and storage checks as above.
Require 0 ≤ b ≤ span length and S ≤ span length − b. An empty view
can start at the end. Use `MutSpan` or `ImmSpan` to control write
access. Views preserve that access mode and origin through copies
and transformations. Copying a view copies O(r) metadata and no
elements. Changes to live elements are visible through every alias.
The owner or backing storage must stay alive and stable.

A view supports the same count, axis, indexing and address operations
as the owner. Returned offsets are relative to the original span
and include b. The following operations preserve empty axes.

- `v.permuted(axes)` makes output axis i refer to original axis
  axes[i]. Require a permutation of all r axes. A visited array
  checks uniqueness in O(r) time and space.
- `v.slice(start,counts,steps)` takes three length-r arrays. At
  coordinate i on each axis select start + i × step. Require
  nonnegative count and strictly positive step. A zero count
  permits start from zero through the axis length. For positive
  count require start in the axis and count−1 ≤
  ⌊(length−1−start)/step⌋. Validate each axis even if another
  becomes empty. Time and metadata are O(r).
- `v.matrix()` borrows a rank-two region as a `MatrixView` with
  the same shape, offsets and mutability, including empty shapes.
  Its O(1) constructor uses the existing `MatrixError` checks.
- `pack_tensor[w](v)` returns a fresh dense row-major list of
  scalar elements. An empty view gives an empty list. Use widths
  1, 2, 4, 8 or 16, default 1. The input stays unchanged.

Axis exchange is bijective. Each positive step selects a subsequence
of the parent coordinates, so composition remains injective. For a
nonempty result each new step along an axis with at least two cells is
the difference of two valid offsets. Set unused slice strides to zero
to avoid multiplying irrelevant large steps. For empty results retain
the in-bounds parent base.

Packing joins contiguous inner axes, handles full groups by ordinary
loads or strided gathers and visits the tail one cell at a time.
An outer coordinate counter carries between rows. For R visited
rows the bound is O(N+(R+1)r) work, O(r+w) scratch and N returned
elements. The generated addresses always lie within the logical view.

### Failures and verification

`ArrayError.invalid_shape` covers negative dimensions, negative
padding and wrong index arity. `storage_bounds` covers size overflow,
a mismatched supplied list and invalid backing ranges.
`index_out_of_bounds` covers invalid axes, points and slice endpoints.
`invalid_permutation` and `invalid_step` cover invalid transforms.
Invalid compile-time ranks and widths fail compilation.

The pinned stdlib supplies one-dimensional Array, List, Span and
SIMD operations. [Owner tests](../tests/test_multi_array.mojo)
compare directly with List and Array, including padded guards and
move-only values. [View tests](../tests/test_tensor_view.mojo)
use explicit flat offsets, all rank-three permutations, composed
slices, offset spans, mutable aliases and scalar/grouped packing.
Run `pixi run test-multi-array` and `pixi run test-tensor-view`.
For [Boost.MultiArray](references.md#multiarray-addresses) measurements
see [wave eight](f-series/review-wave08.md).
