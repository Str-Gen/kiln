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

## C115 · Short-time energy and zero-crossing rate

`short_time_features(x, width, hop)` borrows a finite signal and
returns owned frames beginning at 0, hop, 2 hop, … strictly before
the end. Width and hop must be positive. Empty input yields no
frames. Clip each remaining short frame at the end by default.
With `include_partial=False` stop at the first incomplete frame.
Validate the full signal even for nonoverlapping frames with gaps.

Each `SignalFrame` stores its start, actual length, sum of squares,
crossing count and rate. Within that frame ignore signed zeros and
count sign changes between successive nonzero samples. A zero
plateau between opposite signs counts once. Leading and trailing
zeros add no crossings. Divide by the number of adjacent sample
pairs in the original frame including zeros, returning zero for a
singleton. No frame inherits a sign from an earlier frame.

### Work and numeric range

With n samples, put b=n−1 for partial frames or b=n−width
otherwise. The count is zero for negative b, else 1+⌊b/hop⌋.
Reject byte-count overflow before allocation. Start k·hop is at
most b, and taking the lesser of width and remaining length before
adding it avoids signed overflow even with Int.max arguments.

Each frame starts with no previous sign. Remembering only the
last nonzero sign counts a transition once, regardless of plateau
length. For energy reuse Kiln's exact binary64 product accumulator.
Each nonzero square adds three digits in radix 2⁶⁰ at most.
A bin accumulates less than 2¹²³ before carries for fewer than
2⁶³ samples. The 72 signed 128-bit bins cover 4,320 bits, enough
for a square of at most 4,196 bits in units of 2⁻²¹⁴⁸ plus
the count exponent. Round the sum once to nearest, ties to even.
Return zero for sufficiently small energy. Reject an infinite
rounded result without publishing earlier frames.

Worst-case time is O(1+n+s) for s sample visits. At hop one,
s can be quadratic when width grows with n. Each frame has a
40-byte payload on x86-64. The working accumulator takes
1,152 bytes independent of width, plus scalar temporaries.

Enumerate every length-six ternary word (729), five widths,
three hops and both tail conventions. The oracle searches
backwards past zeros and sums small exact integer squares.
Check signed zero, empty and skipped samples, overflow and
four squares that individually round to zero but add to one
minimum subnormal.

One failing trial exposed an oracle problem. On this pinned x86-64
build `ldexp(Float64(1),-1074)` returned −1.59667 × 10²⁹³.
The scalar stdlib path assembles an exponent field directly and
cannot construct this subnormal that way. Check the expected
minimum subnormal by its UInt64 encoding 1. The input 2⁻⁵³⁸
has a normal exponent.

