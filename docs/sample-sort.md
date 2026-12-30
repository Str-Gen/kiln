# Stable sample sorting

Use an ordered set of cut values to count or redistribute records
before sorting. The pinned `sort[stable=True]` supplies the stable
comparison sort for samples. It has no exposed sampling or bucket
plan. See the [Boost.Sort procedures](references.md#boostsort-sampling).

## F297 · Choose reproducible splitters

`SampleSplitters[T](values, buckets, oversample=8)` borrows an
input span and owns its cut values. Use `descending=True` as a
compile-time parameter to reverse the order. T must be Deinitable, Copyable
and Comparable. Its less-than relation must be a strict weak
ordering, so exclude floating-point NaNs. Never modify internal
storage. Inputs can change or die after construction.

Require positive buckets and oversample, even for empty input.
Reject either violation with SampleSortError.invalid_size.
For n elements let b be min(n, buckets), with at least one bucket.
One bucket requires no sampling. Otherwise take m = min(n,
b × oversample) samples. At j = 0 through m−1 take the element at
floor((2j+1)n/(2m)). Stable-sort the sample and choose the elements
at floor((i·m−1)/b) for i = 1 through b−1. All indices use widened
arithmetic. Each sampling interval is at least one element wide.
The positions increase strictly and stay within the source.
The quantile indices also increase, but equivalent cuts may repeat.
The method is deterministic. Skew and input arrangement can leave
buckets empty or severely imbalanced.

Alternatively `SampleSplitters[T](cuts=values)` copies every
supplied boundary, including duplicates. Reject an inversion with
SampleSortError.unordered_cuts. An empty span defines one bucket.
In both forms `bucket_count()` is one more than the cut count.
`cuts()` borrows the ordered cuts until the plan moves or dies.
Both queries take O(1). Sampling costs O(1+m log(m+1)) work and
O(m) scratch. Explicit cuts and plan copies cost O(b) work with
O(b) output storage. Moving a plan takes O(1). Costs assume
constant-time element operations.

## F298 · Count values by bucket

`plan.bucket(value)` returns the number of cuts strictly before
value in the chosen order. Binary search finds the first cut
that does not precede it. Thus equality belongs on the earlier
side and repeated cuts leave empty buckets. With no cuts return
zero. This takes O(1+log b) time and O(1) space.

`plan.counts(values)` returns b counts in bucket order, all zero
on empty input. Each value increments one counter, so the sum
equals the input length. Work is O(b+n(1+log b)) with O(1)
scratch beyond the output. Both operations borrow without
changing or retaining inputs. Use the same order as at setup.

`bucket_counts_simd(plan, values)` accepts integer and floating
point SIMD scalar keys under that same order. For up to 16 cuts,
count the values strictly after each cut. The counts form a
nonincreasing sequence from n to zero when extended with both
endpoints. Adjacent differences give the histogram. Each mask
covers a complete group with ordinary element alignment and
the last partial group runs scalar. No padding is required.
Width defaults to the target width. Pass a power of two from
1 through 64 explicitly to force a width. With width one, a
shorter input or more than 16 cuts, use binary search.

The vector path uses O(b + n(b−1)) scalar lane work for bounded
b and O(width) scratch beyond the b returned counts. It can read
the span once per cut. Prefer the scalar API when inputs are
small or many cuts would require multiple scans.

## F299 · Scatter into contiguous buckets

`plan.scatter(values)` rearranges a mutable span into stable
bucket order and returns b+1 offsets. Bucket i occupies
[off[i], off[i+1]). The first offset is zero and the last is
n. Empty buckets have equal adjacent offsets. For empty input
all offsets are zero. Within each bucket the original sequence
is preserved, even when keys compare differently. There is no
ordering guarantee within a bucket beyond that stability.

`plan.scatter(values, key=f)` also accepts move-only records.
Borrow each record and call f once from left to right, including
with just one bucket. Require an ordered key of the plan's type.
If f raises, stop immediately and propagate the failure before
any record moves. Other effects of f remain visible. Neither
form keeps references or changes the plan. Positions may change
and the returned indices describe the span at return time only.

Record the bucket numbers and count occurrences. Replace each
count by the exclusive sum of earlier counts, then walk the
original sequence to assign the next position in each bucket.
The intervals are disjoint and every position is assigned once.
The final cursors are bucket ends. Apply the resulting permutation
by cycles, fixing at least one position per swap. This takes
O(b+n(1+log b)) work, plus key costs and at most n swaps. Space
is n temporary indices and b+1 output offsets. The algorithm
does not copy records or run user code on a worker thread.
