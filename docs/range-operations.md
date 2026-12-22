# Range operations

Use [the public example](../examples/range_operations.mojo) and run
`pixi run --locked test-range-operations`. The cost model counts moves and
comparisons separately from work inside user operations. All indices are
relative to the borrowed span. No operation retains a reference.

## C01 · Rotate a window

`rotate(window, pivot)` moves the prefix of length `pivot` after the suffix,
preserving order within both parts. Zero and the length are no-ops, so
zero is valid on empty input. A negative or oversized pivot raises
`RangeError.invalid_pivot` before changing anything. Supply a mutable span
of movable elements. Its allocation and length stay fixed. A position may
refer to a different element afterward. Values can own resources and need
no copy operation.

Split the sequence as AB. Reverse A and B independently, then reverse the
whole window. Each pair swap puts the two outermost outstanding elements
in their final reversed positions. Reversing the concatenation exchanges
the blocks and restores order within each, giving BA. This uses the
loop-invariant method of CLRS fourth edition §2.1. With n elements and an
interior pivot p there are ⌊p/2⌋ + ⌊(n−p)/2⌋ + ⌊n/2⌋ ≤ n swaps, no comparisons
of elements, no copies and O(1) temporary elements. Endpoints take O(1)
time. Nontrivial rotations take Θ(n) time, optimal for distinct elements
as every position changes. Generic swaps preserve move semantics where
raw vector stores would need extra representation guarantees.

The scalar path uses the pinned stdlib's `Span.unsafe_swap_elements`
inside the proven bounds. Only for `Int` and n ≥ 16w, where w is
`simd_width_of[Int]()`, use the pinned `Span.reverse` on all three ranges.
It exchanges reversed groups from opposite ends with ordinary element
alignment and handles tails, including a one-element half. This keeps
O(w) scratch at a fixed target width. The length test amortizes three
vector loop setups. We have no measurements for other element types.
`List.reverse` also handles generic elements but requires the whole owner.

Tests compare all 33,411 valid (length, pivot) pairs through length 257
with copied slice concatenation, a forced scalar rotation and an inverse
rotation. They reject four invalid pivots at every length, sweep starting
offsets and tails near 16w, and check 153 move-only placements through
length 16 with a destruction counter per payload. Seed 20261222 generates
the integer fixtures. See the [external protocol](references.md#c01--rotation).

### Rotation measurements

Use [the clean build and CPUs](horizon.md#verification-method) and
[external flags](references.md#c01--rotation). The [driver](../benchmarks/range_operations.mojo)
uses 12 lengths from 3 to 1,048,579 and pivots 1, ⌊n/2⌋ and n−1. For
each, fill guarded rows with (17i + 7row) mod 65521. Restore all rows
before each batch of clamp(⌊262144/n⌋, 2, 8192) calls. Time rotation
and consumption of the first element with the mutated window kept live.
The source and work lists each use (n+2) × batch length integers outside
the operation. Both hosts matched the external output on every small
window and all 36 timing checksums. The table shows median ns per
midpoint rotation (median absolute deviation) over seven batches after
two warmups. The scalar build disables the explicit vector path.

| CPU | n | Scalar | Selected | Boost.Range |
|---|---:|---:|---:|---:|
| Intel | 3 | 6.92 (0.02) | 7.31 (0.013) | 1.85 (0.00085) |
| Intel | 128 | 54.4 (0.042) | 27.9 (0.096) | 15.8 (0.12) |
| Intel | 65,539 | 29,400 (14) | 15,200 (15) | 9,880 (17) |
| Intel | 1,048,579 | 566,000 (5,800) | 410,000 (11,000) | 684,000 (15,000) |
| AMD | 3 | 2.59 (0.0012) | 2.53 (0.0012) | 2.29 (0.0024) |
| AMD | 128 | 40.3 (0.42) | 18.5 (0.0098) | 12.9 (0.063) |
| AMD | 65,539 | 15,000 (30) | 8,680 (90) | 5,480 (13) |
| AMD | 1,048,579 | 243,000 (450) | 141,000 (1,600) | 113,000 (1,700) |

A separate sweep forcing vector reversals on short spans showed losses
at small sizes. At 16w the selected path improved on the scalar baseline
on both hosts. Below the threshold the dispatch itself can cost time.
Boost was faster on most of these midpoint cases. The result at the
largest size changed with CPU. These observations apply to contiguous
64-bit integers on the tested machines, with no speed guarantee.
