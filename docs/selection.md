# In-place selection

`nth_element(values, rank)` rearranges a mutable span so that the item at
the zero-based rank has the same key as in a full sort, up to ordering
equivalence. No item before it comes after it and no item after it comes
before it. The two sides can be unordered. The call returns nothing.
Ranks outside [0,n) raise before mutation, including on an empty span.

`smallest_k(values, k)` returns a borrowed mutable view of the first k
items after partitioning. No suffix item precedes a prefix item. By
default the prefix may be unordered. `smallest_k[sorted=True](values, k)`
also orders that prefix. Valid k runs from zero through n inclusive.
Zero always returns an empty view without rearrangement. For k=n,
only sorted mode needs work. An invalid k raises before mutation.

Both algorithms preserve every original row exactly once. They are
unstable. A run crossing the boundary may contribute any representatives
of the required multiplicity. Storage and length are unchanged but
positions may refer to different records. End use of a returned view
before modifying its owner separately. Use the existing
[OrderStatisticTree](order-statistic-tree.md) for a changing set of
unique keys and repeated rank queries.

The order defaults to `<`. A pure, non-raising strict weak comparator
`less(a, b)` can reverse the order or compare payloads without equality.
With a `key=` projection it compares projected keys. Both functions
may capture state and must produce consistent keys and comparisons.
A projected lambda needs an explicit return type in Mojo 1.3.0.
Re-evaluate keys on demand to avoid storing n keys. A projection runs
twice per comparator invocation. Add these costs and the costs of moves
to the bounds below.

## Invariants and worst cases

CLRS, *Introduction to Algorithms*, fourth edition, §§9.2–9.3 describe
selection by partition and the deterministic groups-of-five guarantee.
Use a three-way partition. Reserve a live pivot in the last slot. Maintain
a prefix strictly before it, an equivalent middle, unexamined elements
and a tail strictly after it. Each step retires at least one unexamined element.
Swap the pivot into the gap just before the tail. The equivalent block
can now be retired at once. If it contains the rank, the postcondition
holds. Otherwise keep only the appropriate strict side, preserving the
requested rank in the original span.

Charge every fast partition its entire active length against one initial
budget. Once exhausted, select the median of group medians recursively.
Order groups of at most five in place, moving the median of group j to
slot j in the prefix. This cannot disturb unread groups. At least half
of the medians are no greater than the chosen one, and at least half
are no less. Excluding one short group, each such median certifies
three elements. Either strict side thus has at most 7n/10+O(1) elements.
The fallback obeys T(n) ≤ T(ceil(n/5)) + T(7n/10+O(1)) + O(n).
The coefficients sum to less than one, giving worst-case O(n) work.
The main selection loop is iterative. Only the medians call nests,
using O(log(n+1)) stack and O(1) additional element slots per level.
No heap scratch is required. An unseen element can change the answer,
so general selection requires Ω(n) inspections.

The fast budget is 4 min(n, floor(Int.max/4)), charged before each
partition. It cannot reset after a bad split. Below 128 active values,
the sample pivot is the median of the first, central and last positions.
At 128 or more use the median of three such medians, sampled in three
groups spaced at about one eighth of the range. Sampling is constant
work and only affects the fast path. To reduce moves during partition,
a value already on the right of the pivot's key can be retired from the
unexamined tail directly. Insertion sort handles at most 16 residual
elements. The bound n(n−1)/2 ≤ 15n/2 holds there. For ranks within
two positions of either end, one or two direct scans suffice. Place
each extremum in its final slot before excluding it from the next scan.

To obtain a prefix of length 0 < k < n, select rank k−1. For k=n−1
isolate the excluded maximum at n−1 instead. No selected key follows
any remaining key. An ordered prefix uses the same three-way partition
to sort both strict sides, recursing at most 2 floor(log₂ k) levels
for k > 1. Each level visits disjoint subranges once. Then sort any
unfinished subranges by building a max heap and repeatedly moving its
root into the last unsorted slot, sifting the new root towards the
larger child. This restores the heap while extending a sorted suffix.
See CLRS, fourth edition §§6.2–6.4 and 7.1. Heap construction and all
extractions cost at most O(k log(k+1)) combined and need O(1) temporary
slots. The recursion depth limit suffices for this sorting bound.
Selection uses the separate linear work budget above.

Thus an unordered prefix costs O(n+1) worst case and an ordered one
O(n+1+k log(k+1)), with O(log(n+1)) stack. Ordering distinct selected
items needs Ω(k log k) binary comparisons. For k=0 and for unordered
k=n the call costs O(1).

## Optional integer partition

For ordinary ascending Int inputs, `nth_element[width=w](values, rank)`
and `smallest_k[width=w](values, k)` can use a positive power-of-two
width, for example `simd_width_of[Int]()` from `std.sys`. Default one.
This changes only fast partitions with room for at least two vectors.
Edge scans, small groups, the guaranteed fallback and final prefix sort
use scalar comparisons. Record projections and custom comparators remain
scalar. Equal records may have distinct payloads, and callbacks may be
order-sensitive. Recreating equal keys is valid only for the primitive
integer case.

The vector partition loads the pivot value and saves a full block
from each end. Maintain four positions lo ≤ left ≤ right ≤ hi. Values
before lo belong below the pivot, those from hi onward above it, and
[left,right) is unread. The total free space (left−lo)+(hi−right)
starts at 2w. Load a full block from the left if fewer than w positions
are free there, otherwise from the right. After that load at least w
positions are available at each end. Classify lanes relative to the
pivot. Commit only strictly smaller keys on the left and strictly
greater keys on the right, using at most w positions in total. The
free-space invariant is restored. Apply the same rule one value at a
time to the short tail, using scalar alignment for every load.

Emit the two saved blocks into the remaining gap. Exactly the
multiplicity of the pivot remains, so fill that interval with the
pivot. For w ≤ 4 write each lane to both free ends and advance only
the matching cursor. The other write occupies an uncommitted position.
For wider blocks use masked compressed stores and counts from the
lane comparisons. When emitting the saved blocks the gap can be shared,
since the two committed counts sum to at most w per block. This still
uses O(n) work and O(w) temporary values, independent of input length
at a fixed width. No worker threads or heap buffers are used.

## Verification

Run `pixi run --locked test-selection` and
`pixi run --locked example-selection`. The latter selects and orders
ten latency records from a million. Native tests fully sort independent
copies with Mojo `sort`, compare both sides of each partition, and check
the entire ID permutation, original key association and multiset of
selected keys. For valid ranks on up to 2049 copyable records also run
the pinned `std.builtin.sort.partition` with the same comparator.
It uses a two-way middle pivot and can repeatedly discard only one value
on constant input. Kiln accepts move-only elements, checks ranks and
uses a bounded selection fallback.

The tests cover all ranks and prefixes of permutations through length
six. They force selection and sorting fallbacks, count comparisons and
moves on increasing sizes, and test ownership, guards, duplicate runs,
irregular tails and width one. The measured counts are regression
checks. See the [Boost.Range comparison](references.md#boostrange-selection)
and [timings](algorithm-benchmarks.md#selection).
