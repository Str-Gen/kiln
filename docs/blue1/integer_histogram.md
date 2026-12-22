# D17 · Bounded integer bins

[Example](../../examples/integer_histogram.mojo) · [Native contracts](../../tests/test_integer_histogram.mojo)

`IntegerAxis(low, high)` has one bin per Int in [low,high).
`len(axis)` is B = high − low. Require 1 ≤ B ≤ Int.max−2 so
including both flows fits in Int. The axis owns only its endpoints.
`low()` and `high()` return them. `index(x)` returns −1 below low,
B at or above high, and x − low inside. As in VariableHistogram
the two flow indices are distinct. All axis operations, including
construction and copy, take constant time and space.

`IntegerHistogram(low, high)` owns such an axis and B+2 independent
UInt64 counts, initially zero. Reject a layout whose byte size exceeds
Int.max. Allocation follows List. Creation and independent copy take
O(B) time and storage. `len(h)` excludes flows. `h.index(x)` uses the
axis contract. `h[i]` reads a regular bin, raising outside [0,B).
Use `underflow()` and `overflow()` for flow counts. `fill(x, count=1)`
increments the selected bin, accepting zero and raising on overflow
before modification. All these operations take O(1) time and scratch.
Results are values with no borrow or invalidation concerns.

## Invariant and review

CLRS 4th ed., §11.1 gives direct addressing. For low < 0 check high
against low + (Int.max−2), which fits. Otherwise the ordered difference
already fits. Outliers are classified by comparison before subtraction.
The internal slot is index+1, in [0,B+1], so both tails stay distinct.
Use the same checked increment as RegularHistogram. One classification
and one counter update have no independent lanes to vectorize.

For widths 1 through 33 test domains starting at Int.min, ending at
Int.max and straddling zero. Compare 512 updates per domain with an
explicit equality scan and pinned Counter. Exercise both largest legal
axis widths without dense allocation, impossible dense sizes and
UInt64.max followed by zero and one in each slot. A snapshot check
covers independent copies. The [external comparison](horizon.md#d17)
is limited to bounded differences.
