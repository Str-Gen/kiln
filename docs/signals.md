# Signal processing

[Source](../src/datastructures/signals.mojo) ·
[example](../examples/signals.mojo) ·
[tests](../tests/test_signals.mojo) ·
[driver](../benchmarks/signals.mojo)

Run `pixi run test-signals` and `pixi run example-signals`.
All samples, coefficients and initial histories are finite Float64
values. Use the [Horizon protocol](horizon.md#verification-method).

## C113 · Direct FIR filtering

`FIRFilter(taps, history)` owns m coefficients and the previous
max(m−1,0) samples, oldest first. Tap j multiplies the sample
j positions before the output time. Tap zero uses the current
sample. Empty taps produce one zero per sample. No implicit tail
is emitted. Feed explicit zeros to obtain it. Empty input produces
empty output without advancing state.

`feed` borrows the entire input, returns owned output and changes
the history only after all computations succeed. Reject nonfinite
inputs or nonfinite final sums. Underflow rounds normally.
`history()` copies the current delay line in chronological order.
`reset(history)` replaces it after validating the exact length and
all values. State copies are independent.

### Invariant, cost and failure

For output i evaluate hⱼxᵢ₋ⱼ in increasing j using fused
multiply-add. For j≤i read the current span. For j>i the age
j−i selects one of the d=max(0,m−1) preceding samples.
The oldest ring slot is also the next write position. Advancing
by n≤d samples leaves the last d−n old samples followed by the
new chunk. For n>d overwriting all d positions with the last d
new samples gives the same logical order. This proves independence
of the chunk boundaries by induction. Keep the ring unchanged
until the last output succeeds. A nonfinite partial sum cannot
become finite again under finite fused multiply-add.

Construction copies two spans in O(m+1) time, retaining 8(m+d)
bytes plus descriptors. State copy has the same bounds. History
copy takes O(d+1) time and 8d output bytes. Reset takes O(d+1)
time and O(1) scratch. A feed performs nm fused operations on
n samples, validates all samples and writes at most min(n,d)
history slots. It takes O(1+n(m+1)) work, 8n output bytes and
constant additional space. No contiguous prefix is materialized.
Cancellation and underflow can give large relative error for
almost zero outputs. Keep scalar order to preserve these semantics.

Use the pinned List and Span APIs for independent input storage
and splitting. The pinned stdlib supplies scalar FMA and square
root, with no matching stateful FIR interface identified.
Test all 2,310 splits at lengths 0…20 and tap counts 0…9 by
scattering each input into the outputs it affects. Check ring
order, impulse response, copies, singleton replay, invalid histories,
mutated sources and overflow after a successful prefix.
Small dyadics make every tested product and sum exact.

On Intel [GIL](references.md#c113--direct-fir-filtering) matched
all 99,840 outputs. Construction at 0, 3, 17 and 65 taps took
9.49 (0.0088), 95.4 (0.20), 107 (0.89) and 198 (12) ns
respectively. Whole feeds had lower medians in all 20 pairs.
The chunked driver pays for concatenation and a fresh list
per call, even when the input fits in one chunk. At n=65,539
the output alone holds 524,312 bytes. Timing tables in this
chapter give Intel median ns per operation (MAD) over seven
batches after two warmups.

| n | 3 whole | 3 chunked | 65 whole | 65 chunked |
|---:|---:|---:|---:|---:|
| 1 | 30.2 (0.033) | 47 (0.21) | 100 (0.052) | 117 (0.69) |
| 31 | 72 (0.1) | 93.4 (0.15) | 1.12e+03 (1.8) | 1.14e+03 (1.7) |
| 257 | 465 (5.9) | 635 (3.9) | 7.94e+03 (2.9) | 9.15e+03 (8) |
| 4097 | 6.95e+03 (15) | 9.54e+03 (26) | 1.24e+05 (8.2e+02) | 1.46e+05 (1.5e+02) |
| 65539 | 1.12e+05 (7.8e+02) | 1.52e+05 (6.7e+02) | 1.99e+06 (2.3e+03) | 2.31e+06 (2.4e+03) |

## C114 · Normalized cross-correlation

`normalized_cross_correlation(signal, pattern)` borrows finite
vectors and returns one owned cosine similarity per valid starting
offset in increasing order. Reject an empty pattern. A longer pattern
gives no results. With `centered=True` subtract the separate window
and pattern means before normalization. Either zero energy gives
score zero by default. `ZeroEnergy.reject` reports the first affected
lag by index, exposing no partial output. This includes constant
windows after centering. Use true zero, without a floor that would
discard small but resolvable signals.

### Scalar baseline and error

For each lag divide each vector by its own largest absolute value.
These positive scale factors cancel. For centering, subtract the
first sample before averaging. With like signs take the finite
difference before dividing, preserving tiny representable gaps
on a large DC offset. With opposite signs divide first to avoid
an overflowing subtraction. Use compensated sums for each mean,
energy and dot product. Scaled differences have magnitude at most
two and centered values at most four. The product of the two
energies fits easily even at the largest addressable length.
An all-zero vector or a constant centered vector has exactly zero
energy. Distinct finite binary64 values near a peak differ by at
least about 2⁻⁵³ of that peak. With disparate magnitudes the scaled
range is larger. Thus a nonconstant centered input retains a
resolvable variation. Very small terms relative to the peak can
still underflow. Clamp the final rounded ratio to [−1,1] by
Cauchy–Schwarz. Near orthogonality the error must be interpreted
in absolute terms.

For input lengths n,m and k=max(0,n−m+1), validation costs O(n+m),
pattern setup O(m) and each lag O(m). Allocate two reusable buffers
of 8m bytes each and 8k bytes of output when k>0. A longer pattern
only needs validation. No slices copy their samples.

Check all lags at n=0…33, m=1…12 against independent raw moments
with exactly representable sums before the last square root and
division. Allow absolute error 10⁻¹³ for these short, bounded
vectors and the additional mean and scale roundings. Test delayed
impulses, a flat pattern, a late zero window, invalid values and
scales 10⁻³¹⁰ and 10³⁰⁷. The 2⁵³ offset ramp exercises cancellation.

On Intel [the external checks](references.md#c114--normalized-cross-correlation)
covered 5,040 scores with maximum absolute error below
2.23 × 10⁻¹⁶. All C113 timing checksums repeated. At n=1
both patterns are longer than the input, so these rows measure
validation and empty output. At n=31 the longer template has
just one valid lag. Centering cost more in all nonempty cases.

| n | 3 raw | 3 centered | 31 raw | 31 centered |
|---:|---:|---:|---:|---:|
| 1 | 6.89 (0.01) | 6.89 (0) | 9.5 (0.0085) | 9.49 (0.0038) |
| 31 | 395 (0.59) | 586 (0.75) | 286 (0.18) | 341 (0.1) |
| 257 | 3.27e+03 (65) | 4.99e+03 (3.1) | 3.11e+04 (10) | 3.52e+04 (24) |
| 4097 | 4.75e+04 (77) | 7.43e+04 (1.6e+02) | 5.22e+05 (2.7e+02) | 6.29e+05 (7e+02) |
| 65539 | 7.6e+05 (1.3e+03) | 1.19e+06 (2.4e+03) | 1.86e+07 (5.9e+03) | 2.25e+07 (1.3e+03) |
