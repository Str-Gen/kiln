# F145–F148 · Alignment and bounded storage

[API](../alignment.md) · [Comparison](../references.md#boostalign-buffers-and-offsets) · [Driver](../../benchmarks/alignment.mojo)

## Bounds and lifetimes

For positive power-of-two a, the low bits masked by a − 1 give
the residue. Negating the residue and masking again gives padding
in [0,a). Compare with the remaining space before adding. For
SIMD upward rounding the largest allowed input is Int.max − (a − 1).
No intermediate sum can overflow after this check. For addresses
mask before negation so that no assumption about the sign bit of
a pointer is needed.

Use `std.memory.Allocation` and `Layout` to own the aligned storage.
Keep one initialized prefix during construction. A successful write
advances the boundary by one, so error cleanup visits exactly the
completed slots. A non-raising function uses the standard bulk
initializer. The public view covers fully initialized elements and
carries the allocation's interior origin. A rewind zeros every
discarded byte. Thus unused arena bytes start at zero and return to
zero on every reuse, including padding.

## Checks

Compare `std.math.align_up` and `align_down` across 8,195 offsets
and 13 alignments. Check the last multiple for every positive
power of two in a signed word. Compare lanes 1, 2, 4, 8 and 16
with scalar results and inject failures into each lane. Compare
owned data and actual addresses with standard allocations at six
alignments from eight to 4,096. Exercise a failing initializer at
each of 17 positions and count all destructions. A 10,001-operation
trace checks reservations and rollback.

All 65,536 Boost.Align trace rows matched. Six negative builds
confirmed rejection of a nonpower, an under-aligned type, a write
through an immutable subspan and use of views after owner
consumption, replacement or arena rewind. AddressSanitizer and leak
detection passed the four focused groups.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) on 7, 65,
257, 1,027 and 4,099 elements. Let x = (93073i + 101) mod 2²⁰.
Sum checked upward and downward offsets at alignment 64. Use
groups of w lanes then a scalar tail. For subspans take 24 bytes
aligned to 64 after skipping x mod 128 from a 256-byte buffer.
Sum the start offsets. For construction allocate a 64-byte-aligned
array, initialize values to x and retain the array and final
element. For the arena reserve 1 + x mod 32 bytes aligned to
2 raised to (⌊x/64⌋ mod 7). Write one byte at each returned
offset, sum offsets, retain the arena and clear the used bytes.
Preallocate the arena and byte buffer before timing. The C++
offset arithmetic assumes valid inputs. Kiln checks failures on
each call.

All 1,680 checksums matched. Median ± median absolute deviation
in ns at 4,099 elements follows.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Round both ways, scalar | 3,248 ± 4 | 3,221 ± 6 | 381 ± 0 |
| Round both ways, 2/4/8/16 lanes | — | 1,916 / 838 / 437 / 364, each ± 3–6 | — |
| Aligned subspans | 2,273 ± 0 | 2,273 ± 3 | 2,120 ± 3 |
| Construct and release | 2,440 ± 17 | 928 ± 3 | 270 ± 3 |
| Arena and rewind | 31,908 ± 27 | 10,479 ± 20 | 6,006 ± 3 |

The fastest width for this long workload was 16. The construction
improvement came mostly from expressing the benchmark's positive
modulo by a mask. Changing the initializer alone left it near
2,420 ns. Using the standard span fill for rewind and inlining
reservation cut arena time. Executable text measured 38,059 bytes
including the four additional SIMD kernels.

## Integration

Eight focused tasks took 3.8 seconds on four workers. Eight package
clients took 3.7 seconds on five. Formatting left 1,471 files
unchanged. The package measured 5,397,890 bytes. The lock stayed
unchanged. All 886 tasks passed in 333.7 seconds on seven workers.
The 444 runners covered 2,059 reported cases and three standalone
checks, alongside 442 examples. Generic x86-64 passed the 12
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 687 relative links.
