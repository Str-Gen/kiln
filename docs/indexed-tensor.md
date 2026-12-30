# Signed array views

Use [IndexedTensorView](../src/datastructures/indexed_tensor.mojo)
to address a [TensorView](multi-array.md) with one signed lower
bound per axis. The axes themselves are numbered 0 through rank−1.

```mojo
from datastructures import IndexedTensorView, MultiArray

def main() raises:
    var tile = MultiArray[Int, 2]([2, 3], fill=0, padding=1)
    var world = IndexedTensorView(tile.view(), [-4, 17])
    world[-3, 19] = 8
    print(world.offset([-3, 19]), tile[1, 2])  # 6 8
```

## E273 · Reindexing

Pass an existing borrowed tensor and an `Array[Int,r]` of bases
for positive compile-time rank r. The view and its copies share
storage with the input, including padding. Every transformation
returns a new view with the original mutability and lifetime. Keep
the owner and its backing storage alive and stable during all
borrows. No operation copies elements. A write through a returned
mutable reference is visible through every alias. Layout fields
and constructors with underscored arguments are internal.

| Operation | Contract | Worst-case cost |
|---|---|---|
| `IndexedTensorView(v, bases)` | Label each axis starting at its corresponding base | O(r) time and metadata |
| `v.reindexed(bases)` | Replace all bases without changing physical order | O(r) time and metadata |
| `v.zero_based()` | Borrow a plain TensorView for packing or further transforms | O(r) time and metadata |
| `len(v)` | Element count, zero when any axis is empty | O(1) |
| `v.base(axis)`, `v.extent(axis)` | Lower label and size even for empty axes | O(1) |
| `v.offset(point)` | Absolute element offset within the original span | O(r) time, O(1) scratch |
| `v[point]` or `v[i,j,…]` | Borrow the cell at r labels | O(r) time, up to O(r) scratch |
| `v.offsets(points)` | One absolute offset per lane, all labels must be valid | O(rw) scalar work, O(w) scratch |

Use `Array[Int,r]` for one point or `Array[SIMD[.int,w],r]` for
a group of width 1, 2, 4, 8 or 16. An axis of size n and base b
accepts b through b+(n−1) if n > 0. Check that the last label
fits in Int even on a tensor with an empty axis elsewhere. Empty
axes allow any base and reject all labels. A bad axis or label,
including a bad lane, raises `ArrayError.index_out_of_bounds`.
An unrepresentable label range or wrong arity raises
`ArrayError.invalid_shape`. No error mutates a cell.

The array mapping in CLRS, *Introduction to Algorithms*, fourth
edition, section 10.1 extends by translating each label p to p−b.
Check the two inclusive endpoints before subtraction so p−b lies
in [0,n) even with extreme labels. Translating every axis gives
exactly one original coordinate and preserves every checked
address. The running offset after k axes is the physical address
of the point with its last r−k coordinates at their lower labels.
This also bounds all partial sums for layouts with mixed signs.

Run `pixi run test-indexed-tensor` and `pixi run example-indexed-tensor`.
The [tests](../tests/test_indexed_tensor.mojo) compare with the pinned
stdlib List and Array, a flat offset formula and TensorView aliases.
See the [Boost comparison](references.md#boostmultiarray-signed-views).

## E274 · Reversing axes

`v.reversed(axis)` returns an alias in O(r) time and metadata.
Preserve all labels and extents. On the specified axis, position
j relative to its lower bound now denotes the original position
n−1−j. On an empty tensor or singleton axis reversal has no effect.
`v.stride(axis)` gives the signed physical step in elements in O(1).
It returns zero if two adjacent positions do not exist. Both
operations require an axis in [0,r) even for an empty view.

Let o denote the original offset of the lowest labels and s the
axis stride. Moving o by (n−1)s and negating s produces exactly
the desired translation. The displacement fits in Int because
the old and new starting addresses are both valid. Negation is
safe for the same reason. Reversal is a bijection and its own
inverse. Different axes can be reversed independently.

Use `v.zero_based().matrix()` on rank two for a zero-based matrix
alias, or `pack_tensor[w](v.zero_based())` to copy scalar cells
in the new order. Both retain their [original bounds](multi-array.md).
The [tests](../tests/test_reversed_tensor.mojo) compare explicit
flat indices, all eight direction masks at rank three, padding,
alias writes and widths 1 through 16 by powers of two. Run
`pixi run test-reversed-tensor` and `pixi run example-reversed-tensor`.

## E275 · Signed strides

`v.slice(start,counts,steps)` takes three `Array[Int,r]` arguments.
For each axis independently, start is a label, count is the
number of positions and step is a signed increment in label units.
Select start + j × step for j in [0,count). Return a zero-based
IndexedTensorView. Call `reindexed` to choose another label range.
The operation costs O(r) time and metadata. No cell is read or
written. Ordinary TensorView slices retain their positive-step
requirement.

Reject zero steps with `invalid_step`, negative counts with
`invalid_shape` and invalid positions with `index_out_of_bounds`.
Check each axis even when another axis is empty. A zero count
permits start anywhere from b through b+n if representable. It
requires no address calculation. A positive count needs a valid
first label. With p = start−b and h = count−1 > 0, require

- step ≤ ⌊(n−1−p)/h⌋ when positive
- step ≥ −⌊p/h⌋ when negative.

These conditions put both endpoints and therefore all selected
positions in range. They avoid multiplying invalid inputs and
never negate Int.min. Steps of any nonzero magnitude work for
singletons. Each axis selects distinct coordinates monotonically.
Thus the product selects distinct parent cells, with no change in
alias guarantees. Compute a new physical step only if a pair of
neighbors exists. This product fits because it is a difference of
two live indices. Empty results keep the original physical base
and have all strides zero.

Run `pixi run example-signed-tensor-slice` and
`pixi run test-signed-tensor-slice` for [short exhaustive intervals,
reversal composition, unused strides and packing through the
last physical cell](../tests/test_signed_tensor_slice.mojo).

## E276 · Nested slices and fixed coordinates

At rank r > 1, `v.fixed(axis,label)` fixes one axis and returns
an IndexedTensorView of rank r−1. Retain the remaining axes in
order with their current labels and strides. Require a valid
axis and label, otherwise raise `index_out_of_bounds`. An empty
axis has no valid labels and cannot be fixed. A different empty
axis remains empty. Time and new metadata are O(r). At rank one,
use ordinary indexing to borrow the selected cell.

Fixing the coordinate contributes the constant offset p × stride
for that axis. Drop it from the sum and add the constant to the
physical base when a cell exists. Divide the logical count by
the size of the fixed axis, which is positive after validation.
Every output label tuple then has a unique parent, and every
parent with the fixed label has a corresponding tuple. This
ensures distinct addresses after any chain of signed slices,
reversals, reindexing and projections. Intermediate views may
expire independently of the original storage. Each returned
view owns its complete metadata, so lookup cost depends only
on the final rank.

Run `pixi run example-tensor-plane` and `pixi run test-tensor-plane`.
The [tests](../tests/test_tensor_plane.mojo) trace mixed steps
through up to four dimensions, compare every storage element
after writes and exercise move-only cells.

### Contiguous runs during packing

Starting with an innermost step s of +1 or −1, a run of L
elements can absorb the preceding axis when its stride equals
sL. The next row then starts exactly one more step beyond the
last element. A singleton axis introduces no displacement. This
permits one reverse load sequence through a fully reversed dense
view, including across short rows. Padding or an opposite row
direction breaks the run. The bounds on every load and on the
scalar tail are unchanged.
