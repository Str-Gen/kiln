# Set operations on sorted ranges

Run `pixi run example-sorted-sets` for [posting lists and duplicate event
IDs](../examples/sorted_sets.mojo). Import the four functions from
`datastructures`. Use e.g. `set_intersection(left, right)` or
`set_union(left, right, by_id)`. Both inputs must already be sorted
by the same strict weak order, defaulting to `<`. A third positional
argument is a non-raising, possibly capturing predicate `less(a, b)`,
as for [binary search](bounds.md). Neither input is sorted or validated.
Exclude unordered values such as NaNs under ordinary floating point
comparison, or provide an appropriate ordering.

Inputs borrow independent immutable spans of the same element type.
They may coincide or overlap. Results are new lists, with one element
copy per output record. No input changes, invalidation of input borrows
or retention of the spans. Copies have the element type's usual sharing
semantics. Move-only elements cannot in general be returned by value
while retaining both inputs. As with List, sizes and allocation arithmetic
must fit, sufficient memory must be available and allocation failure is
not a recoverable error.

Records tie when neither precedes the other. For each equivalence class,
pair records from the start of each run, preserving order. Let L, R be
the runs, a and b their lengths and p = min(a,b).

| Call | Output count | Surviving records in order |
|---|---:|---|
| `set_union` | max(a,b) | L then R[p:] |
| `set_intersection` | p | L[:p] |
| `set_difference` | max(a−b,0) | L[p:] |
| `set_symmetric_difference` | abs(a−b) | L[p:] or R[p:], whichever remains |

With one input empty, union and symmetric difference copy the other
input, intersection is empty and difference copies the left input.
Two empty inputs always give an empty list. Equal keys with different
payloads make the source choice observable, even for union.

## Scalar merge and output storage

Following the merge invariant of CLRS, fourth edition §2.3.1, the cursors
point at the first unprocessed records. The result so far contains exactly
the required contributions of discarded records, in order. A strictly
earlier head can never match a later record in the opposite range. Process
it alone. Equivalent heads form the next pair and advance together. Emit
only the left record for pairs in union and intersection. Once either
range ends, all remaining records are unpaired. The operation is selected
at compile time. No input or intermediate lists are materialized.

For lengths n and m each iteration consumes at least one record and
makes at most two comparisons. At most max(0,n+m−1) iterations precede
the final tail copy. For r results the kernel copies r elements and
uses O(1) scratch beyond output storage. Union starts with capacity
max(n,m), difference with max(n−m,0) and symmetric difference with
abs(n−m). Each lower bound is at most r. Intersection starts at zero,
even if both inputs are large. The pinned List doubles on append from
positive capacity and starts at one otherwise. Extending by a tail grows
to the larger of twice the capacity or the new length when needed.
The final capacity is zero for r=0 and in [r,2r) otherwise. During
growth the old and new output buffers can coexist. Summing the geometric
series gives O(r) moves and O(r) peak output space, with amortized O(1)
growth cost per emitted element.

With constant-time comparison, copy, move and allocation per slot, this
is O(n+m+1) worst-case work for a whole call. For variable costs add the
actual comparison, copy and relocation work, including any owned payloads.
The linear bound is tight on interleaved balanced ranges in the comparison
model, even when each decision requires ruling out a tie. Unequal lengths
can admit much cheaper searches for the smaller intersection.

## Sparse intersection

`set_intersection[gallop=True](left, right, less)` also accepts the
default order by omitting `less`. It shares an exponential search with
`equal_range`. A strict weak order sorts equivalence classes totally,
so for either input and any opposite head, records strictly preceding
that head form a prefix. This is the entire key-domain requirement.
After observing one such record, check its successor, test for an
all-earlier suffix and otherwise double the probe distance (capped by
the remaining length). Bisect between the known true and false probes.
Stop at the **first** possible tie. Consume matched pairs as in the
ordinary merge. This preserves even very long duplicate runs and works
for descending and payload-ignoring orders.

A skip over d ≥ 1 records costs O(1+log d) comparisons, also O(d).
Skips are disjoint, giving the same linear worst-case bound and constant
scratch. More precisely, for s = min(n,m) > 0 and l = max(n,m), the
shorter input makes at most s advances. Each skip in the longer input
reaches a match, forces the shorter input to advance or exhausts the
range. There are at most s+1 such skips, totaling at most l. Concavity
of log therefore gives O(s log(1+l/s)) comparisons, plus O(r) output
work. If s is zero the cost is constant. The same order of comparisons
is necessary in the worst case for arbitrary ordered keys. For example,
place each of s probes in a separate block of about l/s distinct keys.
Certifying absence among the distinct gaps of each block requires
distinguishing their positions, since a tie between two gaps would
change the answer.

Use galloping for widely spaced probes. Short gaps or a dense matching
prefix can favor the default linear walk. Neither path uses vector
comparisons. A general comparator may inspect arbitrary fields and a
lane-wise membership mask alone cannot select the correct number or
identity of duplicate records. Both paths run on the calling thread.

## Verification

Run `pixi run test-sorted-sets`. For 4096 pairs of subsets the tests
compare with pinned Mojo Set union, intersection, difference and
symmetric difference after sorting those outputs. Set loses multiplicity
and tie identity. The multiset tests use Dict counts for all 7056 ordered
pairs of sorted sequences up to length six over three keys, plus sliced,
aliased and long-run cases. Separate payloads and copy counters check
record selection and ownership. See [complete Boost sequence checks](references.md#boostrange-sorted-sets)
and [measurements](algorithm-benchmarks.md#sorted-sets) for comparison
counts, actual capacities and timing.
