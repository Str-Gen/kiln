# Rearranging sequences

Use these operations on borrowed spans. Indices start at zero relative to
the span. No borrow escapes. Mutable operations can change which record is
at a position. They keep the length and storage of the input. All numeric
widths are compile-time powers of two from 1 through 64. Width one provides
a scalar baseline. Full vector loads use scalar alignment, followed by
scalar cleanup on the remaining live elements.

| Goal | API | Example |
|---|---|---|
| Put source record p[i] at position i | `apply_permutation(values, p)` | [Reorder two columns](../examples/permutation.mojo) |
| Move matches ahead of the other records | `stable_partition(values, selected)` | [Threshold and text length](../examples/stable_partition.mojo) |
| Combine two sorted spans, retaining duplicates | `merge_sorted(a, b)` | [Sorted streams and custom ties](../examples/merge_sorted.mojo) |
| Count consecutive repetitions | `adjacent_runs(data)` | [Bytes and custom classes](../examples/adjacent_runs.mojo) |

## Permutations

For input `["a", "b", "c"]` and order `[2, 0, 1]`, the output is
`["c", "a", "b"]`. The inverse `[1, 2, 0]` restores the input. In
contrast, [next_permutation](range-operations.md) computes the next
lexicographic arrangement.

`invert_permutation(p)` returns an owned inverse. It scans from the left
and records `q[p[i]] = i` in a list initialized with −1. An out-of-range
index gives `PermutationError.invalid_index`. A second use of an index
gives `duplicate_index`. Report the first bad entry. n distinct indices in
[0,n) necessarily fill every slot. The input stays unchanged. Time is
O(n+1) with O(1) scratch beyond the n outputs.

`apply_permutation(values, p)` checks length first and raises
`length_mismatch` for a mismatch. Validation and inversion finish before any
mutation. Elements only need `Movable`. Empty orders and empty inputs work
together. For one column, allow n temporary indices, O(n+1) work and fewer
than n swaps on nonempty input. At a position i whose record belongs at j,
swap i with j and carry the displaced record's destination back to i.
Position j is final. A cycle of length k takes k−1 swaps. Equivalently, for
c cycles counting fixed points, this takes n−c transpositions. This is
minimal because any transposition splits one cycle or joins two.

For multiple columns construct `plan = Permutation(p)`. It validates p,
owns a copy and records the same transpositions. The plan stays valid
after p changes or is destroyed. Construction and independent copies take
O(n+1) work and space. `len(plan)` and `plan.swap_count()` are constant-time.
`plan.apply(values)` replays the swaps. `plan.apply_inverse(values)` undoes
them in reverse order. Both check length first and need O(1) scratch
and O(1+n−c) work including swaps.

`plan.gathered[width](input)` returns a fresh numeric list in plan order.
The width defaults to the target lane count. After checking length it
gathers independent groups using the validated source indices. The entire
input is read-only. Work is O(n+1) plus n output slots and O(width)
scratch. In-place swaps have a dependence on earlier positions in their
cycle and do not use simultaneous gathers.

## Stable partition

Pass a callable `selected(record) -> Bool`. The result is a split k, so
the first k records match. Relative order within each class is unchanged.
Every input, including a move-only record, is tested once from left to
right before the first move. Empty input and no matches give zero.
All matches give n.

The [scalar loop](../src/datastructures/stable_partition.mojo) assigns a
rank in either the selected or rejected group. It temporarily stores each
rejected rank as its bitwise complement. Once k is known the decoded ranks
plus k fill [k,n), disjoint from [0,k). This is a permutation, so the
[cycle loop](../src/datastructures/permutation.mojo) establishes both
stability and linear work. It uses n scratch indices, no element copies and
at most n−1 swaps when n is positive. [Gather](sorted-operations.md)
partitions each side of its pivot using the same routine.

