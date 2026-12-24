# Lazy ranges

Pull only the records you need, or feed a single-pass source straight to
a [prefix scan](scan.md). In this example the three retained squares
produce `[9, 34, 70]`. Only the result needs a second list.

```mojo
from datastructures import IntSum, filtered, transformed, inclusive_scan

var items: List[Int] = [-4, 3, 5, -2, 6]
var keep = filtered(items, lambda x: x >= 0)
var squares = transformed(keep^, lambda (x: Int) -> Int: x * x)
var sums = inclusive_scan[IntSum](squares)
```

Run `pixi run example-transformed` for the
[complete example](../examples/transformed.mojo). See also
[stride](../examples/strided_view.mojo), [filter](../examples/filtered.mojo)
and [zip](../examples/zip_view.mojo).

## Borrowed positions

`StridedView[T, _](span, step, start=0)` takes an immutable or mutable
span. The step must be positive and the start in `[0, len(span)]`.
For an empty suffix its length is zero. Otherwise the length is
`1 + (len(span) - start - 1) // step`. Every valid logical index `i`
then has `offset(i) = start + i * step` in the original span. Neither
the count nor the last valid address needs a potentially overflowing
round-up. Iteration adds `step` only when a successor exists.

- `v[i]` borrows the original cell, writable if the span was mutable.
  `v.step()` measures signed spacing in original cells. `v.every(k, start=j)`
  applies the same checks to logical coordinates and multiplies the steps.
  The magnitude must fit in `Int` even on empty and singleton views.
  [Reverse a view](range-composition.md#reverse-and-label) to obtain
  a negative step. Use `indexed_view` to attach consecutive labels
  independent of physical spacing.
- A direct `for` loop can borrow even move-only elements. For copyable
  elements the `Iterator` interface can materialize owned values.
  `pack_strided[width](v)` returns an independent list of scalar elements.
  Choose 1 (default), 2, 4, 8 or 16. An empty view packs to an empty list.
- `zip_view(a, b)` accepts two spans or two strided views. Types, origins,
  mutability and strides may differ. The length is the smaller length,
  possibly zero. `policy=ZipPolicy.equal` rejects unequal lengths before
  reading either source. Both policies know the stopping point in advance.
- `pairs.left(i)` and `pairs.right(i)` lend checked references, including
  to move-only objects. Each follows the corresponding source's mutability.
  Aliased positions observe the same writes. With two copyable types,
  `pairs[i]` and iteration copy both elements of a requested pair. There
  is no extra pull to find the shorter end.

All indices are zero-based, with `0 <= i < len(view)`. Failures raise
`ViewError.invalid_step`, `invalid_start`, `step_overflow`,
`index_out_of_bounds`, `index_overflow` or `length_mismatch`. Errors leave the source
unchanged. View construction, copying, length, indexing, composition
and each iterator step cost O(1) time and space plus any element copies.
Copies retain the same borrows. Keep backing storage alive and stable
until all dependent views, references and iterators are dead. Moving,
clearing or reallocating an owner invalidates the borrowed storage.

See [neighbor selection](range-composition.md#neighbor-selection)
to keep values based on the immediately preceding input or to
produce a lazy stream of run heads.

## One-pass adapters

`filtered(source, predicate)` borrows each examined element for a
non-raising Boolean test, drops rejected values and transfers matches.
`transformed(source, function)` passes each requested value to a
non-raising function and transfers its result. Both create the input
iterator and take ownership of the callback immediately. Neither pulls
during construction. A callback runs exactly once per examined input, in
order. Breaking early discards the remaining iterator without invoking
more callbacks. The first `StopIteration` is permanent, including for
sources that could later resume. Empty input invokes neither callback.

An `Iterable` stays borrowed. A borrowed `List` uses an `ImmSpan` over
its elements so the compiler tracks the element storage through the
iterator. Pass an `IterableOwned` with `^` to transfer it, including
move-only records. A transform may return a different, move-only type.
Retain all sources and callback captures for the duration of their
borrows. Use `next(it)` to advance or `for x in it^` to consume the rest.
The adapter performs no allocation. Beyond its captured iterator and
callback it uses O(1) space. A transform pull takes O(1) adapter work.
A filter pull examining k elements takes O(1+k), including the possible
scan to exhaustion. With an infinite source a match need never arrive.
These bounds exclude the costs of underlying calls, copies and destruction.

## Independent SIMD lanes

Use explicit lane policies for pure, position-independent operations.
The iterator may compute ahead within one group. Every output lane must
equal the width-one operation on its own inputs in O(1) work per lane.
Keep inputs unchanged while the iterator is live.

| Constructor | Policy | Result |
|---|---|---|
| `filter_lanes[w](source, p)` | [LanePredicate](sequence-rearrangement.md) with `dtype` and `matches[w]` | Matching values in order |
| `transform_lanes[w](source, op)` | `LaneTransform` with `Input`, `Output` and `apply[w]` | One converted scalar per input |
| `zip_lanes[w](pairs, op)` | `LanePairTransform` with `Left`, `Right`, `Output` and `apply[w]` | One converted scalar per pair |

The first two accept a scalar `ImmSpan` or `StridedView`. The third
accepts a scalar `ZipView`. The dtypes must agree at compile time. Use
width 1 (default), 2, 4, 8, 16, 32 or 64. Width one and short tails read
individual values. Full groups load contiguous spans directly. A step
of two permits two loads and a compile-time even-lane shuffle only when
the extra odd position is live. Negative steps of the same magnitude
load from the low address and reverse the lanes. Otherwise gather the
exact positions.
The same reader serves [tensor packing](multi-array.md).

An iterator holds O(w) state without allocating. Each completed group
has at most w−1 unread results after a successful pull. A filter drains
the lowest set bit of its match mask first. Its `bounds()` lower bound
counts buffered matches and the upper bound also counts unread inputs.
A map reports its exact remaining length via `len` and `bounds()`.
Full traversal costs O(1+n) including n input positions. A single filter
pull may scan the rest. A single map pull costs at most O(w).

`it.collect()` drains the remaining results, including buffered lanes, to
a fresh list. Subsequent calls give empty lists. For r remaining inputs
and buffered results this costs O(1+r) time, O(w) temporary values and
at most r logical output slots. A filter waits for its first match before
reserving space for the remaining upper bound. A map detects an output
byte count that cannot fit in `Int` before advancing and raises
`ViewError.size_overflow`. No checked allocation error is promised for
physical memory exhaustion.

These are prefix invariants in the sense of CLRS fourth edition, chapter
2. At every boundary the yielded values are the scalar result for the
examined prefix minus exactly the ordered, pending lanes. Pulls drain
those lanes before a new group. A scalar tail extends the same invariant
to exhaustion.

The pinned `std.iter` provides `filter`, `map` and `zip`. Tests compare
their overlapping output semantics directly. Kiln adds fused exhaustion,
move-only transform results, explicit common-prefix bounds, mutable
indexed access and lane policies. `Span` already covers contiguous
subranges. See the [Boost.Range and Iterator protocol](references.md#lazy-range-panels)
and [measurements](f-series/review-wave10.md) before choosing a width.
