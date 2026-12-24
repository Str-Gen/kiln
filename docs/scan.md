# Prefix scans

Use exclusive sums to turn batch lengths into start offsets. Inclusive sums
give the corresponding ends. Repeated offsets preserve empty batches.

```mojo
from datastructures import IntSum, exclusive_scan, inclusive_scan

var counts: List[Int] = [3, 0, 2, 4]
var starts = exclusive_scan[IntSum](Span(counts))  # [0, 3, 3, 5]
var ends = inclusive_scan[IntSum](Span(counts))    # [3, 3, 5, 9]
```

Both span overloads borrow a read-only span, accept an optional starting value
as their second argument (default `M.identity()`), and return an independent
`List[M.Value]` of the same length. Empty input yields an empty list.
A subspan works without copying the source. There is no terminal sentinel.
For CSR offsets append the total, including zero for an empty graph.

## Fused mapping

Use [transform scans](range-composition.md#transform-scans) to map
borrowed records or consumed items while building prefixes. They share
the ordered append and integer block implementation here. A pure
`LaneTransform` can also feed a `LaneMonoid` directly in registers.
This supports custom noncommutative operations, minimum and maximum
as well as addition.

## Iterator input

Pass a finite mutable iterator of `M.Value` to consume it in order through
its first `StopIteration`. The [lazy range example](lazy-ranges.md) scans
a transformed filter without materializing either intermediate list.
Both scans use the same initial value and combine each input once,
including the final input to an exclusive scan. Empty yields an empty
list. No source borrow is kept by the scan. The result must fit in a list.
With constant-time pulls and value operations this takes O(1+n) time
including amortized appends, O(1+n) output and O(1) additional state
apart from list growth. Iterator scans use scalar order. The width
parameter below applies to spans.

## Contract and proof

Supply a [Monoid](../src/datastructures/monoid.mojo) with a pure associative
combine, two-sided identity, and independent value copies. Order matters.
String concatenation works. Every intermediate result must be representable,
including the final combine for exclusive scans. Integer sums assume no overflow.

Before index i, the accumulator is the left fold of the seed and elements
in [0, i). This holds initially because the prefix is empty. Combining with
element i establishes the invariant for i+1. Exclusive mode emits the old
accumulator and inclusive mode emits the updated value. A compile-time
Boolean selects the implementation. The exclusive path moves the old value
into the output after computing its successor.

With constant-cost values the loop takes Θ(n+1) time, Θ(n+1) output storage
and O(1) scratch. For strings account for all stored prefix bytes, potentially
quadratic. These are sequential operations. The running total in CLRS,
*Introduction to Algorithms*, fourth edition §8.2 (counting sort), is an
inclusive sum of frequencies.

Mojo 1.3 has no direct prefix scan. The default tests use stdlib `sort`
on fresh prefixes to verify inclusive and exclusive minima and maxima.
They independently recompute sums and check order with owned strings.

Run `pixi run test-scan` and `pixi run example-scan`. See the
[Boost comparison](references.md#boostalgorithm-prefix-scans) for the external oracle.

## Integer blocks

Use `inclusive_scan[IntSum, width]` or `exclusive_scan[IntSum, width]`
with a positive power of two, e.g. `simd_width_of[Int]()` from `std.sys`.
Width one retains the scalar fold. Only the exact `IntSum` policy can
regroup additions. Every **seeded** prefix, including the final one,
must fit in `Int`. No additional subrange precondition applies.

For a b-bit Int, bitcast to UInt and add modulo 2^b. This respects addition
even when a partial group overflows signed arithmetic, e.g. seed −1 with
inputs [Int.max, 1]. After the shift by d = 1, 2, 4, … each lane sums the
last up to 2d elements ending there. Zero fill truncates at the block edge.
Adding the previous block's final residue gives the true prefix modulo 2^b.
Exclusive mode shifts the local prefixes one more lane before adding that
same carry. The signed bitcast is exact because each emitted mathematical
prefix fits. A scalar tail needs only the new carry.

There are log₂(width) shuffle/add stages per full block. Charging per lane
gives O(n log(width) + n + 1) work, Θ(n+1) for fixed width, with O(width)
temporary lanes and a single owned output. Only scalar alignment is needed.

Width one remains the default. See [measurements and generated code](algorithm-benchmarks.md#integer-scans)
and the [extended Boost replay](references.md#extended-integer-scan-replay).
