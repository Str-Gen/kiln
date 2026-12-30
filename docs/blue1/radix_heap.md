# D94 · Monotone radix heap

[Example](../../examples/radix_heap.mojo) · [Native contracts](../../tests/test_radix_heap.mojo)

`RadixHeap[T]` takes unsigned 64-bit priorities. `last()` is zero
initially and then the most recently popped priority, **even when
empty**. Use a fresh heap to start a new sequence. `push(k,value)`
consumes a movable payload and raises without changing the queue if
k is below last. A rejected owned argument is destroyed. Equal
priorities are accepted and their order is unspecified. `pop()`
transfers a RadixEntry with priority and value to the caller.
`peek_priority()` reports the minimum without advancing last.
Both reject empty. `last_redistributed()` counts the entries
rebucketed by the last successful pop, including the popped one
if it moved. Zero initially and for a pop directly from bucket 0.

## Monotonicity and work

Use bucket b = bit_width(k XOR last). Zero holds exact ties.
All keys in bucket b > 0 agree with last at bits above b−1.
At bit b−1 they have a one and last has a zero because k > last.
They therefore exceed every key in earlier buckets. When bucket
zero is empty, advance last to the minimum of the first occupied
bucket. Each bucket keeps its minimum, updated on every arrival,
and a 64-bit mask marks the occupied ones. A bucket only loses
entries by being emptied, or by popping equal keys from bucket
zero, so the minima never need a rescan. Higher buckets keep their highest differing bit.
All entries of the selected bucket share that bit with the new
base and move strictly down. In particular at least one arrives
in bucket zero. This also proves safe removal while redistributing.

For W = 64 use W+1 Lists. Startup costs O(W+1). Read length,
last and the movement counter in O(1). Push is amortized O(1)
and worst-case O(n+1) on buffer growth. A peek takes worst-case O(1) and
a pop O(n+1). Across a sequence each inserted entry moves
at most W times, so insertions and pops together cost O(W+1)
amortized per operation including geometric growth. Capacity retained across all buckets is at
most O((W+1)(1+peak length)). Require representable List sizes
and successful allocation. Costs assume unit moves. No payload
copies or escaping references.

Tests use complemented priorities in the pinned max BinaryHeap.
A separate shift loop classifies every stored key at boundaries
around all 64 powers of two. Tests compare movement counts, live
IDs and priorities through mixed updates and check move-only
destruction on rejection and release. See [comparison](horizon.md#d94).
