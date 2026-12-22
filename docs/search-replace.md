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
