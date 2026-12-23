# Batch processing

[Source](../src/datastructures/batch_processing.mojo) ·
[example](../examples/batch_processing.mojo) ·
[tests](../tests/test_batch_processing.mojo) ·
[driver](../benchmarks/batch_processing.mojo)

Run `pixi run test-batch-processing` and
`pixi run example-batch-processing`. Use a consistent strict
weak order. Two keys are equivalent when neither compares less.

Use scalar operations. Merging may advance a different run at
each step. Join and differ callbacks can fail or pause and must
observe the specified order. Group reductions accept arbitrary
ordered monoids, including string concatenation. Reading ahead
in vectors would change callback behavior, and parallelizing
the folds would require stronger assumptions on value costs
and arithmetic. All work runs on the calling thread.

The tables give Intel CPU 3 medians in ns per complete input
(MAD) for seven batches after two warmups under the [Horizon
protocol](horizon.md#verification-method). Alternate inputs,
check all outputs before timing and include result disposal
where described. Buffer figures count record payloads on
64-bit targets, excluding allocator metadata. AMD checks
after the reimage remain pending.

## C125 · External stable sort

`external_stable_sort(store,budget_bytes[,less])` reads caller
runs in order from bank 0 of an `ExternalRuns` store. Runs can
be empty, uneven or unsorted. Within a run, offsets start at
zero. Banks 1 and 2 are separate writable areas. The caller
controls the storage medium. The library never opens a file.
The example uses memory to make the bank contents visible.

The byte budget covers the two dynamic work buffers, including
heap indices, cursors and one optional record per slot. Take
B=⌊budget_bytes/external_sort_slot_bytes[T]()⌋. Exclude allocator
overhead, fixed stack state, backing store and allocations owned
by a record, comparator or store. Choose fixed-size records or
references to stored payloads when the total byte limit matters.
Require nonnegative budget, sizes and run count, at most B records
in each input run, total count fitting Int and B≥2 if more than
one run is nonempty. Check before writing. Produce one output run
in the reported bank, including an empty run on all-empty input.

`run_count` and `run_length` report stable metadata for the active
source. `read` returns an owned record and may advance a cursor.
`start_pass` resets its destination and `begin_run` starts the
next empty run there. `write` appends the borrowed value, copying
or serializing it before returning. Source data must stay readable
for the entire pass. All callbacks may fail. Propagate failures
without rollback of side effects. A partial destination can be
discarded. Bank 0 is never reset or written. Retry from that bank
with fresh cursors. No store or item references escape.

### Invariant, space and work

Use a binary min-heap of indices (CLRS fourth edition, chapter 6,
exercise on k-way merging). Reuse the C92 sift operation. During
the initial sort each input record in a run is a singleton stream.
Later passes replace each consecutive group of up to B sorted runs
by one run. Each live heap entry indexes an occupied head slot.
Break ties by slot number, which preserves the order of the
singleton records or the consecutive source runs. Writing the
minimum and advancing only that source preserves the sorted suffix
invariant. Induction over passes gives a stable global order even
on all-equivalent keys.

For n records in r nonempty runs among R supplied runs, take p=0
for r≤1, and p=⌈log_B r⌉ otherwise. There are exactly n(1+p)
reads and writes **each**. The store can perform sequential I/O
within each run but must support interleaving across source runs.
Counting comparisons, moves and store calls at unit cost, worst-case
time is O(1+R+n(1+p) log(B+1)). No recursive stack or run directory
is required. Sorting uses one indexed head per original record in
the current run. Merging uses one per active source, releasing the
prior value before loading its successor. If w is the largest
original run, allocate max(w,min(r,B)) slots once for both buffers.
At least one input run or merge group attains this peak unless n=0.
The heap contains only Int indices. No payload copies by the
algorithm. Store callback costs and storage are additional.

The pinned stdlib stable sort uses a full-record workspace and
expects all data in memory. Compare every intermediate run and
the final order with separate stable sorts of the corresponding
tags. Count reads minus writes independently before each write.
Use move-only tags with descending keys and ties, 0 to 257 ragged
runs, single-slot, exact and one-byte-short budgets. Check that bad
metadata and small budgets make no writes, and interrupt a merge
after two writes into the new bank.
Each tag owns a String. Independently count live tags and
destructions using a shared counter in the store. On both a
short write and an injected short read, check that every tag
read successfully was destroyed exactly once and that no live
value remains. Inspect the completed source bank after an
interruption and restart from the original records.

Check an Int.max budget with only four records and three
nonempty runs. It must reserve just three slots. Count calls
to the key comparator in the ragged tests. For every group
of m records there are at most ⌊m/2⌋ sifts to construct
the heap and at most m to maintain it. Each level costs at
most two comparisons of heads, each using up to two key
comparisons. With peak P≥1 this gives at most
6n(1+p)⌊log₂ P⌋ key comparisons, including none for P=1.

### Intel checks and measurements

The [Boost.Range comparison](references.md#c125--external-stable-sort)
matched all 52,752 tagged positions in 84 cases. The full-memory
reference does not meet the run budget. Only native variants are
timed. The in-memory stores allow the call costs and repeated
passes to be measured without file I/O. They retain the input
and up to two output banks, with list capacity and directories
outside the reported buffers.

Each Int slot takes 48 bytes here. With 16,385 records, the
three budgets reserved 96, 384 and 3,072 bytes. They needed
14, 4 and 2 merge passes respectively. At v=0 they made
366,554, 372,701 and 381,131 key comparisons. The larger heaps
reduced the number of transfers but increased comparison work.
The eight-slot case had the lowest median at the two larger
sizes. Differences at 31 records include high variability in
the two-slot run. All three budgets gave matching checksums.

| Records | 2 slots | 8 slots | 64 slots |
|---:|---:|---:|---:|
| 31 | 3.68e+03 (8.1e+02) | 1.36e+03 (17) | 1.24e+03 (5.2) |
| 1025 | 1.49e+05 (6.8e+02) | 8.31e+04 (1.7e+02) | 8.51e+04 (5.2e+02) |
| 16385 | 2.99e+06 (3.8e+04) | 1.68e+06 (1e+04) | 1.81e+06 (8e+03) |

The separate file-backed trial produced one sorted run and
preserved the descending input in both cases. Both started
with 4,097 runs. At 16,385 records and four slots, seven
merge passes gave 131,080 record reads and as many writes,
with four records live at peak (192 buffer bytes). At 65,539
records and 16 slots, four merge passes gave 327,695 reads
and as many writes, with 16 live (768 bytes). File buffers
and the four-byte store conversion are additional. These counts
exclude rereading the result and original bank for validation.

## C126 · Streaming merge join

`MergeJoin[K,L,R]().pump(left,right,emit)` is an inner equijoin.
Keep the join object and the same two independent sources for
resumption. Calling a source yields the next owned
`MapEntry[K,V]` or None at permanent end. Keys must be in
nondecreasing order with equality agreeing with order equivalence.
The streams may generate their rows on demand. No length or seek
operation is required.

Offer borrowed (key,left value,right value) in left-major order,
then right source order for each left row. True from the receiver
accepts one pair. False pauses immediately with the offer still
pending. The next pump retries the same pair before pulling anything.
Discard the object to cancel permanently. Return True from pump
on completion, including an empty join. Subsequent calls do
nothing. Do not retain references across receiver calls.

For cancellation during a long prefix without matches,
supply a fourth callback `proceed() -> Bool`. Poll once before
reading the initial heads and once per step thereafter. A
step offers at most one pair and pulls at most one successor.
False pauses before that step with no read or offer. A later
call may resume with a different poll callback or omit it.
Polls cannot interrupt an individual source or receiver call.

Inspect only the needed prefixes. The join can consume one head
from an unmatched suffix. Reject a descending key encountered
during a pull, or propagate a source exception. Either makes the
join terminal. Rows already pulled and effects of accepted offers
are never rolled back.

### Invariant and limits

Keep one unprocessed head on each side. Advance a strictly
smaller unmatched head because it cannot meet any later row
of the other source (CLRS fourth edition, §2.3.1, merge).
For the first match of a left key, offer each equal right
value immediately. Move accepted right rows into a replay list.
With a later left row of that key, replay the whole list from
zero. Clear it on the next distinct key. The replay position
always counts the accepted pairs for that left row. A refusal
changes neither the position nor the heads. This invariant
covers a pause while discovering the group or replaying it.

With p pulls and q offers, amortized work is O(1+p+q) plus
callbacks, including geometric growth and clearing. If lₖ and
rₖ count the rows at key k, complete output has Σ lₖrₖ pairs,
up to the product of both input lengths. No product counter is
needed. The largest matching right group g costs g live rows
and fewer than 2g reserved slots for g>0 plus constant state,
two heads and a transient successor. Moving the right record
needs no payload copy. Reject unrepresentable capacity doubling
before offering. The list retains capacity between keys and is
released on completion. Rows and replay state are owned until
consumed or the join is dropped. A source with large
single-key multiplicity needs corresponding memory.

Compare against nested loops with positional tags. For all 729
pairs of three-key streams with multiplicities 0…2, refuse each
possible pair twice, then resume. Check exact order, multiplicity,
no repeated reads, replay peaks and idempotent completion. Also
stop on the very first pair from unbounded sources, cross a
70-row group on discovery and replay, inject a failure and
check bad order in both streams.
Use a separate test with 200 distinct unmatched keys on each
side before a final shared key. Start with a zero work budget,
then permit exactly one step per call. Check every source read,
the single offer, resumption without polling and a subsequent
polling call on the completed join. Polling adds one constant
time check per step plus the cost of the callback.

Instrument the copy initializer and destructor of owned string
labels in a 2×40 join with an unmatched lookahead. Check
cancellation at the first offer, during discovery, at the
group boundary and during replay. Also finish normally and
interrupt a source after eleven rows. Require zero label copies
and exactly one drop per successfully constructed label in each
case, including the pending head.

The pinned compiler also rejects assigning a span of a
borrowed right list to a captured span of unrelated origin.
Copy values explicitly when retaining them after the callback.

### Intel checks and measurements

The [Boost.Range search](references.md#c126--streaming-merge-join)
matched 53,476 ordered pairs and the replay peaks of all
6,570 joins. Its materialized right input precludes comparing
the cancellation behavior or timing. In the native measurements
at n=4,097, the three columns emit 0, 4,097 and 65,537 pairs
respectively. They retain at most 0, 1 and 16 replay rows.

| Rows per side | Disjoint | Unique | Groups of 16 |
|---:|---:|---:|---:|
| 31 | 70.3 (0.079) | 92.4 (0.12) | 666 (2.2) |
| 257 | 515 (0.51) | 599 (5.1) | 5.31e+03 (20) |
| 4097 | 8.08e+03 (8.7) | 9.45e+03 (27) | 8.37e+04 (1.1e+02) |

With Int keys and values the join state occupies 96 bytes.
At a pause before replay, groups of 1, 16, 17, 1,025 and
65,539 matched rows retained capacities of 1, 16, 32, 2,048
and 131,072 slots of 16 bytes. The last reserves 2,097,152
bytes, excluding any temporary overlap of old and new storage
during growth. Capacity dropped to zero on completion.

## C127 · Grouped reductions

`GroupedReduction[K,M]` consumes successive borrowed batches
of `MapEntry[K,M.Value]` in nondecreasing key order. Equality
agrees with order equivalence. Use a Kiln [monoid](../src/datastructures/monoid.mojo)
with pure ordered combine, independent copies and representable
intermediates. The operation may be noncommutative. Keys must
retain their value across copies. As with all owning map
entries, sharing mutable storage in a custom copy initializer
can defeat snapshot independence.

`feed` returns the completed groups in stream order. Only seeing a
strictly larger key completes the preceding group. A batch that
begins with a larger key emits the old carry first. Empty batches
neither emit nor forget anything. Reject the first descending row
at its zero-based index in this batch (including zero at a bad
boundary), or a result too large for a list, before changing the
carry. Keep at most one unfinished group between calls. `finish`
takes this group if present and starts a fresh stream. Repeated
finish yields None. No input references escape and all results
are owned independently of later batches.

### Invariant and work

After any prefix the carry owns that prefix's last key and its
left fold, and all prior keys are complete. A matching row
extends the fold. A larger key makes further contributions to the
old key impossible, so emit it and begin again with a copy of the
new row. This is the ordered fold behind C57's segmented scan,
with only the group totals exposed. Seed the fold with the first
value, equivalent to combining it with the identity. Validate the
whole batch and count transitions before allocating any results.

For n rows and g outputs, use O(1+n) work, g output records and
constant extra space at unit copy and combine costs. Copy one
record per newly encountered group and combine once for each
remaining row. Finish moves the carry out. Costs internal to
values are additional. For example, repeatedly concatenating
growing strings can copy a quadratic number of bytes.

Test empty and singleton inputs and every partition into batches
of three length-ten streams (one key, ten keys and uneven runs).
Insert empty calls and check the number of groups due after each
boundary. Compare sums with pinned Dict, check string concatenation
order and independent ownership, and retry after both within-batch
and cross-batch order violations.

Also compose affine functions modulo 17 across 43 uneven groups
and five batch sizes. Apply each result to all 17 arguments and
compare with applying the input functions in order. This checks
a fixed-size noncommutative operation without relying on the
composition routine for expected values.

### Intel checks and measurements

[Boost.Algorithm](references.md#c127--grouped-reductions)
matched 24,528 completed keys and sums over 112 inputs
with known group boundaries. It does not carry a key between
batches. Timings use the native stream. Consumption checksums
matched across all three batch sizes. Feeding one record per
call had the highest median in all nine cases. For 31 records
a limit of 64 and the whole input give the same partition.

| Input | Records | Batch 1 | Batch 64 | Whole |
|---|---:|---:|---:|---:|
| Unique | 31 | 543 (0.64) | 51.7 (0.34) | 51.5 (0.063) |
| Groups of 17 | 31 | 249 (1.6) | 35 (0.084) | 34.9 (0.096) |
| One group | 31 | 236 (0.14) | 21.7 (0.028) | 21.6 (0.03) |
| Unique | 4097 | 7.19e+04 (2.4e+02) | 6.25e+03 (22) | 4.57e+03 (17) |
| Groups of 17 | 4097 | 3.37e+04 (2.4e+02) | 3.4e+03 (9.3) | 2.53e+03 (1.6) |
| One group | 4097 | 3.1e+04 (1.1e+02) | 3.2e+03 (4.9) | 2.44e+03 (2.1) |
| Unique | 65539 | 1.16e+06 (1.1e+04) | 9.22e+04 (8.5e+02) | 7.54e+04 (3.4e+02) |
| Groups of 17 | 65539 | 5.67e+05 (1.6e+04) | 5.46e+04 (2.1e+02) | 4.57e+04 (62) |
| One group | 65539 | 4.93e+05 (7.5e+02) | 5.1e+04 (1e+02) | 4.56e+04 (21) |

On this host the Int sum state uses 24 bytes. Each result
entry uses 16 bytes. With 65,539 distinct keys, peak output
capacities were 1, 64 and 65,538 entries respectively, up to
1,048,608 bytes. The last group moves out through `finish`.
For groups of 17 the peaks were 1, 4 and 3,855. For a single
group every feed returned a list of zero capacity.

## C128 · Incremental record differences

`RecordDiffer[K,V].read(old,new,key_limit)` compares sorted
snapshots supplied by two independent pull functions. Keep the
same sources between calls. Each returns one owned `MapEntry`
or permanent None. Each source must have strictly increasing keys.
Equality of keys must agree with the order and equality of values
defines unchanged records.

Process at most key_limit distinct keys from the union. Unchanged
keys also spend this budget. Read ahead by at most one row per
side. A zero limit does no work. A negative limit is a recoverable
argument error. A positive read can return an empty list when
everything visited was unchanged. Continue until `done()`, which
becomes true on observing both ends. Reads then return empty.

Return owned `RecordChange` events in increasing key order.
Copy keys and payloads according to their own copy semantics.
Independent snapshots require value-preserving copies and
stable key order. The presence of before and after values
defines `kind()`. When constructing events by hand, provide
at least one of the two values.
An insert has only after, a removal only before, and an update
both, with different values. Reject any encountered duplicate or
descending key, including at a batch boundary. An input or source
failure invalidates the differ. Discard the current call's results,
keep previously returned batches and account for source side
effects. No caller borrows escape.

### Invariant and bounds

At each step a head, when present, is the least remaining
key in its source. Consume every head equal to the smaller key
(CLRS fourth edition, §2.3.1). Consuming old alone means that
no later new row can supply this key, so remove it. The symmetric
case inserts it. When both heads match, update just when the
values differ. Each step resolves exactly one distinct key and
no key is visited twice. Consequently applying each event to the
old mapping yields the new mapping. Completeness requires
checking the order on every pull, including the lookahead
between calls. Source errors are terminal because a pull can
have advanced before it failed.

For k visited keys and e emitted events take O(1+k) time,
O(1) scratch and O(e) output slots at unit callback and value
costs. Pull at most twice per visited key plus two initial
heads. Copy one key and one or two values per event. Unchanged
keys need no event allocations. Check list capacity before a
doubling would overrun Int bytes. Hold two heads and at most
one transient successor besides returned events.

Enumerate the 81 snapshots over four keys with absent, zero or
one at each key. Test every ordered pair at key limits 1, 2 and
5 (19,683 replays). Validate event order and both values using
two pinned Dict instances, apply changes, compare complete maps
and count pulls. Include empty, unchanged, disjoint, conflicting
and interleaved snapshots. Check negative and zero limits,
duplicates, descending keys, source failure, string ownership
and invalidation on a failure in a later batch.
For string keys and Optional values, distinguish an absent row
from a row containing None. Check inserting and removing such
rows, updating to and from None, and leaving None unchanged.
Read with a limit of Int.max to verify that storage follows
actual output. Drop both sources before inspecting the events.

Count payload copies and destructions in a 1,025-key comparison.
A removal and insertion consume the first two keys. The next
1,022 are unchanged and the last is updated. Require only four
payload copies and exactly 2,052 destructions including both
sources. A negative limit remains invalid after exhaustion
without changing the completed state.

The two source callbacks cannot both capture the same cursor
mutably. The pinned compiler rejects that aliasing call even
if the callbacks would return None.

### Intel checks and measurements

The [Boost.Range set operations](references.md#c128--incremental-differences)
and the adapter agreed on 13,464 inserts, 11,140 removals and
19,932 updates in 112 comparisons. The materialized reference
cannot check bounded consumption. Native checksums agreed at
all three key limits. The table counts the entire comparison
including empty result batches. Whole uses a limit of n.

| Input | Records | Batch 1 | Batch 64 | Whole |
|---|---:|---:|---:|---:|
| Disjoint | 31 | 567 (3.8) | 156 (0.32) | 159 (2.6) |
| Unchanged | 31 | 202 (0.97) | 75.7 (0.058) | 75.2 (0.009) |
| Updated | 31 | 599 (4.4) | 186 (1.1) | 192 (8.5) |
| Disjoint | 4097 | 7.4e+04 (2.8e+02) | 1.62e+04 (1.7e+02) | 1.55e+04 (10) |
| Unchanged | 4097 | 2.63e+04 (36) | 8.98e+03 (18) | 8.3e+03 (95) |
| Updated | 4097 | 7.82e+04 (9.8e+02) | 1.96e+04 (2e+02) | 1.84e+04 (1.4e+02) |
| Disjoint | 65539 | 2.62e+06 (2e+03) | 5.63e+05 (1.4e+04) | 8.32e+05 (3.4e+03) |
| Unchanged | 65539 | 9.5e+05 (3.2e+03) | 3.18e+05 (1.7e+03) | 3.07e+05 (2.2e+03) |
| Updated | 65539 | 2.75e+06 (1e+04) | 7.39e+05 (1.1e+04) | 9.43e+05 (3.8e+03) |

At 65,539 keys a limit of 64 had a lower median than taking
the whole input when every key generated an event. Whole had
the lower median when nothing changed. One key per call had
the highest median throughout.

With Int keys and values the differ occupies 56 bytes and an
event takes 40. For 65,539 disjoint or updated keys, peak
batch capacities at limits 1, 64 and 65,539 were 1, 64 and
131,072 slots. That is 40, 2,560 and 5,242,880 reserved bytes
respectively. These counts exclude allocator overhead and any
overlap of old and new storage during growth. Unchanged inputs
used zero event slots. The smallest limit needed 65,539 calls,
the middle one 1,025 and the largest one call. Check `done()`
to distinguish an unchanged batch from exhaustion.
