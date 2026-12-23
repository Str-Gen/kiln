# D96 · Hierarchical bucket queue

[Example](../../examples/bucket_queue.mojo) · [Native contracts](../../tests/test_bucket_queue.mojo)

`BucketQueue[T](u)` starts empty and accepts Int priorities in
[0,u). A zero limit is valid. Negative or oversized limits raise.
`push(priority,value)` consumes a value, rejecting invalid keys
and Int size overflow before changing the queue. Failed insertion
releases the argument. Later keys may decrease. `peek_priority()`
returns the smallest live priority and `pop()` transfers a
BucketEntry with priority and value, FIFO among ties. Both reject
empty. `limit()` and `len` report the exclusive priority limit
and number of entries. No payload copies or escaped borrows.

[D110](dial_paths.md) adds `occupied(i)` to check a valid priority
in O(1) and `pop_at(i)` to remove its oldest entry in O(h) time
without affecting FIFO order elsewhere. Invalid priorities raise,
as does removing from an empty row. Both minimum and direct removal
share the same occupancy repair. See [direct removal tests](../../tests/test_dial_paths.mojo).

## Occupancy proof

A priority has a pinned Deque exactly when nonempty. One
[DynamicBitSet](../dynamic-bitset.md) bit records this at level
zero. Higher levels summarize the previous level's words,
one bit per nonzero word, stopping at a single word. On first
insertion into a bucket, set its bit and every ancestor bit.
On removal of the final item, release the row and clear its bit.
Stop clearing once the containing word still has another set bit.
Tail padding always remains zero.

Descend from the top word. The first set bit names the earliest
nonempty word below, so starting a search at the beginning of that
word always succeeds in one word inspection. At level zero the
first set bit gives the least priority. There are no empty word
scans between occupied buckets.

For h = O(1+log₆₄(u+1)) levels construction takes O(u+1).
Reads of length and limit cost O(1). Peek and pop take O(h)
worst case with O(1) scratch. Push costs O(h) amortized and
O(h+bucket length) worst case on Deque growth. Disable shrinking
inside a row. Storage is O(u+1) plus the sum of peak lengths
of currently occupied buckets since each last became nonempty.
Assume unit moves and successful representable allocations.

Tests compare all minima and FIFO tags with a Dict scan, inspect
every occupancy level at word boundaries through 262,145 buckets,
and check rejected keys, repeated fills and move-only destruction.
See [comparison](horizon.md#d96).
