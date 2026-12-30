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
