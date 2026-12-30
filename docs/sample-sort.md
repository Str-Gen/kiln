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

## F300 · Sort by projected scalar keys

`sample_sort(values, key, workers=4)` sorts a mutable span stably
by a scalar numeric key. Call it with just the span for native Int
or SIMD scalar values. The default order is ascending. Use the
compile-time parameter `descending=True` to reverse key order
while keeping ties in encounter order. Signed zeros tie. Pass
`width` as a power of two in 1 through 64 for the classification
loop. The default is one.

The positive worker budget includes the caller and defaults to
one. Invalid budgets raise SampleSortError.invalid_size even on
empty input. At most one element needs no changes or key calls.
Otherwise evaluate keys once in input order on the caller, even
for already ordered input. Reject unordered floating keys with
SampleSortError.unordered_key. A projection failure leaves record
positions intact and preserves earlier callback effects. No user
projection, move or destruction runs on a worker. There are no
escaping references. Positions can change after success.

Only plain cached numeric keys, bucket positions and source
indices participate in parallel work. Limit p to the requested
budget, available runtime threads, 32 and one worker per 65,536
elements, with at least one. Inside another operation use the
serial default or allocate part of the outer budget explicitly.
The [pinned runtime](integer-sort.md#optional-parallel-primitive-passes)
provides the private TaskGroup used for joined phases. No tasks
are submitted in the serial path.

Below 4,096 elements sort decorated indices directly. Otherwise use
b = max(8, 2p) buckets. The 32-worker cap bounds b by 64 and
the cursor table by 2,048 integers. Repeated cut values can
isolate a heavily repeated key in a bucket of its own. Count
and label contiguous blocks independently. In bucket order,
assign each block its exact output subinterval in original
block order. Advance a cursor only in that block. After joining,
all slots are initialized in stable bucket order. Different
buckets have disjoint ranges and are stably sorted independently.
The concatenation is sorted because each earlier bucket precedes
every later one. The final source indices form a permutation
of the original records. Only the caller applies that permutation.

Worst-case work is O(1+n log(n+1)+pb) for fixed-size scalar keys
plus projection and move costs. A single bucket can contain
nearly all the elements. Sampling gives no worst-case parallel
speedup guarantee. Storage is O(n+pb), including local merge
scratch whose total length is at most n. The input itself is
never copied. Keys and indices can be copied.

## F361 · Sample by comparator

Implement `SampleOrder` with an associated copyable, destructible
`Key` and a static non-raising `less(a, b) -> Bool`. Use a pure,
deterministic strict weak order. Equivalence means that neither
value precedes the other. The key type need not implement equality
or natural order. A policy type fixes the order for the plan's
whole lifetime. No policy instance or runtime dispatch is needed.

`OrderedSplitters[Order](values, buckets, oversample=8)` and
`OrderedSplitters[Order](cuts=values)` use the
[F297 sampling algorithm](#f297--choose-reproducible-splitters),
parameter checks, bounds and ownership rules. The stable sample
sort preserves source order for equivalent keys. Explicit cuts
may be equivalent in any order. Reject only a strict inversion.
For b buckets and m samples, selection costs O(1+m log(m+1))
time and O(m) scratch. Explicit cuts or copying the plan cost
O(b) time and space. Empty input yields one bucket and no cuts.
Moving a plan takes O(1) time. `bucket_count()` and `cuts()` are
constant-time reads. Finish using the borrowed cuts before moving
or dropping the plan. Neither constructor retains input borrows.

## F362 · Look up a bucket by comparator

`OrderedSplitters.bucket(value)` returns the number of cuts that
strictly precede the value. A run of equivalent cuts places every
equivalent key in the bucket to the left of the first cut of that
run. A strict weak order makes the qualifying cuts a prefix.
Binary search for the first cut outside that prefix in O(1+log b)
time and O(1) scratch. With no cuts return zero.

`plan.counts(values)` returns a new list of b counts, including
zeros for empty buckets. Empty input yields all zeros. Use
O(b+n(1+log b)) work and O(1) space beyond the result. Both
operations borrow inputs without mutation or retaining references.
Each comparison has the cost of the supplied order policy.

## F363 · Group records by comparator

`plan.scatter(values)` and `plan.scatter(values, key=project)`
stably group keys or move-only records into comparator buckets.
Use a mutable span. The projection borrows a record and returns
an owned key. It is called once per record in input order. On
error, prior projection effects remain and all records retain
their positions. Empty input makes no calls.

Return b+1 offsets starting at zero and ending at n. The half-open
range between offsets i and i+1 holds bucket i. Empty buckets
share adjacent offsets, including an all-zero result on empty
input. The [F299 distribution](#f299--scatter-into-contiguous-buckets)
assigns increasing destinations in input order, then applies the
permutation without copying records. Positions and borrows into
the records may change. Storage outside the span is untouched.
Use O(b+n(1+log b)) work and O(n) scratch beyond the offsets,
excluding user comparisons, projections and record operations.

## F364 · Stable sorting by comparator

`sample_sort_by[Order](values, workers=1)` stably sorts a mutable
span of keys. Supply `key=project` for movable records with a
separate owned key. For n below two perform no calls. Otherwise
run the projection once per record in input order on the caller.
Any error leaves the input in place with prior projection effects
retained. A nonpositive worker count raises `invalid_size` before
any work, even for empty input. No borrows escape. Finish using
position-dependent references before a call that can reorder
records.

A policy must define a strict weak order, including for any NaNs
it permits. Comparisons must be pure. With multiple workers, keys
must support concurrent read-only access and the comparator must
be safe for concurrent calls. Use the serial default otherwise.
The [numeric worker limits](#f300--sort-by-projected-scalar-keys)
also apply here. Only the caller projects, copies samples and
moves user records. Workers sort disjoint ranges of indices.

An adjacent inversion check returns early for ordered keys.
For n below 4,096 sort indices directly. Otherwise choose
max(8, 2p) buckets for p workers and stably group source indices
by the number of cuts strictly before their keys. An exception
inside the sort handles skew. For a run of equivalent cuts starting
at j, bucket j+1 is normally empty. Place keys equivalent to the
cut there, leaving only strictly earlier keys in bucket j. Lower
bound already establishes that the cut does not precede the key,
so only the reverse comparison is needed. A 64-bit mask marks
these run starts. No further sorting is needed in j+1.

Keys from earlier buckets precede keys from later buckets.
Equivalent keys stay together and retain input order through stable
distribution and any stable sort within a bucket. Invert this
gather permutation and apply it to records on the caller after
joining all workers. The public bucket and scatter operations
retain their original lower-bound rules.

Use O(1+n log(n+1)) worst-case work and O(1+n) auxiliary storage,
including all index arrays, any projected keys and local sort
buffers, assuming constant-cost key and record operations. The
fixed limits bound the number of samples and buckets. A skewed
distribution can leave one worker with almost all the work.
