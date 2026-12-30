# CircularBuffer

See [rotation](pointer-ring.md#f247--rotate-either-ring) for signed
shifts and the related circular buffer of unique owners.

Run `pixi run example-circular-buffer` to keep the last three events
and recover the oldest one. A `CircularBuffer[T](capacity)` owns a
fixed number C of slots. Use [BoundedQueue](queue-adapters.md) when
a full FIFO must reject a push.

## Contract

T must be movable and deinitializable. Every operation runs on the calling
thread. Costs assume constant-time element operations. Include actual
copy, move and destruction costs for T. No update grows or reallocates
the buffer, even after clear. T may allocate independently.

| Operation | Result | Cost |
|---|---|---|
| Constructor | Empty, raises for negative or unrepresentable capacity | One reservation of O(C+1) space |
| `len(b)`, `b.capacity()` | Live count n and fixed C | O(1) |
| `append(x)`, `appendleft(x)` | Consume x at the named end and return an Optional | O(1) |
| `pop()`, `popleft()` | Transfer rightmost or leftmost out, raise unchanged if empty | O(1) |
| `enqueue(x)`, `dequeue()` | Textbook queue names for `append` and `popleft` | O(1) |
| [`rotate(steps)`](pointer-ring.md#f247--rotate-either-ring) | Positive right, negative left, empty unchanged | O(1) when full, otherwise O(1+shorter rotation) |
| `b[i]` | Borrow with owner's mutability, raise outside [0,n) | O(1) |
| `chunks()` | Two read-only contiguous spans in logical order, possibly empty | O(1) |
| `for x in b` | Visit left to right, borrowing each live value | O(n+1) |
| `to_list()` | Copy in order when T is copyable | O(n+1) time and result space |
| `clear()` | Destroy the live elements, leaving an empty reusable buffer | O(n+1) |

An append with free space returns None. A full buffer displaces and
returns the opposite end. At C = 0 both append operations return the
incoming value itself. Ignoring the returned Optional drops its contents.
End all element, iterator and chunk borrows before structural mutation,
owner move or destruction. Returned values are independent of buffer
storage. Copying follows T's value semantics.

## Representation invariant

Let h be the head. For C > 0, 0 ≤ h < C and 0 ≤ n ≤ C. Exactly the
slots at (h + i) mod C for 0 ≤ i < n are initialized, once each.
For C = 0, h = n = 0 and no slots are touched. The two runs are
[h,h+min(n,C−h)) and [0,n−min(n,C−h)). No physical index calculation
requires division or forming an unchecked sum.

For an offset i, let r = C−h. Add h only when i < r. Otherwise use
i−r. Both results are in [0,C). Incrementing h reaches C at most, then
resets to zero. Decrement uses C−1 when h is zero. The same bounds apply
to the iterator. A free right insertion uses offset n. A free left
insertion decrements the head before writing. When full, the next right
position is h and the previous head position is the old rightmost.
Moving that one live value out before writing restores the invariant
without shifting any others. Each pop consumes exactly the leaving slot.
The empty and zero-capacity checks precede any such access. These are
the queue invariants of CLRS fourth edition §10.1 with an explicit count
and a different full-insertion policy.

The pinned List reserves the requested capacity, including a non-owning
empty layout at zero. The ring takes this allocation via
`unsafe_take_allocation`, tracking live elements separately. Positive
capacities must fit an Int byte size, treating zero-size T as one byte
for the check. Construction has constant book-keeping and a single
reservation for positive-size, positive-capacity storage. Allocator
failure follows the stdlib. Destruction clears the two live runs then
releases the allocation, consuming the empty placeholder without freeing
it when C = 0. Owner move transfers storage in O(1). Copy when supported
reserves C slots and initializes only n of them, in order from slot zero.
This takes O(n+1) element work and O(C+1) result space. Every update uses
O(1) scratch. Clear runs at most n destructors, none for trivial elements.

The two read-only spans share the same interior origin. Their concatenation
is the logical sequence. Mutate values with checked indexing or `for ref`.
Mojo 1.3's Iterator trait expects an owned Element. When T is copyable
the ring also conforms to Iterable, with exact remaining-length bounds.
Direct `for` loops borrow even move-only values.

## Verification

Mojo 1.3 Deque rounds storage up to a power of two, destroys displaced
values, treats maxlen ≤ 0 as unbounded and can reallocate on clear.
`pixi run test-circular-buffer` uses that Deque with positive maxlen,
saving the opposite end before eviction. At zero the model stays empty
and returns the input. The [Boost.CircularBuffer trace](references.md#boostcircularbuffer)
has the same capacities, seed and 50,000 operations. Each native step
checks logical indexing, iteration, chunk concatenation, owned snapshot,
capacity and storage address. Additional tests cover repeated clear, the
rejecting FIFO, nested Optionals, independent string lists, move-only
eviction and exact destruction, over-alignment, zero-size elements and
copy counts. Build each `tests/compile_fail/circular_buffer_*.mojo`
separately with `pixi run mojo build -I src`. The compiler diagnoses
invalidated borrows across eviction, removal during iteration and clear.

## Snapshot and end-operation measurements

Use the [single-thread protocol](references.md#single-thread-measurements)
with signed 64-bit values. The test sizes are 1, 3, 6, 12, 17, 22, 24, 32, 48,
257, 4096 and 65537. Each batch fills a capacity-n buffer with increasing integers
from zero through n−1. For the wrapped snapshot case continue appending
through n + floor(n/2) − 1. Deque uses maxlen n, capacity and min_capacity
n+1 before rounding, shrink disabled. Boost uses capacity n.

- Push i at the back 500,000 times from i = 0. In the alternating case
  push odd i at the front. Sum evictions. Read the old value before
  each push in Deque and Boost.
- Snapshot max(64, min(80,000, floor(2,097,152 / n))) times. Each timed
  operation includes reservation, copy, reading element i mod n into the
  checksum and destruction. The scalar baseline and Deque copy one value
  at a time into a pre-reserved List. Boost inserts `array_one()` and
  `array_two()` into a reserved vector. Each snapshot uses O(n) output
  space and O(1) scratch. The scalar end operations do no container
  allocation. The ring stores exactly n slots, two indices and an allocation
  descriptor. Deque can retain spare slots for power-of-two addressing.
- Use `keep` or a compiler barrier on the modified buffer or snapshot.
  Add the final sequence sum outside timing. The checksums must match
  on every batch and both hosts.

Selected median nanoseconds per operation (min–max) follow. Push and
Alternate use the same scalar library operations throughout. Copy starts
at head zero. Wrapped copy starts at floor(n/2).

| CPU | n | Operation | Scalar copy | Kiln | Deque | Boost |
|---|---:|---|---:|---:|---:|---:|
| Intel | 1 | Push | — | 1.75 (1.74–2.48) | 2.24 (1.70–3.68) | 1.04 (1.02–1.09) |
| Intel | 1 | Alternate | — | 0.59 (0.59–0.60) | 1.65 (1.62–1.67) | 1.22 (1.21–1.26) |
| Intel | 1 | Wrapped copy | 12.5 (12.3–12.5) | 12.8 (12.5–13.2) | 12.8 (12.7–13.0) | 14.5 (14.5–14.6) |
| Intel | 3 | Push | — | 0.62 (0.61–0.63) | 1.65 (1.62–2.11) | 1.08 (1.07–1.18) |
| Intel | 3 | Alternate | — | 0.59 (0.59–0.60) | 1.66 (1.63–1.76) | 1.22 (1.21–1.23) |
| Intel | 3 | Copy | 12.8 (12.7–13.0) | 13.4 (13.4–13.6) | 14.4 (14.2–31.6) | 13.2 (13.2–13.3) |
| Intel | 3 | Wrapped copy | 28.4 (27.9–28.6) | 29.6 (29.5–31.7) | 31.6 (30.9–35.0) | 21.5 (20.7–22.5) |
| Intel | 6 | Wrapped copy | 30.4 (30.0–31.9) | 31.5 (31.2–32.1) | 38.7 (34.1–41.1) | 19.8 (19.7–19.8) |
| Intel | 12 | Wrapped copy | 35.7 (35.5–36.0) | 36.0 (35.7–36.1) | 41.7 (41.0–53.2) | 18.1 (18.0–18.1) |
| Intel | 17 | Push | — | 1.38 (1.35–3.10) | 4.61 (3.65–4.78) | 1.08 (1.07–1.10) |
| Intel | 17 | Alternate | — | 1.33 (1.31–2.91) | 3.65 (3.62–4.21) | 1.29 (1.21–1.33) |
| Intel | 17 | Copy | 40.9 (40.7–41.0) | 41.0 (40.7–41.4) | 53.0 (48.5–64.1) | 15.8 (15.8–15.9) |
| Intel | 17 | Wrapped copy | 40.7 (40.6–41.1) | 41.2 (40.6–41.9) | 48.0 (45.1–57.8) | 19.5 (19.5–19.6) |
| Intel | 22 | Wrapped copy | 46.8 (46.7–47.8) | 46.6 (46.2–47.2) | 64.5 (60.3–75.2) | 19.9 (19.8–20.3) |
| Intel | 24 | Wrapped copy | 48.8 (48.6–49.4) | 35.4 (35.2–38.9) | 67.2 (64.3–74.3) | 20.1 (19.8–20.7) |
| Intel | 32 | Wrapped copy | 56.8 (56.5–57.0) | 39.0 (38.8–39.4) | 65.0 (61.7–79.4) | 19.9 (19.8–20.3) |
| Intel | 48 | Wrapped copy | 83.0 (82.6–83.3) | 42.8 (42.6–42.9) | 82.3 (79.8–110.1) | 19.0 (19.0–20.0) |
| Intel | 257 | Copy | 359.0 (357.9–359.4) | 70.6 (69.7–71.1) | 259.7 (246.3–373.6) | 37.8 (37.6–38.5) |
| Intel | 257 | Wrapped copy | 357.1 (356.5–358.2) | 68.3 (67.6–69.0) | 247.0 (245.6–247.5) | 48.4 (44.9–51.0) |
| Intel | 4096 | Push | — | 1.37 (1.36–1.38) | 3.56 (3.51–4.68) | 1.11 (1.10–1.14) |
| Intel | 4096 | Alternate | — | 1.32 (1.31–1.33) | 3.63 (3.59–3.67) | 1.22 (1.21–1.28) |
| Intel | 4096 | Copy | 5410.6 (5405.0–5423.8) | 953.7 (941.9–957.9) | 4861.7 (4840.5–5143.1) | 1639.7 (1638.4–1698.3) |
| Intel | 4096 | Wrapped copy | 5408.4 (5405.4–5566.8) | 961.3 (949.5–1034.1) | 4875.6 (4834.7–4999.2) | 1037.7 (1036.2–1039.5) |
| Intel | 65537 | Push | — | 1.42 (0.67–1.43) | 1.62 (1.59–1.63) | 1.16 (1.09–1.19) |
| Intel | 65537 | Alternate | — | 0.59 (0.59–0.61) | 1.64 (1.63–1.67) | 1.31 (1.21–1.42) |
| Intel | 65537 | Copy | 38910.5 (38869.7–39086.2) | 8508.9 (8458.4–8557.1) | 39281.6 (39223.4–39776.9) | 21026.7 (20338.6–21674.7) |
| Intel | 65537 | Wrapped copy | 38821.9 (38809.6–38850.9) | 10047.1 (10000.9–10080.9) | 39265.1 (39211.0–39492.7) | 20237.1 (19658.8–20872.1) |
| AMD | 1 | Push | — | 0.57 (0.57–1.03) | 1.67 (1.67–1.70) | 3.14 (3.12–3.21) |
| AMD | 1 | Alternate | — | 0.62 (0.62–0.65) | 1.67 (1.67–1.67) | 1.68 (1.68–1.69) |
| AMD | 1 | Wrapped copy | 13.0 (13.0–13.1) | 14.0 (14.0–14.1) | 13.4 (13.3–13.5) | 8.1 (8.1–8.1) |
| AMD | 3 | Push | — | 0.60 (0.59–0.60) | 1.67 (1.67–1.67) | 3.16 (3.13–3.18) |
| AMD | 3 | Alternate | — | 0.65 (0.63–0.65) | 1.67 (1.67–1.67) | 1.68 (1.68–1.68) |
| AMD | 3 | Copy | 13.6 (13.4–14.0) | 14.6 (14.5–14.8) | 14.3 (14.2–14.3) | 8.5 (8.3–8.8) |
| AMD | 3 | Wrapped copy | 13.7 (13.6–13.7) | 14.6 (14.5–14.6) | 14.3 (14.2–14.3) | 9.9 (9.8–10.0) |
| AMD | 6 | Wrapped copy | 14.8 (14.7–14.8) | 15.5 (15.3–15.5) | 15.4 (15.4–15.5) | 10.5 (10.4–10.7) |
| AMD | 12 | Wrapped copy | 17.0 (17.0–17.0) | 17.4 (17.4–17.5) | 17.7 (17.7–17.8) | 10.4 (10.3–10.5) |
| AMD | 17 | Push | — | 0.59 (0.59–0.59) | 1.67 (1.67–1.67) | 3.16 (3.13–3.18) |
| AMD | 17 | Alternate | — | 0.65 (0.62–0.83) | 1.67 (1.67–1.67) | 1.68 (1.68–1.68) |
| AMD | 17 | Copy | 19.1 (19.1–19.1) | 19.1 (19.1–19.2) | 19.5 (19.5–19.9) | 9.3 (9.0–9.6) |
| AMD | 17 | Wrapped copy | 19.2 (19.1–19.2) | 19.2 (19.1–19.3) | 19.6 (19.5–19.7) | 10.7 (10.6–10.8) |
| AMD | 22 | Wrapped copy | 21.8 (21.8–21.8) | 21.6 (21.6–21.7) | 21.4 (21.3–21.9) | 11.1 (11.1–11.2) |
| AMD | 24 | Wrapped copy | 22.8 (22.8–22.8) | 22.7 (22.6–22.7) | 22.2 (22.1–22.7) | 10.5 (10.4–10.6) |
| AMD | 32 | Wrapped copy | 27.2 (27.2–27.3) | 26.9 (26.9–27.0) | 25.3 (24.8–25.7) | 10.6 (10.5–10.6) |
| AMD | 48 | Wrapped copy | 36.2 (36.1–36.2) | 17.9 (17.8–18.2) | 31.3 (31.0–31.7) | 13.2 (13.1–13.4) |
| AMD | 257 | Copy | 169.5 (169.1–170.0) | 28.2 (28.0–28.4) | 121.9 (121.5–122.3) | 20.5 (20.5–20.6) |
| AMD | 257 | Wrapped copy | 164.8 (164.6–165.0) | 29.1 (28.9–29.5) | 125.4 (125.2–125.9) | 22.5 (22.5–22.6) |
| AMD | 4096 | Push | — | 0.58 (0.58–0.58) | 1.67 (1.67–1.67) | 3.16 (3.13–3.18) |
| AMD | 4096 | Alternate | — | 0.65 (0.62–0.74) | 1.67 (1.67–1.67) | 1.68 (1.68–1.68) |
| AMD | 4096 | Copy | 2314.5 (2310.1–2321.8) | 266.8 (255.9–272.8) | 1561.8 (1559.0–1571.4) | 278.1 (277.6–281.4) |
| AMD | 4096 | Wrapped copy | 2313.7 (2310.2–2317.4) | 282.9 (279.7–287.9) | 1562.5 (1552.7–1583.3) | 293.0 (292.7–294.5) |
| AMD | 65537 | Push | — | 0.58 (0.58–0.59) | 1.67 (1.67–1.67) | 3.15 (3.14–3.16) |
| AMD | 65537 | Alternate | — | 0.65 (0.62–0.74) | 1.67 (1.67–1.67) | 1.68 (1.68–1.68) |
| AMD | 65537 | Copy | 36675.3 (36650.6–36698.5) | 5821.4 (5787.5–5856.0) | 24720.4 (24696.0–24754.1) | 5533.8 (5529.4–5574.2) |
| AMD | 65537 | Wrapped copy | 36728.4 (36688.2–36742.0) | 6043.6 (6011.1–6117.2) | 24573.5 (24537.7–24780.0) | 5658.2 (5591.7–6000.9) |

For a snapshot the fast path reserves disjoint storage and passes each
nonempty contiguous run to `List.extend`. The pinned stdlib can copy
trivial values in bulk. It invokes copy constructors for owned elements.
No speculative loads cross the live range. This preserves copy and tail
semantics without a manual SIMD loop. A full push, by contrast, must
transfer exactly one old value before writing the new one. There is no
batch of independent lanes to compute.

A separate sweep took 30,000 snapshots per batch for n = 1…65, both
layouts. The reference appends one element at a time. Variants were
two unconditional extends, skipping the empty second extend, scalar for
up to one vector followed by extends for larger inputs, and the shipped
policy. The initial bulk approach could cost more for small split runs,
especially pairs of three or six integers. The policy now uses scalar
iteration below floor(6 × target SIMD bytes / max(1, sizeof(T))) elements,
allowing for setup of two runs. For Int the bulk path starts at 24 on
Intel and 48 on AMD. This trades some earlier possible gains for lower
small-input overhead. A tiny copy can still pay for the branch. Both
hosts show a large advantage over per-item copying at 257 and above.
There is no claim of a universal crossover or faster push operations.

Timing varied during the Intel runs. Two apparent regressions in the
sweep prompted a check alternating scalar and library order each batch
(50,000 copies on the same prebuilt ring). At 17 unwrapped integers
the Intel medians were 18.8 (18.7–19.3) and 18.8 (18.7–18.8) ns.
At 53 wrapped they were 89.7 (88.3–90.5) and 57.9 (57.9–58.5) ns.
The respective AMD results were 22.9 (22.7–23.4) and 19.4 (19.4–19.5),
then 39.2 (39.2–39.3) and 23.5 (23.5–23.6). The slowdowns did not
recur in the alternating runs. Frequency changes were uncontrolled.