For numeric records pass an instance implementing `LanePredicate`. Supply
an associated `dtype` and a pure `matches[width]` method returning one
boolean per lane. Its state can include a runtime threshold. The compiler
checks the associated type against the input. Use `stable_partition[w]`
to select a width, or omit w to use the target width. The method is called
once per full group and once per tail scalar. It must agree with the
one-lane result independently in every lane.

Before allocating, keep an untouched prefix of matching groups followed by
rejects. Allocate only when a mixed group appears or a match follows a
reject. Save any pending rejects. For i processed slots and k accepted
values, the two output prefixes have lengths k and i−k. Load a whole
group before writing either prefix. Neither cursor can overtake unread
input. Use compressed stores for wide groups and supported AVX-512 lanes.
Otherwise write each lane to both cursors and advance only the matching
one. The other store is disposable. Finally copy the saved rejects behind
the accepted prefix. This takes O(n+1) work and up to n scratch scalars
plus O(width) registers. All-match and no-match cases need no buffer.

## Two sorted inputs

Require both spans to be sorted by the same strict weak ordering. Use
`<` or pass `less(a, b)` as the third argument. The spans may overlap.
Their combined length and storage must fit in a list. Return an independent
list with both copies of a tied pair, taking records on the left first.
An empty side contributes no records. With sizes n and m the generic
implementation takes O(n+m+1) work, at most max(0,n+m−1) comparisons,
n+m copies and O(1) scratch in addition to the result. The smallest
unconsumed record is a head of one of the inputs. Taking that head and
retaining the tie rule proves the prefix invariant of MERGE in CLRS
fourth edition, section 2.3.1. The [merge-sort tree](blue1/merge_sort_tree.md)
uses this operation at each internal node.

For numbers sorted in ascending order without NaNs, use `merge_sorted[w]`
to select the numeric implementation. It also preserves the bit patterns
and ordering of equal signed zeros. An endpoint check can certify a full
block from one input. Two vector comparisons can also prove strict
alternation, allowing two compile-time shuffles to place both groups.
For a left-first pair this requires `a[i] <= b[i] < a[i+1]` throughout,
including the next left head beyond the block. The right-first case
requires `b[i] < a[i] <= b[i+1]`. If neither condition holds, commit w
ordinary head comparisons before trying again. Every O(w) check thus
pays for at least w outputs. The overall bound remains linear with
O(w) scratch. See [inplace_merge](sorted-operations.md) for neighboring
runs in a single mutable span.

## Adjacent runs

`adjacent_runs(data, same)` calls `same(previous, current)` once per
adjacent pair in order. Use an equivalence relation to group classes.
The default is equality. Nonadjacent repetitions remain separate. The
result owns `AdjacentRun` records with a copy of the first `representative`
and the positive `count`. Empty gives an empty list. Numeric equality
keeps the first zero's sign and puts each NaN in a separate run.

`adjacent_runs[w](data)` compares two full vectors shifted by one
element. Pack unequal neighbors into a mask in traversal order. Removing
the lowest set bit reports the next run boundary. The open run spans
groups until a change or end of input. For r runs, n inputs and
constant-cost element operations, both implementations perform n−1
neighbor tests on nonempty input, r copies, O(n+1) total work with
amortized constant-time append, O(r) result storage and O(1) scalar or
O(w) vector scratch. Copies, moves and comparisons carry their element
costs for general types.

## Checks

The pinned stdlib exposes stable sorting and rank partitioning. Stable
sorting of concatenated records also checks tie order. Its rank
partition does not promise stable predicate groups. The [permutation](../tests/test_permutation.mojo),
[partition](../tests/test_stable_partition.mojo), [merge](../tests/test_merge_sorted.mojo)
and [runs](../tests/test_adjacent_runs.mojo) tests use direct indexing,
filtered lists, stable sorting and reconstruction. See the [Boost
protocol](references.md#sequence-rearrangement-panels) and [wave
review](f-series/review-wave04.md).
