# Triangle sampler (replacement for categorical overlap)

AliasSampler already ships exact integer weighted draws by column/ticket;
replace E029 with distinct Boost.Random triangle_distribution (audit roadmap
entry). TriangleSampler(a,mode,c) finite a<=mode<=c and a<c; finite positive
width required to avoid overflow. Compute mode fraction without squaring
width, use inverse-CDF normalized interval then stable interpolation; allow
endpoint modes. `sample(mut engine)` uses random_bits[53] * 2^-53 (half-open)
and no global state, expected bounded draws conditional on uniform source.
Expose `from_unit(u)` deterministic closed interval [0,1] with checked finite
u and exact endpoints. O(1) operations/scratch excluding source draws.
Tests analytic quantile/CDF reconstruction, degenerate endpoint modes,
invalid nonfinite/order/width, finite-extrema probes, custom engine and
MT19937 deterministic repeats. Compare Boost using matched scripted unit
variates (custom integer engine 53-bit), analytic fixed seed frequency bins
with declared acceptance thresholds; no equal-stream expectation when
Boost uniform_01 draws use different word extraction.

Native `from_unit` is the monotone inverse CDF. For u below the mode mass
p=(mode-a)/(c-a), use a+(mode-a)*sqrt(u/p). Above p, let r=(1-u)/
((c-mode)/(c-a)). The upper branch is c-(c-mode)*sqrt(r); when r>=1/4,
rationalize the cancellation near the mode as mode+(c-a)*(u-p)/(1+sqrt(r)).
This is the same inverse in exact arithmetic, avoiding loss when a falling
endpoint mode has a huge width and tiny probability. The native suite includes
u=1e-300 and width=1e300, where the direct subtraction lost the 0.5 result.
Handle u=0,1 and p explicitly, clamp rounded outputs within the corresponding
side. Require finite positive width. `sample` consumes `random_bits[53]`
and scales by 2^-53, yielding finite u in [0,1), independently owned
source state. Expected O(1) source calls for fixed-width word engines,
conditional on independent uniform source, O(1) transformation and state.
No equivalent pinned stdlib triangular sampler was identified.

Reference: [Boost.Random triangle_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/triangle_distribution.hpp),
revision and license as recorded in [E017](lcg.md). Use a=-2, c=2, modes
-2,-1,0,1,2. Script 1024 unit words i*2^43 in the 53-bit source. Boost's
upper branch traverses its upper interval in descending order; apply
reflection u_ref=1+p-u for u>p, identical u otherwise, to match the native
inverse-CDF semantics. Original unreflected traces retained in ignored
evidence. Pointwise tolerance fixed before execution 1e-12+1e-12*abs(ref).
All 5120 Mac deterministic points passed, max absolute error 5.55e-16.
For each mode separately sample 65536 draws from MT19937 seed 20261223,
8 half-unit bins, criterion each count within 650 of the analytic CDF mass
and pairwise difference <=900. All 40 records passed, maximum analytic
count errors 135.67 native, 166 Boost. Native/Boost combined trace hashes
`7f751705a9707eb2c09fe88a7b79c257b51d727937eb338f62d1e639a742bca4` and
`50e92625fe4a950c9ef0a31d4007742e86b16a43d4bf151cb0182791cda5f894`.
Custom fixed-unit source, seeded repeat, invalid input and endpoint cancellation
native tests and packaged consumer passed.

`benchmarks/triangle_sampler.mojo` uses a local wrapping LCG (a=
6364136223846793005,c=1442695040888963407) high 53 bits, seed20261223,
65536 outputs per sample, consumed sum, same five modes, construction
excluded, one thread, two warmups and seven samples. The ordinary Boost
and native samplers transform the same raw source words in distinct upper
branch order. Compare consumed mean to analytic (a+mode+c)/3 within 0.04
and pairwise difference <=0.08, fixed before corrected run. All 35 passed.
Same Mac M2 Pro compiler and flags as E017. Native stable baseline medians
12.76,13.18,13.09,7.17,2.90 ns, matching Boost 5.18,6.82,8.80,4.57,2.10 ns.
Precomputed widths and bypassed unit validation in sampling experiment
8.90,15.01,14.43,7.98,2.78 ns, same native trace and criteria passed.
Retain smaller stable baseline due inconsistent timing benefit. Original
and alternative sources and raw panels retained. AMD verification pending.
