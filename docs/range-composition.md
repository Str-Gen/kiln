# Range composition

A transform scan computes offsets while reading the original records.
An indexed view names positions without copying their values. An
adjacent filter decides from consecutive observations, so it can also
report the starts of equal runs. The [four examples](#examples) use
the public package.

## Transform scans

```mojo
from std.collections import ImmSpan
from datastructures import IntSum, transform_exclusive_scan

var words: List[String] = ["cat", "a", "window"]
var offsets = transform_exclusive_scan[IntSum](
    ImmSpan(words), lambda word: word.byte_length()
)
# [0, 3, 4]
```

Write a₀ for the initial value and aᵢ₊₁ for
`M.combine(aᵢ, op(xᵢ))`. The exclusive result at i is aᵢ. The
inclusive result is aᵢ₊₁. Both contain exactly n entries in a
new list, empty for an empty source. The initial value defaults
to `M.identity()`. Pass an explicit seed as the third argument.
The source is never retained in the result.

- `transform_inclusive_scan[M](source, op)` and
  `transform_exclusive_scan[M](source, op)` accept an immutable
  span or a finite mutable iterator. An operation borrows each
  examined item and returns a value of `M.Value`. It runs once per
  item in order, including the last in exclusive mode. An iterator
  is consumed through its first `StopIteration` and must yield
  droppable values. No source copy is needed for spans. Use
  a [Monoid](scan.md) with representable combines and output size.
  O(n+1) total work, O(1) scratch and amortized constant-time
  appends for constant-cost calls, pulls and value operations.
- `transform_inclusive_scan[M, w](source, policy)` and
  `transform_exclusive_scan[M, w](source, policy)` borrow an
  immutable scalar span or a `StridedView`. They take ownership
  of a pure [LaneTransform](lazy-ranges.md#independent-simd-lanes).
  Its `Input` must match the source dtype, its `Output` the
  `dtype` of `M`. The latter is a `LaneMonoid`, a monoid with
  `Value = Scalar[dtype]` and a static `combine_lanes[w]`
  agreeing pointwise with `combine`. The policies accept width
  one plus the chosen power of two up to 64. One is the default.
  An output byte count exceeding `Int.max` raises
  `ViewError.size_overflow` before reading. The examples of
  built-in policies are `IntSum`, `IntMin` and `IntMax`.

A block starts with the mapped values in logical order. At a shift
d of 1, 2, 4, … each lane combines the group d lanes earlier
on the **left** with its own group on the right. Missing left
groups use the identity. By induction the result covers up to 2d
contiguous values ending at that lane. After log₂(w) stages every
lane holds a local inclusive prefix. Prepend the incoming carry
to obtain seeded prefixes. Exclusive output starts with that carry
and uses the prefix one lane earlier. The complete prefix at the
last lane supplies the next carry. Process remaining elements one
at a time. This is the ordered prefix invariant of
[integer scans](scan.md#integer-blocks) with a transform before
the first stage. Like the loop invariants in CLRS fourth edition,
chapter 2, it extends from the empty prefix to the entire sequence.

Require associativity and all intermediate subgroup values to
be defined. Commutativity is unnecessary. For `IntSum` the
unseeded sums can wrap internally in unsigned arithmetic. Every
seeded prefix must fit an `Int`. For order-sensitive floating
point rounding use an ordinary sequential algorithm. There is
no implicit promise of exact floating point associativity.
Counting lane work gives O(1+n+n log w) time and O(w) scratch
plus the output. No mapped list is allocated.

## Reverse and label

```mojo
from std.collections import MutSpan
from datastructures import StridedView, indexed_view

var prices: List[Int] = [4, 8, 7, 9, 3]
var backwards = StridedView[Int, _](MutSpan(prices), 1).reversed()
for cell in indexed_view(backwards.every(2), start=1):
    cell.value() += cell.index
# prices is [7, 8, 9, 9, 4]
```

`v.reversed()` borrows the same n cells in reverse order. For
n > 0 its origin within the span is the previous final cell.
The step changes sign. For n = 0 there is no address calculation.
Reversing twice restores every position. The constructor and
`every(k, start=j)` still require positive factors. Composition
uses the current logical length, truncating to the remaining
number of positions after j. Check the step magnitude against
`Int.max // k` before multiplication even for empty and singleton
views, so negation stays safe. See [position checks](lazy-ranges.md#borrowed-positions).
The pinned builtin `reversed(v)` works on a copyable element
through `ReversibleRange`. Use the view method to retain random
access and to borrow move-only records.

`indexed_view(source, start=0)` accepts a span or a `StridedView`.
The label can be negative. A nonempty view checks
`start <= Int.max − (n−1)` once, raising `ViewError.index_overflow`
on failure. Empty accepts every start. Access at **logical**
position i requires 0 ≤ i < n or raises `ViewError.index_out_of_bounds`.
The returned `IndexedCell` holds a label `index` equal to start+i
and a reference obtained with `value()`. Copying an entry aliases
its cell. Iteration tests the logical position for exhaustion
before forming the next label. The final label may be `Int.max`.

All the views, entries, iterators and derived references retain
the source origin and mutability, including for move-only elements.
Keep the owner in place. Clearing, moving or resizing it invalidates
dependent borrows. View construction, reversal, length, composition,
access, copying and each iterator step cost O(1) time and space.
No element needs copying to obtain a reference.

`indexed_lanes[w](view, op)` accepts a numeric `IndexedView` and
a [LanePairTransform](lazy-ranges.md#independent-simd-lanes)
with `Left = DType.int` and `Right` equal to the source dtype.
It generates labels with `iota` and supplies corresponding logical
values to `apply[w]`, without a list of indices. Keep the source
unchanged while borrowed. The same widths, costs, bounds and
drain behavior as `zip_lanes` apply. A tail uses scalar labels.
A descending block of unit or double spacing can use the existing
contiguous or even-lane loads followed by a reversal. The latter
requires a live extra odd position above the highest selected
address. Otherwise gather only the requested cells.

## Neighbor selection

For input `[90, 50, 60, 55, 60]` a strict rise test yields both
60s if the first value is omitted. Each rise follows a drop.
Comparing against the last value yielded would give a different
sequence.

| Call | First position | Keep subsequent position i when |
|---|---|---|
| `adjacent_filtered(input, pred)` | Yes by default | `pred(x[i−1], x[i])` |
| `adjacent_filtered[False](input, pred)` | No | The same ordered test succeeds |
| `uniqued(input)` | Yes | The pair compares unequal |
| `uniqued(input, same)` | Yes | `same(x[i−1], x[i])` is false |
| `adjacent_filter_lanes[w](input, p)` | Yes unless the second parameter is `False` | The corresponding `matches[w]` lane is true |
| `unique_lanes[w](input)` | Yes | The numeric pair compares unequal |

Inputs are immutable spans or strided views. Use logical order
throughout. Retain the source and predicate captures unchanged
while in use. All adapters return single-pass iterators, empty
for empty input. Construction is O(1). A scalar adapter owns the
callback. It borrows each pair for one test in order only as needed
and copies exactly the results yielded. A pull examining k positions
costs O(1+k) plus callbacks and copies. State is O(1). The first
value never needs a predicate call. Use an equivalence relation
for classes. For an arbitrary relation the rule is still about
neighbors. With numeric equality adjacent zeros share the first
sign, and every NaN begins a new run.

The numeric predicate `LanePairPredicate` names a `dtype` and
provides pure `matches[w](previous, current)` returning one Boolean
lane per pair. Require the same decisions as at width one and O(w)
work. After handling position zero, each full group starting at
i ≥ 1 uses two overlapping loads at i−1 and i. Even the pair at a
block boundary has the right predecessor. The mask is consumed in
increasing lane order. Width one and the final short suffix use
scalar pairs. Choose a power of two from 1 (default) through 64.
A pull may buffer w−1 more matches or scan the entire remainder.
Adapter state costs O(w), total traversal O(n+1).

All six forms provide `collect()` to return the remaining values
in a fresh list and leave the iterator exhausted. Repeated drains
are empty. For r remaining inputs and buffered matches this costs
O(1+r) plus callback and copy costs. Scalar adapters store O(k)
output for k emitted items with amortized O(1) append. Numeric
collection reserves at most r entries. No additional heap scratch
is needed. The iterator stores a bit for each pending hit. It
rereads the corresponding cell during individual pulls.

On a target with SSE4 or NEON, mixed groups of at least 16 signed
or unsigned bytes use a shared 2 KiB constant table. Each possible
eight-bit mask maps to eight byte indices. Its prefix lists the
selected lanes in order and its padding contains zeros. Join two
such rows, adding eight to the high half, and shuffle a 16-byte
block. Store the low half followed by the high half at the next
retained position, possibly overwriting padding. Each half keeps
at most eight bytes, so the writes stay within the group already
appended to the list. Shrink once to discard padding. Other targets
can use lane stores or hardware compression where available.
See [selection and masking](lazy-ranges.md#independent-simd-lanes).
Use [adjacent_runs](sequence-rearrangement.md) when counts are
needed as well.

## Examples

| Task | What it shows |
|---|---|
| [example-transform-scan](../examples/transform_scan.mojo) | Word offsets |
| [example-indexed-view](../examples/indexed_view.mojo) | Writable backwards positions |
| [example-adjacent-filtered](../examples/adjacent_filtered.mojo) | Rises |
| [example-uniqued](../examples/uniqued.mojo) | State changes |

Run these with `pixi run`. Pinned Mojo 1.3.0 already provides
`map`, `filter`, `enumerate` and `reversed`. The native tests
compare mapped values, scalar selection over the index range,
labels and backwards order directly. They also recompute prefixes,
count callback visits and payload copies, and compare run heads
with the first representatives of F016. See
[Boost configurations](references.md#range-composition-panels)
and the [wave review](f-series/review-wave14.md).
