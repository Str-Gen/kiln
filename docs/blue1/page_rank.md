# D64 · PageRank

[Example](../../examples/page_rank.mojo) · [Native contracts](../../tests/test_page_rank.mojo)

`page_rank(graph, max_iterations=20, damping=0.85,
tolerance=1e-12, early_stop=False)` borrows a stable
[DirectedGraph](../graph-storage.md). Start with uniform
probabilities. Each step redistributes the full rank of
zero-outdegree vertices uniformly. All outgoing arcs of a
nonempty row get equal shares, so loops and multiplicity
matter. Mix with uniform teleportation of weight 1−damping.

Return a PageRankResult with owned Float64 `ranks`, number
of `iterations`, final `dangling_mass` (rank on sinks),
`delta` (last L1 change) and `converged` (last delta at
most tolerance). Run exactly the requested count unless
early stopping is enabled and that condition holds. For
zero steps return the starting distribution, zero delta
and false. An empty graph always returns [], zero steps,
zero masses and true. Reject negative iteration counts,
nonfinite parameters, damping outside [0,1], negative
tolerance, invalid sizes, degrees or vertex IDs, even if
no steps are requested. Counter and mass status distinguish
an iteration limit from a numerical error, which raises.

## Recurrence and numerical review

Let n > 0, d be damping, r the current vector and S its
total on sinks. Initialize every destination with
((1−d)+dS)/n. Add d·r[u]/outdegree(u) along each arc.
Only then overwrite r, dividing by the new total to limit
mass drift. Every non-sink gives away its entire damped mass.
Thus in real arithmetic a nonnegative vector of mass one
retains these properties and the division is by one.

The stochastic part has L1 operator norm one on column
probabilities. The affine map therefore contracts by at most
d when d < 1. In exact arithmetic a last change δ bounds the
remaining L1 error by dδ/(1−d) from the geometric series.
At d near one this estimate magnifies small errors. At d = 1
the chain may be periodic or have multiple stationary vectors.
The flag describes the observed step, with no promise of
accuracy beyond this residual test. Repeated normalization
and rounding can change the stopping iteration near tolerance.

Use the [compensated scalar sum](weighted_histogram.md) for
incoming traffic, total mass, sink mass and L1 change. Reject
nonfinite accumulations, nonpositive total mass or invalid
new probabilities. Large integer counts above 2⁵³ can round
on conversion, and tiny probabilities can underflow to zero.
Require stable constant-time graph access, enough memory and
ordinary IEEE arithmetic without reassociation. For k actual
steps, time is O(1+(1+k)(V+E)). Space is O(1+V) for degrees,
ranks and one accumulator per vertex. The graph's vertex
limit covers the widest of these buffers. Copies of the
result own fresh storage in O(V+1) time and space.

## Verification

The pinned stdlib supplies no PageRank operation. Build the
entire transition matrix independently, including teleportation
inside each row, and multiply in reverse source order without
rescaling. Compare all 512 three-vertex digraphs with selected
arcs duplicated, 5 damping choices including both endpoints
and 0, 1, 7 and 23 steps. Check a 13-vertex graph with a sink
at the Float64 predecessor of 1 for 31 steps. Absolute bounds
of 5e−14 per rank, 1.5e−13 on sink mass and 2e−13 on last
change allow the accumulated binary64 rounding of these short
products on probability-scale data. Use absolute errors since
individual ranks can vanish. Check total mass within 2e−15
after normalization, including the 13-term ordinary sum.

Also exercise both sides of the measured tolerance boundary,
a periodic example at d = 1, early convergence, copies, invalid
graphs at zero iterations, nonfinite parameters, a 16,384-way
hub and all sinks. The [external replay](horizon.md#d64)
uses exact dyadic states to compare every output coordinate.
