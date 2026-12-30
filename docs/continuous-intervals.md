# Continuous intervals with explicit bounds

[Joining sets and maps](interval-algebra.md) store half-open ranges.
Use `ContinuousInterval[T]` when endpoints themselves matter, for
example to distinguish removing a point from adjoining two open
spans. See CLRS, fourth edition §17.3, for the closed-interval
overlap test. Here each equal endpoint comparison also considers
the two inclusion decisions at that point.

## F253 · Choose the endpoints

[Example](../examples/interval_bounds.mojo) · [Tests](../tests/test_interval_bounds.mojo)

`ContinuousInterval(low, high, bounds)` consumes the two coordinates
and keeps their original order and spelling. Use a stable total
order consistent with equality. Floating coordinates must exclude
NaN. Use `IntervalBounds` to decide which endpoints to include.

| Policy | Notation | Includes low | Includes high |
|---|---|---|---|
| `right_open` (default) | [a,b) | yes | no |
| `left_open` | (a,b] | no | yes |
| `closed` | [a,b] | yes | yes |
| `open` | (a,b) | no | no |

The names specify both tests. A reversed pair is empty. Equal
coordinates enclose a singleton only under closed bounds. Between
any two distinct ordered coordinates there is a gap containing
points, even if T can only encode its boundaries. In particular
(1,2) with Int endpoints is nonempty. No rounding, successor
arithmetic or implicit conversion to a discrete interval occurs.

- `lower()` and `upper()` borrow coordinates, even on empty input.
  Finish using them before moving or dropping the interval.
  `bounds()` returns the policy by value. Its `includes_lower()`
  and `includes_upper()` report the inclusion decisions in the table.
- `is_empty()` and `is_singleton()` test the cases above.
  Boolean conversion means nonempty. Equality compares represented
  sets, so all empty intervals compare equal. Two nonempty sets
  coincide exactly when both boundary positions and inclusions agree.

Construction, moving, testing and queries use constant time and
space plus coordinate costs. Copying is available when T can be
copied and duplicates both coordinates. The pinned
`std.collections.interval.Interval` supports ordered [a,b)
inputs with additional endpoint trait requirements. Its equality
compares stored endpoints, including those of empty intervals.

## F254 · Test membership and coverage

[Example](../examples/interval_membership.mojo) · [Tests](../tests/test_interval_membership.mojo)

`point in window` and `window.contains(point)` apply both endpoint
tests. Each comparison is strict at an open end and permits equality
at a closed end. `window.covers(part)` and `part in window` require
both ends to enclose the corresponding ends of part. At equal
coordinates, every endpoint included by part must also be included
by window. Every window covers the empty set. These are O(1) tests
plus coordinate comparisons. No argument is copied or retained.

`IntervalPredicate(window)` takes an independent value snapshot of
a numeric interval of ordinary integer or floating SIMD scalars.
It implements [LanePredicate](sequence-rearrangement.md#stable-partition) and can select
values in [bounded copies](bounded-selection.md). Construction,
copying and storage cost O(1). Use non-NaN coordinates. Point
queries including NaN return false for NaN lanes.

- `matches[width](group)` returns one Boolean lane per input, at
  O(width) work, independent of lane order.
- `count[width](points)` borrows a read-only span for the call and
  counts all the points inside, including repetitions. The default
  width is one. Supply a power of two from 1 to 64. Empty input and
  empty intervals yield zero. No padding or extra alignment required.
  Each complete group contributes its mask population count and
  remaining points use the scalar test. No group can contribute
  more than its length. O(1+n) work, O(width) scratch and no
  storage allocation.

## F255 · Intersect two intervals

[Example](../examples/interval_intersection.mojo) · [Tests](../tests/test_interval_intersection.mojo)

`a.overlaps(b)` tests for a shared point. Empty intervals never
overlap. For two nonempty intervals, they are disjoint exactly when
one ends before the other starts, or they meet at a coordinate
excluded by at least one of the two adjoining ends. The test only
borrows, so move-only endpoints work.

`a.intersection(b)` requires copyable coordinates. Return an owned
interval with the later lower bound and earlier upper bound, even
on empty or disjoint input. At a tie, include the coordinate only
if both tests on that side permit equality. The result satisfies
both input tests at each end and excludes no point that passed both.
A point contact may therefore give a closed singleton. An empty
result may retain reversed or coincident coordinates.

Both calls take constant time and space plus coordinate costs. They
leave inputs unchanged and retain no borrows. Intersection copies
two coordinates. The pinned Interval requires overlapping arguments
for intersection. Compare its outputs on nonempty overlapping
half-open cases and its overlap predicate on nonempty inputs.

## F256 · Subtract an interval

[Example](../examples/interval_difference.mojo) · [Tests](../tests/test_interval_difference.mojo)

`a.difference(b)` borrows both intervals and returns a
[StaticVector](static-vector.md) of up to two independent nonempty
intervals, ordered from left to right. Endpoints must be copyable.
An empty a gives no pieces. For nonempty a and no overlap (including
empty b), return a copy of a. Full coverage leaves no pieces.

With overlap, a left piece exists exactly when a starts strictly
earlier in the boundary order. Keep its original left end. At the
cut, include the lower coordinate of b exactly when b excludes it.
Apply the symmetric rule to the right piece. A cut at a shared
coordinate can thus leave a singleton. Each point of a outside b
satisfies exactly one of these two complementary tests, and every
point within b satisfies neither. A single interval has just two
ends so the fixed capacity always suffices.

This takes O(1) work and inline storage plus the cost of copying two
coordinates per returned piece. The vector itself performs no heap
allocation. No input is changed and no input borrow escapes.
