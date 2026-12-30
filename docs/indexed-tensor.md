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
