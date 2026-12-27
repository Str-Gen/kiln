# F141–F144 · Containers of unique owners

[API](../pointer-container.md) · [Comparison](../references.md#boostpointer-container) · [Driver](../../benchmarks/pointer_container.mojo)

## Invariants

Each live slot has one non-null owner. Returning an extracted
owner transfers the allocation intact. A replacement swaps the old
owner into a local and returns it. The map uses the shared lower
bound operation and checks reverse comparison at that position.
This preserves the original representative of each equivalent key.

Range transfer validates all positions and the final allocation
size before growing the destination. An overlapping move of the
destination suffix creates a gap. The temporarily untracked pointer
is used only by the move and never escapes. If the source ends with
the run, pop into the gap backwards. Otherwise write the source
as A B C with B selected. Reverse C and then the whole suffix after
A. This leaves A C followed by reversed B. Pop B into the gap
forwards. No user operation or raising call occurs while there are
uninitialized slots. Every displaced owner is initialized once at
its final position. A whole-vector swap needs no gap.

The source of a clone stays borrowed. A local vector owns the
completed prefix and releases it on error. Tests inject failure at
each of 16 indices, with separate destruction counts for originals
and copies. Other tests compare `List[OwnedPointer]`, `StableVector`
and `Dict` on shared operations. Enumerate every valid source range
and destination position through lengths eight and five. Check
allocation identity, move-only and immovable payloads, rejection
and lifetime, plus a 4,097-step map trace. Four negative builds
check self-transfer, reuse after consumption, an invalidated borrow
and mutation of the source during cloning.

All 16,384 traces matched Boost.Pointer Container. AddressSanitizer
with leak detection passed nine focused groups covering owners,
intrusive records and formatting.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) on 7, 65,
257, 1,027 and 4,099 elements. Compare `ptr_vector` and `ptr_map`.
Time complete construction and destruction in the first and third
rows. The second row transfers the middle half to another vector
and back. The last row exchanges values at all keys in both
directions. Build inputs before timing. No numeric SIMD operations
apply to the owner lifetimes. All 1,260 checksums matched.

Median ± median absolute deviation in ns at 4,099 elements follows.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Build vector | 49,698 ± 160 | 49,748 ± 117 | 57,667 ± 331 |
| Transfer and restore | 3,649 ± 4 | 1,803 ± 4 | 441 ± 7 |
| Deep clone | 50,009 ± 243 | 49,925 ± 144 | 53,691 ± 260 |
| Exchange by key | 271,947 ± 2,517 | 270,989 ± 1,749 | 218,119 ± 1,065 |

Moving the destination suffix once halved transfer time. Boost
still led both transfer and key exchange. The map comparison also
includes the cost of searching different storage layouts. The
final executable contained 38,676 bytes of text.

## Integration

Eight focused tasks took 3.9 seconds on four workers. Eight package
clients took 3.9 seconds on five. Formatting left 1,461 files
unchanged. The package measured 5,381,393 bytes. The lock stayed
unchanged. All 878 tasks passed in 328.4 seconds on seven workers.
The 440 runners covered 2,047 reported cases and three standalone
checks, alongside 438 examples. Generic x86-64 passed the 11
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 683 relative links.