On Intel [the external energy checks](references.md#c115--short-time-signal-features)
covered 11,064 frames. The largest absolute difference was
1.78 × 10⁻¹⁵, and the largest scaled difference was below
2.22 × 10⁻¹⁶. All C114 checksums repeated. Columns below
show width/hop with clipped tails in ns per complete call (MAD).
With n=65,539 the dense schedule returns 65,539 frames
(2,621,560 bytes) and visits 4,192,480 samples.

| n | 16/16 | 64/16 | 64/1 |
|---:|---:|---:|---:|
| 1 | 111 (0.39) | 111 (0.095) | 111 (0.06) |
| 31 | 379 (0.065) | 475 (0.28) | 5.61e+03 (1.9) |
| 257 | 3.04e+03 (2.6) | 7.29e+03 (1.1) | 2.47e+05 (34) |
| 4097 | 1.04e+05 (1.2e+02) | 2.75e+05 (1.2e+02) | 1.98e+06 (1e+04) |
| 65539 | 1.67e+06 (1.2e+03) | 4.41e+06 (1.7e+03) | 7.01e+07 (1.7e+04) |

## C116 · Rational-rate conversion

`RationalResampler(bank, down, history)` uses L=len(bank)>0
interpolation phases and positive decimation step M=down.
Phase p contains h[p], h[p+L], … in that order. Rows can have
different lengths or be empty. The history contains exactly
max(0,longest row−1) earlier input samples, oldest first.
All values and rows are copied. The caller supplies both filter
design and gain. Preserve L and M as given, even with common factors.

The first output time is zero. Insert L−1 zeros after each input,
convolve causally with h, and retain every Mth value strictly before
the end of the expanded stream. No tail or implicit gain is added.
`feed` returns the next owned output chunk. `until_next()` gives
the high-rate offset of its next output from the following chunk
start. `history()` copies the delayed samples. `reset` validates
and replaces the history and returns the offset to zero. Empty
input leaves the state unchanged. Failures expose no partial
outputs and preserve history and offset.

### Invariant and bounds

At chunk entry δ in [0,M) is the time to the next retained
sample. Visit t=δ,δ+M,… below nL. Write t=qL+p with 0≤p<L.
Only taps p+jL can see nonzero data after zero insertion, and
they multiply input q−j. This is exactly C113 with phase p.
After the final increment t is the first retained time at or
after nL. Store δ′=t−nL and the newest d input samples for
d=max(0,longest row−1). The same formula holds with zero outputs,
so the result is independent of chunk boundaries.

Use signed 128-bit offsets. For 64-bit positive lengths nL is
below 2¹²⁶ and the last increment adds at most 2⁶³−1. When
δ<nL the output length is 1+⌊(nL−1−δ)/M⌋. Reject an output
whose byte count exceeds Int.max before allocating. Conversion
to Int indices only occurs for q<n, p<L and the next δ′<M.
Keep inputs borrowed until all arithmetic succeeds, then update
the ring and offset together. Arithmetic uses C113 tap order.

Construction and independent copy take O(L+T) work and retained
storage for T coefficients, d prior samples and L row headers.
Reset and history copy cost O(1+d). Feed takes O(1+n+k+J) time
for k outputs and J taps across selected rows, at most k(d+1).
Extra working space is constant beyond 8k output bytes. No
expanded signal is stored.

Check every split and singleton replay for L=1…5, M=1…7,
lengths 0…8 and six tap counts from 0 to 16. The independent
model inserts zeros, scatters the full kernel and then decimates.
Compare every value exactly on small dyadic impulses and signed
signals. Exercise ragged rows, copied state, empty chunks, Int.max
decimation, mutation of sources and rollback on a late overflow.

The 9,450 native split cases passed on Intel. A separate
[GIL convolution check](references.md#c116--rational-resampling)
matched all 74,484 selected samples exactly across 3,150
configurations. Streaming state and arbitrary phase banks remain
outside the Boost check. The new comparison is pending on AMD.

Each of the four batch schedules gave the same
timing checksum in every group, and C115 checksums repeated.
Singleton calls cost more than all three larger schedules at
each size. At n=65,539 and 5/2 the 31-sample schedule was the
fastest measured. That rate produces 163,848 outputs. The
whole-input measurement holds two complete output buffers
during concatenation (2,621,568 bytes). Columns are input
batch lengths in samples, with timings for a complete conversion.

| L/M | n | 1 | 31 | 1024 | Whole |
|---|---:|---:|---:|---:|---:|
| 2/3 | 257 | 1.54e+04 (53) | 4.59e+03 (12) | 3.82e+03 (3.8) | 3.82e+03 (5.9) |
| 5/2 | 257 | 2.36e+04 (32) | 9.5e+03 (2.6e+02) | 9.42e+03 (45) | 9.33e+03 (70) |
| 4/6 | 257 | 1.33e+04 (45) | 3.25e+03 (3.7) | 2.65e+03 (21) | 2.64e+03 (9.6) |
| 2/3 | 4097 | 2.45e+05 (1.9e+03) | 7.14e+04 (55) | 5.9e+04 (2.1e+02) | 5.88e+04 (87) |
| 5/2 | 4097 | 3.79e+05 (3.8e+03) | 1.46e+05 (3.9e+02) | 1.68e+05 (1.1e+03) | 1.69e+05 (7.7e+02) |
| 4/6 | 4097 | 2.12e+05 (1.1e+03) | 5.11e+04 (1.2e+02) | 4.07e+04 (17) | 4.04e+04 (94) |
| 2/3 | 65539 | 3.91e+06 (7.8e+03) | 1.14e+06 (8.8e+02) | 9.44e+05 (5.8e+02) | 9.96e+05 (5.6e+03) |
| 5/2 | 65539 | 6.01e+06 (1.9e+04) | 2.42e+06 (7.4e+04) | 2.71e+06 (8.4e+03) | 2.82e+06 (9.6e+03) |
| 4/6 | 65539 | 3.37e+06 (4.3e+04) | 8.02e+05 (1.5e+03) | 6.53e+05 (2.1e+03) | 6.89e+05 (3.4e+02) |

Wave 29 passed 744 TestSuite cases and three custom runners on
Intel. The reimaged AMD host remains unverified.

## Streaming checks across all four operations

Run a separate program against the final package on Intel, first
with the [standard client flags](horizon.md#verification-method)
and then with AddressSanitizer. Use 4,099 integer samples,
zero when i mod 337 < 97 and ((i²+17i+5) mod 31)−15 otherwise.
Filter with taps [−1,2,−1,3]. For L/M = 1/1, 2/3, 5/2, 4/6,
17/11 and 7/31, use a second impulse response with coefficients
((5j+2) mod 11)−5 for 0 ≤ j < 4L+2. Both histories start at zero.

For the model, evaluate the first filter using the four
integer coefficients, materialize all L slots per sample, convolve
the zero-inserted sequence directly and keep times divisible
by M. For the streaming pipeline, split the second response into
phases. Multiply the input by 2⁻⁴⁵⁰, 1 or 2⁴⁵⁰ and cycle chunk
lengths 1, 0, 2, 31, 5, 64, 3, 511. Check every output, both
histories and the next sampling offset after each chunk.

For width 47 and hop 13, sum integer squares and recover each
sign change by searching backward past zeros within the frame.
Include clipped frames. Each unscaled filtered value is bounded
by 105 and each converted value by 6 × 5 × 105. The integers
and their frame sums of squares remain exactly representable
after scaling by the respective powers of two.

Start a 47-sample template at the first nonzero converted value
at or after the midpoint. Check raw correlation. Add 2⁵⁰ times
the scale to all values and check centered correlation. Use
unscaled integer sums, squares and cross products up to the
last square root and division. In addition, when 47 consecutive
samples from the midpoint are zero, use them as a second
template and require zero scores in both modes. This catches
the case where self-correlation has a zero denominator.

Both runs matched over 1,008 chunks, 81,222 converted values and
6,261 frames. The main templates covered 160,788 lags, including
25,998 with a zero denominator. The largest absolute difference
was below 2.23×10⁻¹⁶, within 10⁻¹³ for these short windows with
separate scaling, centering and rounding of the final scores.
