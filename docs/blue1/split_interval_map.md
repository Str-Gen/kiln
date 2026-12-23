# B18 · split interval map

SplitIntervalMap uses half-open Int endpoints with signed Int values.
add sums on overlaps, fills gaps and absorbs zero. Empty or zero
additions are no-ops. erase clears the domain interval. Reversed
intervals or unrepresentable sums raise without changing the map.
get returns zero off support. len counts pieces and segments copies
them in order (empty initially). No borrow escapes.

Preflight tests every overlap against a sign-specific safe bound.
Then the unjoined IntervalMap sweep emits exterior pieces unchanged,
splits at each overlap and fills uncovered gaps before the cursor.
Zero pieces disappear with their interior cuts. Each input piece
produces constant work and output. For s segments edits cost O(s+1)
time and scratch. Storage, snapshots, copy and destruction are O(s+1).
Construction, move and len take O(1), get takes O(log(s+2)) via
binary search. Output-dependent scalar emission preserves boundaries.
Two List models check dense sums and the live endpoint ledger.

[Boost replay and timings](references.md#b18)
