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
