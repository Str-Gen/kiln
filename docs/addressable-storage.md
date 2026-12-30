# Range transfer, variable reservations and priority updates

| Goal | API | Example |
|---|---|---|
| Move a block of jobs | `LinkedDeque.splice_before` and `transfer_before` | [Job handoff](../examples/deque_splice.mojo) |
| Hold at most C items with a smaller idle reservation | `SpaceOptimizedBuffer[T]` | [History](../examples/space_optimized_buffer.mojo) |
| Change a live priority by key | `AddressableFibonacciHeap[T, before]` | [Expedite a job](../examples/addressable_fibonacci_heap.mojo) |
| Change the queue used by Dijkstra | `dijkstra[Queue]` | [Fibonacci queue](../examples/dijkstra_queue.mojo) |

These containers accept move-only payloads. Storage uses the standard
library allocation policy. Finish borrows before structural changes,
moves and destruction. Costs count one payload move, drop or comparison
as constant work. [Slot keys](blue1/slot_arena.md) identify a live slot,
its owner and its generation. Retain the original key or call `.copy()`.
Mutating its fields violates the contract.

## Moving a range

A [linked deque](blue1/linked_deque.md) accepts positions as
`Optional[SlotKey]`. Pass `None` for the end of the corresponding chain.
For a fresh key k, `k^` transfers the key into the optional. Use
`k.copy()` if k is still needed. The range starts at first and ends
immediately before stop. Equal endpoints denote an empty range.

- `q.splice_before(anchor, first, stop)` rearranges q. If anchor is
  within the range or equals stop, the order stays the same. Every
  key survives and the payloads remain in place.
- `q.transfer_before(anchor, source, first, stop)` moves from a
  **distinct** source to q. It returns an owned `List[SlotKey]` in the
  original order. Only source keys for transferred elements expire.
  All other keys retain their owner. Keep the returned keys to address
  the new positions, even if the corresponding source slots are reused.

The destination anchor is checked first. Then the source endpoints
are checked in order and the range must reach stop by following next
links. A stale key, foreign owner or backwards range raises before any
link changes. The bulk transfer checks result length and slot capacity
and prepares destination storage before unlinking. An aliasing call with
two mutable references to one deque is a compile-time error.

Validation visits k elements. Self-splicing reconnects three gaps
in O(1) extra time and space. Cross-owner transfer moves k payloads,
assigns fresh identities and takes amortized O(k+1) time, O(s+k+1)
on growth for s allocated destination slots and O(k+1) output space.
Source slots become reusable unless their generation is exhausted.
The equivalent Boost list uses compatible allocators and can retain
iterators through the transfer. Kiln's keys encode the owner.

## Bounded history

`SpaceOptimizedBuffer[T](capacity, min_capacity=0)` checks that the
maximum is nonnegative, the byte count fits and the minimum is in
[0, capacity]. The floor is a keyword argument. The initial storage
has that many slots. At all times,

```text
0 ≤ len(q) ≤ q.reserved_capacity() ≤ q.capacity()
0 ≤ q.min_capacity() ≤ q.reserved_capacity()
```

`append` and `appendleft` return an optional containing the opposite
victim at the logical limit. At zero capacity they return the input.
Otherwise an insertion with space returns `None`. `pop` and `popleft`
move out the last and first element respectively, raising on empty.
`enqueue` and `dequeue` are the textbook queue names for `append` and
`popleft`. Read or modify `q[i]` in O(1) with 0 ≤ i < len(q). Out-of-range
access raises. `clear` destroys all live elements and restores the
minimum reservation. Copying is available when T is copyable and
duplicates the live elements into an equal reservation.

On exhaustion, double the reservation, starting from one. After a
removal, halve it while at most one third is occupied, stopping at
the floor. If the element count plus one fifth of the candidate
(rounded down) reaches that candidate, double again for headroom.
All growth is capped at the logical limit. For example, a limit of 35
and floor of 0 gives 2, 4, 8, 16, 32, 35 slots as the ring fills.
Draining it gives 17, 8, 4, 2, 0 slots.

The [fixed ring](circular-buffer.md) owns the live values. On resize,
draining its back into the new front preserves logical order through
wraparound. End operations cost O(1) amortized and O(n+1) on relocation.
The gap between a growth threshold and the next shrink threshold pays
for relocation. At a floor or ceiling, unchanged reservations skip
relocation entirely. Copy and clear take O(n+1) work. Space is
O(reserved_capacity+1), plus a second ring during relocation.

## Addressable priorities

`AddressableFibonacciHeap[T, before]()` accepts a nonthrowing strict
weak order. `before(a, b)` means a has higher priority. With `a < b`
the best value is the minimum and increasing priority decreases its
numeric value. Ties are unstable. Choose the [value heap](heaps.md)
for copies and merging.

| Operation | Contract | Amortized work |
|---|---|---|
| `push(value)` | Take ownership and return a new `SlotKey` | O(1) |
| `contains(key)`, `len(h)` | Liveness and live count | O(1) |
| `peek()`, `h[key]` | Read-only borrow. Empty peek or invalid key raises. | O(1) |
| `increase(key, value)` | Replace with equal or higher priority. Reject an invalid key first, then a worsening change. | O(1) |
| `pop()`, `erase(key)` | Transfer the best or specified value and expire its key. Empty pop or invalid key raises. | O(log(n+1)) |
| `validate()` | Check links, ranks, root minimum, occupancy and free slots. Corruption raises. | O(s+1) |

`insert`, `minimum`, `extract_min`, `decrease_key` and `delete` are the
textbook names for `push`, `peek`, `pop`, `increase` and `erase`.

An unsuccessful replacement consumes its argument and leaves the heap
unchanged. A successful one destroys the old value. A move of the owner
preserves the keys. Retained storage is O(s+1) for s allocated slots.
Growing the arena can cost O(s+1) on one push. A chain of cuts or a
complete consolidation can cost O(n+1) on one operation. Diagnostics
use O(s+1) extra space and traverse iteratively.

## Choosing a Dijkstra queue

Both list and immutable span overloads use the same
[checked path algorithm](weighted-graph-algorithms.md#dijkstra).
`dijkstra(V, edges, source)` selects `FibonacciDijkstraQueue`.
`dijkstra[IndexedDijkstraQueue](V, edges, source)` changes the queue.
Both select the smaller vertex ID on equal distances and keep the first
edge on equal path weights. The indexed version costs O(V+E+(V+E)log(V+1)+1).
The Fibonacci version costs O(E+V log(V+1)+1). Both use O(V+E+1) space.

A custom `DijkstraQueue` owns its state. Its constructor receives V.
`len` counts present vertices. `improve(vertex, distance)` inserts
an absent ID or strictly decreases its nonnegative `Int64` distance.
`pop_min()` removes and returns a `PriorityEntry[Int64]` ordered by
(distance, vertex). The two built-in queues reject invalid IDs,
negative distances, non-improvements and empty pops. The algorithm
only issues valid calls. There are at most E+1 improvements and V
extractions. See the [review](f-series/review-wave20.md) for measured
overhead on two graph shapes and the heap invariants.

Both built-in types are also a `VertexQueuePolicy`, which supplies a queue
for any ordered priority type. A policy defines `Queue[T]`, a `VertexQueue`
whose `Priority` is T. `IndexedVertexQueue[T]` and `FibonacciVertexQueue[T]`
are the built-in ones and also work alone.
