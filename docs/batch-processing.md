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
