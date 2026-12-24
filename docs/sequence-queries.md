# Early exits on sequences

Use a quantifier for a yes/no question. Use an index-returning query to
locate the answer or identify a prefix that meets a precondition. Every
index is relative to the beginning of the supplied span, including on
subspans. No match is represented by n, the span length. None of these
operations allocates storage for the input or output.

## Quantifiers

The [quantifier example](../examples/quantifiers.mojo) combines
byte flags, an integer iterator and a predicate over a borrowed span.
Run `pixi run example-quantifiers`.

| Call on input a | Result | Last item needed in scalar order | Empty |
|---|---|---|---|
| `all_of(a,p)` | Every item matches | First nonmatch | True |
| `any_of(a,p)` | Some item matches | First match | False |
| `none_of(a,p)` | No item matches | First match | True |
| `one_of(a,p)` | Exactly one matches | Second match | False |

With a scalar callback `p(T) -> Bool` pass an immutable span or a
mutable iterator. A list can borrow as a span. The iterator overload
consumes items through the deciding item and drops each yielded value
after testing. It accepts move-only, deinitializable elements. If no
item decides the answer, read through the first `StopIteration`. A
nonterminating input without a decision never returns. No length hint,
buffering or extra pull is required. The callback need only borrow its
argument and may record the order of its calls.

For scalar inputs the invariant is the number of matches so far,
capped at two for `one_of` and one for the other queries. Count
failures instead for `all_of`. Once the cap is reached the outcome
cannot change. The [native tests](../tests/test_quantifiers.mojo)
compare directly with pinned `all` and `any` on Boolean lists, and use
independent counts and pull traces for the other semantics.

## Last match or nonmatch

| Call | Last index where this holds |
|---|---|
| `find_last(a,value)` | `a[i] == value` |
| `find_last_not(a,value)` | `not (a[i] == value)` |
| `find_last_if(a,p)` | `p(a[i])` |
| `find_last_if_not(a,p)` | `not p(a[i])` |

Search from the right of a borrowed span. Stop at the first qualifying
element in that order. The suffix already visited contains no answer.
An empty span returns zero. Equality follows `==` even for floating-point
inputs. The two signed zeros compare equal and a NaN never compares equal
to itself. Use a predicate to locate NaNs explicitly. See the [example](../examples/reverse_search.mojo)
and [reverse scans](../tests/test_reverse_search.mojo). Run
`pixi run example-reverse-search`.

## Partition lookup or validation

`partition_point(a,p)` requires that all matches precede all
nonmatches. The order within each side is immaterial. Return the first
nonmatch, or n for all matches. An all-false sequence returns zero.
An empty span returns zero. The test must give a consistent answer
for each element throughout the search. No validation is implied.

With a callback, [binary search](bounds.md) maintains the boundary
in a closed interval [lo, hi]. If the midpoint matches then every
position through it matches, so advance lo to mid+1. Otherwise lower
hi to mid. This halves the unresolved size at each step, using at
most ⌊log₂ n⌋+1 tests for nonempty input and O(1) scratch. See CLRS,
fourth edition, chapters 2 and 4 for the interval invariant and
halving argument.

`partitioned_until(a,p)` accepts arbitrary input. Return the first
match after a nonmatch, or n if there is none. A scalar callback
visits each item in order once through this index. The vector version
first locates a nonmatch and then searches the remaining suffix for a
match. Both compute the length of the longest partitioned prefix.
On the prefix ending just before this index `partition_point` is safe.

For example, the match pattern `110010` has partitioned prefix
length 4. Lookup on that prefix gives 2. Run
`pixi run example-partition-queries` for [priority data](../examples/partition_queries.mojo).
The [tests](../tests/test_partition_queries.mojo) exhaust short
patterns and check every boundary on a set of lengths through 1,024.

## Ordered prefix

`sorted_until(a)` returns the first right endpoint i of an adjacent
pair violating the order, or n for an ordered sequence. Empty gives
zero and a singleton gives one. Use the natural `<` or pass an
explicit comparison `sorted_until(a,less)`. Supply a strict weak order
to infer global order from adjacent comparisons. The two compile-time
flags default to false.

| `descending` | `strict` | Reject pair (left, right) when |
|---|---|---|
| False | False | `less(right,left)` |
| False | True | `not less(left,right)` |
| True | False | `less(left,right)` |
| True | True | `not less(right,left)` |

A pair containing a floating NaN passes the non-strict adjacency
check and fails the strict one in either direction. On unordered data
interpret the answer only as a statement about adjacent pairs.
The [tests](../tests/test_sorted_until.mojo) compare with the pinned
sort on a shuffled integer list and also check all four combinations
on short ternary sequences. The [example](../examples/sorted_until.mojo)
uses `sorted_until[width=4, strict=True](a)` on numbers and a length
comparison on strings. Run `pixi run example-sorted-until`.

## SIMD and costs

Every span is borrowed only for the call, without mutation,
invalidation or retention. For a scalar scan of k items or pairs,
allow O(k+1) work plus k predicates and O(1) scratch. Add the cost
of the iterator calls and drops for consuming quantifiers. The
worst-case scan inspects n elements. All returned results are Boolean
values or indices.

Choose a power-of-two width w in 1…64. Use `any_of[w](a,p)`,
`find_last_if[w](a,p)` or `partitioned_until[w](a,p)` with the
same [LanePredicate](sequence-rearrangement.md) as stable partition.
The dtype must match the input. Require pure, independent lane results
equivalent to width one. Use `find_last[w](a,target)` for equality.
`sorted_until[width=w](a)` uses shifted loads and natural order.

The [common search](../src/datastructures/_lane_search.mojo) checks
the first group in scan order by itself. It then tests the union of
up to four full masks at a time. If the union is zero all those
positions miss. A Boolean presence query can stop on a nonzero union.
An index query revisits that block in scan order. In the first
nonempty mask, choose the lowest set bit going forward or the highest
going backward. Bit zero denotes the lowest address on every target.
For sorted prefixes lane i compares positions i and i+1, so a group
boundary cannot hide a bad pair.

A short final group may overlap a previously rejected group. That
overlap contains no answer and both loads stay inside live storage.
Use scalar comparisons if the entire range is shorter than w or w = 1.
For `one_of` locate the first match and test the suffix for another.
For all scans, fewer than 4w positions beyond the deciding position
are inspected in scan order. With O(w) work per group and k positions
through the answer or exhaustion, total work is O(k+w) and scratch
is O(w). A hit may end evaluation before the whole span has been read.

`partition_point[w]` uses scalar bisection. When n ≥ w and w > 1,
probe the endpoints first. If necessary stop bisection at hi−lo ≤ w
and load one group beginning at min(lo,n−w). Any loaded positions
before lo must match. A zero bit gives the boundary, or the boundary
is the end of the group if all match. This costs
O(1+log(n+1)+min(n,w)) work and O(w) scratch.

See the [comparison inputs](references.md#early-exit-panels) and
[wave review](f-series/review-wave12.md) for results by width.
