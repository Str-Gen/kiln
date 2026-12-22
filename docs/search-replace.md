# Search and replace

[Source](../src/datastructures/search_replace.mojo) ·
[example](../examples/search_replace.mojo) ·
[tests](../tests/test_search_replace.mojo) ·
[driver](../benchmarks/search_replace.mojo)

Run `pixi run test-search-replace` and `pixi run example-search-replace`.
Use the locked compiler and [verification protocol](horizon.md#verification-method).
The tables give median ns per call (MAD), seven timed batches
after two warmups on CPU 3. Alternate two fixtures prepared
outside timing, including result allocation and destruction.
Keep whole results and verify them before timing. Memory counts
exclude allocator overhead. See [fixture definitions](references.md#c81--z-array).

## C81 · Z array

`z_array(data[,equal])` returns the longest prefix shared with
each suffix, including n at position zero, or no entries for
empty input. Use stable equivalence, defaulting to equality.
Borrow input without mutation, copying symbols or saving views.
Check that the 8n-byte result is representable before comparing.

Maintain a half-open interval [l,r) matching the prefix, with
the furthest end reached so far. For i inside it, transfer the
match at i−l up to r−i symbols. If that match ends earlier,
its mismatch transfers too. Otherwise test beyond the known
prefix and extend r. For i outside, start from zero. The same
prefix information that avoids rescanning in string matching
(CLRS fourth edition, chapter 32) here describes each suffix
directly. Successful comparisons beyond the interval advance
the frontier, at most n−1 times. Each noninitial suffix incurs
at most one failed comparison. Thus O(1+n) time and constant
scratch besides the owned result, assuming O(1) equivalence.

Compare all 29,524 ternary words through length nine with literal
scans. Check String symbols, pinned `startswith` on ASCII slices,
independent result ownership and comparison counts for 65,539
values under six periodic equivalences. No Boost Z-array match
is identified.

For n=4097, repeated symbols make many literal scans long.
Across five sizes the Z algorithm beat literal scans in
7/15 groups. It lost all five four-symbol groups, where most
literal scans end quickly. Intel verification is pending.

| Fixture | AMD native | AMD literal |
|---|---:|---:|
| Four symbols | 4.26e+03 (2.1) | 2.85e+03 (9.4) |
| Equal | 7.32e+03 (5) | 1.69e+06 (4.4e+02) |
| Period five | 4.42e+03 (5) | 3.44e+05 (3.8e+02) |

## C82 · All matching rotations

`rotation_offsets(source,target[,equal])` returns increasing left
offsets. Different lengths give no offsets and two empty sequences
give the single identity [0]. Otherwise consider offsets 0…n−1.
Use C81's stable equivalence and ownership rules.

Index the virtual concatenation of target, source and the first
n−1 source symbols. At n+k the next n symbols are precisely the
rotation by k. Thus a Z value **at least** n is necessary and
sufficient, even when it extends through the target boundary.
No sentinel, symbol copies or allocations for concatenation.
The Z loop passes indices in increasing order, so its second
index being in the target implies both are. Guard n before
forming 3n−1. At most 6n−4 comparisons, O(1+n) time, 8(3n−1)
temporary bytes for equal positive lengths plus an owned list
of at most n offsets. Length mismatch costs O(1).

Test all 21,845 equal-length binary pairs through seven with
pinned `Deque.rotate(-1)`, unequal lengths, strings and a
65,536-symbol case under modular equivalence. Compare all
87,381 pairs through eight by [physical Boost.Range rotations](references.md#c82--rotation-offsets).
All 90,968 AMD count and offset rows matched.

At n=4095 direct scans win for four symbols where mismatches
are frequent. This held at all five sizes. The linear algorithm
won 8/15 groups overall, all on the two repetitive inputs.
Intel verification is pending.

| Fixture | AMD native | AMD literal |
|---|---:|---:|
| Four symbols | 1.94e+04 (26) | 6.08e+03 (1.3) |
| Equal | 3.04e+04 (96) | 1.24e+07 (2.5e+03) |
| Period five | 1.99e+04 (15) | 2.49e+06 (1.2e+03) |
