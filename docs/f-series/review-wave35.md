# F137–F140 · Intrusive records

[API](../intrusive.md) · [Comparison](../references.md#boostintrusive-record-lists) · [Driver](../../benchmarks/intrusive.mojo)

## Membership and lifetime

An owning linked deque already supports stable identities within
its storage. These views attach to records owned by the caller.
A mutable span retains the origin of the records. Initialize the
whole span only after checking that no record is bound. Each view
can move and its destructor releases the hooks. A list uses
separate headers for each group and hook. A doubly linked member
holds its group and its immediate neighbors. The queue uses one
index with distinct states for unbound, detached and tail.

On insertion the two neighbors point back at the new member.
A missing neighbor updates the corresponding end of the list.
Unlinking connects those neighbors again. The same two operations
on the boundary links suffice to move a whole run. Check membership,
reachability and overlap before making changes. Retag the moved
records when crossing groups. The count proves a prefix fits,
and two different groups cannot overlap on one hook. This allows
checking and retagging in one traversal for a prefix transfer.

If a list contains every record, clearing in storage order releases
exactly its members. Only the selected hook is changed. Otherwise
follow the links and leave unrelated records alone. Traversal
depends on previous indices and has no fixed SIMD stride.

## Checks

Two 10,001-operation traces compare list splices and queue changes
to native list models. A separate end-operation test compares
1,025 elements directly with `std.collections.Deque`. Check empty
and singleton cases, wrong owners, repeated insertion, overlapping
bindings, rejected runs, movement, hook independence and reuse.
For move-only payloads record every address and count moves and
destructions across 256 pairs of list transfers. Each record stayed
at the same address, no payload moved and each was destroyed once
when storage was released. Four compile probes rejected a bad hook
number, copying the view, resizing the source and consuming it
before the last access.

All 32,768 rows matched Boost.Intrusive. Each row recorded the
complete order of two groups on two hooks plus the forward queue.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) with
7, 65, 257, 1,027 and 4,099 records. Bind the backing storage before
timing. Keep the populated views live, then restore empty lists
each iteration. Use safe member hooks with a cached queue tail on
the C++ side. The reference checks hook state through its API,
while Kiln also validates indices, group membership and splice
ranges. All 1,260 checksums matched. Values are median ± median
absolute deviation in ns at 4,099 records.

| Workload | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Append, unlink even then odd indices | 12,672 ± 70 | 10,643 ± 24 | 2,911 ± 27 |
| Append, transfer prefixes of seven and clear | 20,317 ± 33 | 9,127 ± 30 | 7,274 ± 10 |
| Append and prepend on separate hooks, then clear both | 53,995 ± 90 | 12,536 ± 90 | 9,174 ± 7 |
| Queue append and drain | 8,229 ± 27 | 9,100 ± 33 | 4,256 ± 7 |

The final version writes both links on insertion, handles prefix
transfers in one pass and clears full lists in storage order.
At seven records the dual-hook case went from 84 ns to 24 ns.
Queue time stayed at 13 ns for seven records and regressed about
11% for the longest workload. Boost led all four large workloads.
Executable text measured 40,268 bytes.

## Integration

Eight focused tasks took 4.0 seconds on four workers. Eight package
clients took 3.9 seconds on five. Formatting left 1,451 files
unchanged. The package measured 5,362,613 bytes. The lock stayed
unchanged. All 870 tasks passed in 325.5 seconds on seven workers.
The 436 runners covered 2,036 reported cases and three standalone
checks, alongside 434 examples. Generic x86-64 passed the 12
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 681 relative links.
