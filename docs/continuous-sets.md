# Joining mixed-bound interval sets

Use `ContinuousIntervalSet[T]` for finite unions of
[continuous intervals](continuous-intervals.md) with arbitrary open
and closed endpoints. Use [IntervalSet](interval-algebra.md) when
all components are half open. The coordinate type must have stable
independent copies and a total order. Exclude NaN endpoints. Treat
every gap between distinct values as nonempty, even with integer
coordinates. No endpoint arithmetic or successor is needed.
All bounds below exclude element operations.

## F349 · Canonical insertion

Construct an empty set in O(1). `len(s)` counts components in O(1).
`s.ranges()` returns an independent list of ordered nonempty ranges,
empty for the empty set. This and copying the owner take O(1+n)
time and space for n components. A move takes O(1). Destruction
visits n elements. The buffer can keep capacity from earlier growth.

`s.add(x)` borrows x and unites it with s. Empty intervals, including
reversed ones, are ignored. Stored components are ordered and
separated by an uncovered gap or an omitted point. At a shared
coordinate a single included endpoint suffices to join two ranges.
Two open ends leave a hole that a closed singleton can bridge.

Binary search finds the first component that has no gap before x
or lies to its right. All components joined by x are consecutive.
Replace them by the earliest lower and latest upper boundary, with
closed endpoints preferred at ties. A component separated from x
and its former neighbor stays separate. Compact the suffix once.
Worst-case time is O(1+n), with O(1) scratch except O(1+n) storage
during buffer growth. Appending a separated range in ascending
order takes amortized O(1).

## F350 · Removal and splitting

`s.remove(cut)` borrows the interval and subtracts it from s.
Ignore empty and reversed cuts. Empty sets and disjoint cuts stay
unchanged. Removing a closed singleton inside a component leaves
open ends on either side. An open cut can leave singleton ends.
No coordinate adjustments are made.

The affected components form one run. A single overlap can leave
zero, one or two pieces. Across multiple overlaps only the first
and last can leave a piece each. Use the
[interval difference](continuous-intervals.md) on those boundaries,
drop covered interiors and move the suffix once. Since subtraction
cannot close an existing gap, no joining step is needed. Worst-case
time is O(1+n) with O(1) scratch except for O(1+n) possible buffer
growth on a split. No slots move on disjoint cuts.

## F351 · Whole-set intersection

`a.intersection(b)` borrows both sets, permitting aliasing. Return
a new owner independent of both inputs. Either empty gives empty.
For n and m components use O(1+n+m) time, O(1) scratch and O(1+k)
output storage for k common components.

Walk both lists in increasing order. Emit each nonempty pairwise
intersection. Advance past the smaller upper coordinate, or past
both when equal. A later component cannot overlap a discarded one.
In particular, at a tied upper coordinate, any next component
starting at that coordinate must exclude it. Consecutive emitted
pieces inherit an uncovered point or gap from at least one source.
They are already canonical and need no further joins.

## F352 · Membership

`s.contains(p)` and `p in s` test a point. `s.covers(x)` and
`x in s` test an entire interval. Every set covers the empty
interval. The empty set contains no points. Queries borrow the
set and operand without copying. Use O(1+log(1+n)) time and O(1)
space. Binary search finds the last lower coordinate at most the
point or the interval start. Only that component can contain it.
If an open lower end excludes the queried point, any previous
component must also miss it. A nonempty interval spanning a gap
cannot be contained.

For numeric points use `count_interval_members[width](s, points)`
to count matches with multiplicity. NaN points miss. Either input
empty returns zero. The default width one performs scalar searches.
With power-of-two widths from 2 through 64, at least one full group
and up to eight components, sum the counts from independent
[interval predicates](continuous-intervals.md). Disjointness prevents
double counting. Use scalar-aligned full groups and scalar tails.
This path takes O(1+q) time with at most eight passes over q points.
Larger sets or shorter inputs use scalar searches in O(1+q(1+log(1+n)))
time. No input escapes. Use O(width) temporary space.
