# B03 · devector

DeVector[T] is a contiguous double-ended sequence. Empty construction,
len, capacity and checked indexing take constant time. Finish using any
element borrow before mutation, transfer or destruction. append and
appendleft take ownership, even on failure. pop and popleft transfer
ownership in O(1), raising unchanged on empty. enqueue and dequeue are
the textbook queue names for append and popleft. reserve(c) ensures at
least c total slots, with no promise about their split. Negative or
unrepresentable requests raise.

Only [head,head+length) is live. Before an end would cross a
boundary, move all values into a centered fresh CircularBuffer of
capacity C, doubling if over half full and using at least four slots.
Thus neither wrap nor eviction occurs. Each rebuild moves O(n+1)
values and restores at least floor(C/4) slots at each end. Consuming
that slack needs Ω(C) operations, paying for the next rebuild.
An explicit reserve that grows storage pays O(n+1) including credit
for an immediate rebuild if nearly full. Pushes are amortized O(1)
and worst-case O(n+1) plus allocation, assuming constant moves.
Capacity tracks peak size or reservation, never shrinks and temporarily
coexists with the old buffer. Growth beyond representable doubling or
slot byte count raises, allocation follows List. No SIMD across
move-only lifetimes. Tests use collections/deque.mojo and List snapshots
plus per-element destruction counters.

[Boost replay and timings](references.md#b03)
