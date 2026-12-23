# Stable integer sorting

Use `integer_sort(codes)` for a mutable span of UInt32 or Int32, or
`integer_sort(events, lambda event -> Int32: event.priority)` for movable records
with either key type. Lists and arrays convert to spans. The operation
reorders the supplied range, keeps its allocation and length and returns
nothing. Empty and singleton inputs do nothing. References to old positions
no longer identify the same record. No payload ordering or copying is needed.
The non-raising projection must produce a consistent key without modifying
the records. For n ≥ 2 it runs once per record in input order.

## Invariants and bounds

CLRS, *Introduction to Algorithms*, fourth edition §§8.2–8.3, supplies
counting sort and stable least-significant-digit radix sort. For signed
keys flip the high bit of the UInt32 representation. This maps Int32.min
to zero, −1 to 2³¹−1, zero to 2³¹ and Int32.max to 2³²−1 in order,
without negation or subtraction.

A histogram partitions [0,n) into disjoint buckets by exclusive prefix
sum. A cursor counts already placed records in its bucket and advances
once per source in input order. It therefore assigns every destination
exactly once and preserves the order of equal digits. After pass j, low
(j+1) digits are in sorted order and ties still follow input order. The
fourth byte pass establishes stable ordering by the entire key.

With w=32 and r=8 the compile-time pass count p=ceil(w/r) is four.
Worst-case work is O(p(n+2ʳ)) plus projection and element move costs.
For fixed integers and constant-cost moves and projections this is linear
and matches the worst-case input/output lower bound. Scratch is O(n+2ʳ)
at fixed width. The in-place API still uses temporary storage.

## Costs and ownership by path

* At most 32 elements use stable insertion. Cache up to 32 projected
  keys. Move only strictly larger predecessors, leaving equal ones ahead.
  The running hole is filled before the next projection. At most
  n(n−1)/2 shifts cost at most 31n/2 here and there is no heap scratch.
* Larger projected records use four 256-entry Int histograms and an array
  of n UInt32 keys. Digit frequencies are invariant under permutation, so
  one pass over the original keys fills all four tables. Already ordered
  keys return here. Otherwise allocate n more UInt32 keys and n raw T
  slots. Each record moves exactly once per pass between the caller and
  the raw allocation. The destination is uninitialized on entry to each
  pass. Even parity restores all caller slots and leaves no live records
  to destroy in scratch. Key writes on the last pass are unnecessary.
  All projections finish before these moves. A failed heap allocation has
  the usual stdlib abort behavior. There are no recoverable errors.
* Plain values need only one n-element scratch list plus the four tables
  in serial mode. The same exclusive recurrence as the [scan](scan.md)
  replaces counts in place, avoiding a List allocation per table. With
  `integer_sort[width=simd_width_of[UInt32]()](codes)` (import the
  width helper from `std.sys`), complete groups extract scatter digits
  in parallel. Cursors advance in lane order to handle conflicts and the
  tail runs scalar. Width must be a positive power of two, default one.

## Optional parallel primitive passes

`integer_sort[workers=4](codes)` requests at most four workers, including
the caller. The positive compile-time budget defaults to one. Nested
callers can divide their budget among children, or leave this call serial.
Projection and user-defined moves always run on the calling thread.
Only plain Int32 and UInt32 accept width and worker parameters.

Cap b by both the runtime parallelism and floor(n/131072). Below 524288
values or two blocks take the serial path. Otherwise use b contiguous blocks, putting
the remainder at the end. Count each digit separately on the current
permutation. The exclusive sum in (digit, original block) order reserves
an exact subinterval per worker and digit, preserving ties across blocks.
Workers write independent cursor tables and disjoint output slots. A join
precedes the prefix calculation, and another join precedes the next pass.
Each phase runs b−1 tasks plus the caller. The extra space is b × 256
Ints and O(b) task state. Work is O(p(n+b·2ʳ)) including the serial
prefix calculation. No scaling guarantee is implied.

This opt-in path uses the pinned Mojo 1.3.0 private `std.runtime._asyncrt`
TaskGroup. Its API is unstable. Revalidate it, including nested waits,
on compiler updates. The worker cap limits work submitted per call, with
no process-wide scheduling changes. The single-thread defaults avoid
both scheduling overhead and the observed regressions on small and
skewed data. See the [measurements](algorithm-benchmarks.md#integer-sort).

## Checks

Run `pixi run --locked example-integer-sort` and
`pixi run --locked test-integer-sort`. The pinned `sort[stable=True]`
uses a comparison-based insertion/merge path. Check each key and row ID
on independent copies. For default unstable `sort`, verify the full
key sequence, original key for each ID and uniqueness of every ID.
The [Boost.Sort trace](references.md#boostsort-integer-keys) checks both
contracts. The native suite also counts projections, moves and destruction,
including move-only payloads. In an inline lambda declare the return
type explicitly so this compiler can infer the key's signedness.
