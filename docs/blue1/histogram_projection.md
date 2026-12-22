# D23 · Two-axis marginals

[Example](../../examples/histogram_projection.mojo) · [Native contracts](../../tests/test_histogram_projection.mojo)

`project_rows(h)` and `project_columns(h)` accept a borrowed
[dense](dense_histogram_2d.md) or [sparse](sparse_histogram_2d.md)
two-axis histogram and return an independent
[IntegerHistogram](integer_histogram.md) on the requested axis.
Keyword arguments `row_flows=True` and `column_flows=True` determine
which original cells contribute. A False value excludes both tails
on that axis, including its corners, even if the other flag is True.
Disabling flows on the retained axis leaves the corresponding output
counts zero. Both flags False give the regular interior.

A source with only zero counts produces a zero histogram. Reject
an unrepresentable result layout or any UInt64 marginal overflow
without changing the source. Allocation follows List. No references
escape. With R and C regular bins, k nonzero cells and L regular
bins on the retained axis, the dense operation takes O((R+2)(C+2))
time, the sparse operation O(k+L+1). Both use O(L+1) output and
O(1) scratch. A huge axis can be eliminated without allocating it.

## Proof and review

Use direct bin addressing (CLRS 4th ed., §11.1). On dense storage
each range independently extends by one on both sides when flows
are enabled. On sparse storage apply the same two predicates to
each positive cell. Each qualifying cell contributes once to the
output slot of its retained logical index. Missing cells add zero.
This proves the marginal and total identities by partitioning the
selected cells. Use the logical index directly, since an underflow
slot below Int.min has no coordinate. The private output is discarded
on failure. Counts are nonnegative, so no intermediate sum can exceed
the final exact bin total.

For each of nine shapes, replay 2,048 weighted coordinates (seed
2301) into fresh one-axis tables, filtering raw coordinates under
all four flag combinations. Compare both marginals of both input
types bin by bin and verify totals. Inject a nonrepresentable
underflow coordinate by logical index. Eliminate a huge sparse
axis and reject retaining it. Test overflow that disappears when
column flows are excluded. The [external replay](horizon.md#d23)
uses the two symmetric flag combinations.
