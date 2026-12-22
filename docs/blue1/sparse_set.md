# D92 · Sparse set

[Example](../../examples/sparse_set.mojo) · [Native contracts](../../tests/test_sparse_set.mojo)

`SparseSet(u)` owns a subset of integers in [0,u). A zero
universe is valid. Reject negative u or sizes whose two Int
arrays exceed Int.max bytes together. Require available storage.
The set starts empty. `universe()` returns u. `len(s)` returns
the live count. `contains(k)` returns false for out-of-range k.
`add` and `remove` return whether the set changed and raise
before mutation on out-of-range keys. `clear()` logically empties
the set and keeps storage. `values()` borrows a read-only Span
of all live keys in unspecified order. Finish the borrow before
editing, moving or dropping the owner. Deletion can reorder keys.

## Inverse positions

Use direct addressing as in CLRS fourth edition chapter 11,
coupled to a dense array. Both arrays are initialized. If m is
the current count, only dense[0:m] is live. Each live key maps
back to its own unique position via sparse. For an in-range
candidate k, read i = sparse[k]. Require i < m and dense[i] = k.
This second check rejects stale positions even after the dense
prefix has grown again. No uninitialized data is examined.

An absent valid key ensures m < u. Append it to the prefix and
set its inverse. On removal move the last member into the gap,
repair its inverse and shorten the prefix. Clearing changes only
m. Neither action needs to erase stale integers. Construction,
independent copy and storage cost O(u+1). Every other operation
above costs O(1) worst case and no additional allocation. Iterating
the borrowed prefix costs O(m+1).

Tests check the inverse and the pinned stdlib Set after all
16,807 five-operation histories on three keys, full and reverse
fills, stale indices after clear and 8,192 seeded updates.
No matching Boost comparison was identified.
