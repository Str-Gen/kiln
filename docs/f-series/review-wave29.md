# F113–F116 · Blocks and shared values

[API](../block-pools.md) · [Boost setup](../references.md#boostpool-and-boostflyweight) · [Driver](../../benchmarks/block_pools.mojo)

## Identity and reuse

`SlotArena` supplies a stable identity for each block. One free bit
per slot describes its space. `ChunkPool` keeps blocks in doubly
linked lists by their longest free run, with one mask bit per
nonempty list. The first set bit at or above the requested length
gives the tightest fitting block in constant time. `ObjectPool` only
needs one list of non-full blocks. To place a run, intersect the free
mask with a shifted copy. Each step doubles the guaranteed length.
Overlap the last pair of spans to match the requested length exactly.
Choose the lowest valid start bit. The measurements below predate the
segregated lists and scanned the non-full blocks for longer runs.

Each start stores a positive ticket with six low bits reserved for
length minus one. The ticket increments across the entire pool.
Clearing a start invalidates all its keys. Reusing an address, a
start position or a block descriptor cannot revive one. Reclamation
rebuilds the lists in descriptor order. Independent payload
buffers avoid relocating live objects.

The interning index maps a digest to a standard `List` of strong
or weak `ArcPointer` entries. Tracked mode upgrades before comparing
values. A sweep rebuilds the index at a threshold of 32 entries or
twice the previous live count, whichever is larger. A handle borrow
uses the owned interior origin of the handle. One early compile
probe allowed replacing a borrowed handle. Tying the origin to the
stored entry fixed it. Nine negative builds now reject invalid block
parameters and invalid borrows or attempted mutation.

## Checks and measurements

The native tests include collisions, fragmented runs, block
boundaries, owner moves, stale keys and destruction counts. The
external trace compared bytes, object contents, live counters and
identity of simultaneously held values after each of 32,768
updates. All rows agreed. Independent allocation addresses and
metadata reclamation times are outside the comparison.

One pinned Threadripper PRO 9955WX logical CPU, Mojo 1.3.0
(`421b1046`), g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -DNDEBUG
-ffp-contract=off`. Three processes per build, two warmups and
seven timed samples at 7, 257 and 1,027 operations. All 945
checksums were stable across the two Mojo builds and the Boost
control. Median ± median absolute deviation in ns at 1,027.

| Workload | Kiln | Boost |
|---|---:|---:|
| Acquire, touch and release 1–4 contiguous 16-byte slots | 23,168 ± 84 | 12,080 ± 58 |
| Insert, update and remove owned integers | 13,557 ± 39 | 65,968 ± 17 |
| Same integer workload using `SlotArena` | 10,621 ± 25 | 65,961 ± 43 |
| Retained factory hits | 11,101 ± 40 | 1,174 ± 1 |
| Tracked factory hits | 13,249 ± 10 | 7,744 ± 5 |

The integer rows share the Boost.Pool object control. The reverse
release order and ordered free list affect this result. The simpler
arena remains a good choice when relocating values is acceptable.
Kiln checks key liveness and uses independent factory instances.
Boost uses direct pointers and unlocked shared factories. The hit
test keeps all 127 distinct keys alive. These measurements do not
predict workloads dominated by misses or large payloads.

## Integration

Eight focused tasks took 4.2 seconds on four workers. Eight package
clients took 4.0 seconds on five. Formatting left 1,390 files
unchanged. The package measured 5,221,576 bytes with the same lock.
All 822 tasks passed in 309.8 seconds on seven workers. The 412
runners covered 1,963 reported cases and three standalone checks,
alongside 410 examples. All fourteen focused cases passed on generic
x86-64. The eight clients and driver compiled for generic Linux
AArch64. Intel and Arm execution are pending.
Documentation checks followed 652 relative links.
