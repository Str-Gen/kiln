# D20 · Rebin a regular histogram

[Example](../../examples/rebinned_histogram.mojo) · [Native contracts](../../tests/test_rebinned_histogram.mojo)

`RebinnedHistogram(h, factor, remainder, flows)` borrows a
[RegularHistogram](../histogram.md) with B bins. Form groups of
factor consecutive bins from the left. Require factor > 0. Return
an independent histogram with G≥1 regular groups and two flows.

- `RebinRemainder.keep` includes a final short group when necessary,
  even when factor exceeds B.
- `RebinRemainder.to_overflow` routes an incomplete group to
  overflow. Reject a factor that would leave no complete group.
- `RebinRemainder.require_exact` rejects a nondivisor.
- `RebinFlow.keep` preserves underflow and overflow separately.
- `RebinFlow.fold` adds them to the first and last group respectively,
  including any incomplete group routed to overflow. Both flows stay
  zero, including after future fills.

`len(result)` excludes flows. `result[i]` reads a regular UInt64 count.
`source_range(i)` returns its half-open interval of original bin indices
before flow folding. Both raise outside [0,G). `underflow()` and
`overflow()` read flow counts. `index(x)` returns the destination for
a new Float64 observation, with −1 and G for separate flows.
`fill(x, count=1)` adds a UInt64 count. All additions check overflow.
On failure no existing object changes. Values are independent and
there are no references into the result.

Construct in O(B) time with O(G) result storage and O(1) scratch.
Copies are independent and cost O(G) time and space. All lookups,
classification and updates take O(1) time and scratch.

## Proof and review

Retain the original constant-size RegularAxis and classify observations
on that axis first. Computing new floating boundaries from the factor
could change rounding near an edge. Integer division sends source bin
i to group floor(i/factor), equal to G only for a tail routed to
overflow. Then apply the flow policy. This is a total function from
the old slots to new slots. It preserves the mathematical sum without
needing a machine-sized total. For a queried group, multiplying its
index by the factor stays below B. Clamp the width to B minus this
start before adding. This avoids overflow at Int.max. The scalar
reduction uses checked additions because group destinations repeat.

For B=1 to 32 and factors 1 through B+2 test all 2,478 valid policy
combinations. Refill using original edge estimates and both adjacent
Float64 values, infinities and NaN. Compare a linear group search,
check both flow slots, conservation and source intervals. Reset the
source to test independence. Probe invalid factors, Int.max and
overflows during group construction, high-flow routing, folding and
subsequent updates. See the [reduce replay](horizon.md#d20).
