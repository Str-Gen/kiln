# E193–E196 · Joint marker estimates

[API](../quantile-markers.md) · [Reference cases](../references.md#boostaccumulators-joint-markers) · [Driver](../../benchmarks/quantile_markers.mojo)

## Position and height invariants

During startup insert the new height after its equals. Before it,
the old cumulative ranks are unchanged. After it, each predecessor's
cumulative rank increases by the incoming mass. The last rank always
equals the total. Check rank separation in scratch space across every
column before moving heights.

After startup a new minimum replaces the first marker. Every marker
strictly above the new observation gains its weight, with the final
marker tracking the total. A weighted target at fraction f is
`first + f (total − first)`. Unweighted targets start at
`1 + f (m − 1)` and advance by f. A regular CDF starts from the
exact integer positions. The two recurrences can round differently.

Correct interior markers from left to right. A move requires at least
one unit of target error and room between neighbors. Accept a parabolic
prediction strictly between adjacent heights. Otherwise use linear
interpolation toward the neighbor, scaling before subtraction if two
extreme values would overflow. Adjacent markers cannot cross.
Fractional ranks need a second check that a unit step remains strictly
inside the interval after rounding.

## Independent checks

The direct comparison tested 64 streams of 1,024 rows. Thresholds were
5 × 10⁻¹² times max(1, |reference|) for heights and 10⁻¹⁴ absolute
for ordinates. All 2,396,928 reported values agreed exactly.

| Quantity | Values |
|---|---:|
| Weighted 75th percentile | 65,280 |
| Five joint quantiles | 323,840 |
| Five weighted joint quantiles | 323,840 |
| CDF boundary heights | 841,984 |
| CDF cumulative fractions | 841,984 |

Native checks include independent sorted weighted ranks on a fixed
10,001-row fixture, every prefix against the single-probability
estimator, simultaneous scalar columns, tied observations and
transactional errors. A fractional increment can round the total
back to the upper limit. Comparing the smaller operand with the room
left by the larger detects that case in either order. The compiler
rejected an unsupported width, a wrong row width and an immutable
update. The standard library provides primitive arithmetic, sorting
and SIMD operations. No matching streaming marker API was found.

## CPU measurements

Medians in microseconds per **eight streams**, each with 4,099 rows.
The driver includes construction, updates and extraction. Width one
runs eight separate streams. All eight columns use the same weights
and translated samples. Timings on an AMD Threadripper PRO 9955WX
used CPU 3, three runs and seven timed batches per run after two
warmups. The [driver](../../benchmarks/quantile_markers.mojo) and
Boost were built with contraction off. All 3,780 checksums matched
across five lengths, four workloads, the reference and both builds.

| Operation | Boost | Width 1 | Width 2 | Width 4 | Width 8 | Initial width 8 |
|---|---:|---:|---:|---:|---:|---:|
| Five quantiles | 676 | 1,113 | 445 | 232 | 128 | 171 |
| Weighted 75th percentile | 316 | 805 | 293 | 150 | 89 | 91 |
| Five weighted quantiles | 869 | 1,357 | 594 | 318 | 201 | 186 |
| Twelve CDF cells | 688 | 1,149 | 447 | 238 | 132 | 183 |

Integral positions stay distinct through 2⁵³. Updating them directly
removed a scratch pass and two masks. Keep the extra checks for
fractional ranks. The weighted joint case at width eight slowed on
this fixture. Boost led the scalar cases. Divergent columns and other
rank distributions can change the result.
