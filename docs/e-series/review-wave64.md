# E253–E256 · Sampling from existing laws

[Draws and exact phase cuts](../law-sampling.md) · [Reference panels](../references.md#boostrandom-draws-from-existing-laws) · [Driver](../../benchmarks/law_sampling.mojo)

The four samplers share the existing `RandomSampler` interface and
its ordered span writes. The Laplace and Cauchy transforms also
share the open-coordinate batch implementation. Lognormal draws
can expose both Box–Muller outputs without retaining stream state.
The hyperexponential table stores upward-rounded exact boundaries.
This preserves original indices and handles probability totals
that would overflow a floating sum.

Both Linux hosts ran the four source runners (25 cases) and
examples. Both packages passed all eight clients. The frozen AMD
suite passed 3,152 cases, three standalone runners and 722 examples.
All eight new clients also ran on
AMD under AddressSanitizer and generic x86-64, and compiled to
AArch64 Linux objects. Arm execution remains unverified. Separate
probes reject width 16 for all three batched transforms. Independent
tests check stream advancement, overflow and prefix preservation,
logarithmic parameters, signed magnitudes, rational boundaries,
survival probabilities and empirical quantiles.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
substituting `benchmarks/law_sampling.mojo` and the Boost.Random
and Math adapters described above. Use CPU 3 on idle hosts and
three processes per driver, with two warmup and seven measured
batches per process. Report elapsed time per iteration. Sizes n
are 7, 33, 257 and 4,099, with max(4,⌊32768/n⌋) iterations. The
first three laws use the reference panel parameters.

* For draws reseed MT19937 with 20261230 before each timed batch.
  Fill n values in a preallocated buffer at offset one, keep the
  results and count finite outputs. Check sentinels. Boost fills
  the same buffer shape with repeated scalar calls. Only the law
  and number of draws are shared across different stream mappings.
* For mappings skip the first input element. Fill n new outputs,
  keep and release the list. Consume the sum of the middle and
  last elements rounded to 1/1024. Use ((37i mod n)+1/2)/n for
  both Boost.Math quantiles and Kiln inverses. For lognormal
  use ((37i mod 257)−128)/16 as the standard normal, with the
  exponential from Boost.Random's transform. Compare all Kiln lanes
  to scalar before timing, with a 2×10⁻¹⁴ normalized budget.
* For k = 1, 3, 17, 257 and 4,097 input phases use weights
  (17i+1) mod 11 and rates (1+(i mod 7))/2. Time setup and
  destruction separately for max(2,⌊8192/k⌋) iterations, consuming
  k. Draw 257 values per iteration on a prepared sampler. Also time
  16,384 individual mappings using ((37i mod 16384)+1/2)/16384 and
  (i+1/2)/16384. The comparison adapter finds the first strict
  integer prefix with upper_bound and uses Boost.Math's exponential
  quantile. Round the kept wait to 1/1024 for the checksum.

All 4,788 measured batches agreed on the corresponding checksums.
The separate reference panels test numerical and statistical
accuracy. The finite counts alone do not measure distribution quality.

## Results

Median ns and median absolute deviations in parentheses at n = 257
and k = 257. Draw and transform rows cover the entire batch.
Construction and conditional rows report single operations.

| Work | AMD Kiln | AMD reference | Intel Kiln | Intel reference |
|---|---:|---:|---:|---:|
| Laplace draws | 2,590 (4.4) | 820 (0.7) | 3,321 (9.1) | 830 (25.5) |
| Cauchy draws | 8,780 (4.4) | 3,105 (24.4) | 7,005 (6.4) | 3,578 (44.7) |
| Lognormal draws | 8,846 (6.9) | 1,391 (3.2) | 8,383 (11.0) | 1,398 (10.7) |
| Mixture draws | 10,622 (8.0) | 2,274 (20.9) | 30,082 (214) | 2,658 (69.4) |
| Construct mixture | 2,309 (1.0) | 1,626 (1.9) | 3,578 (12.6) | 961 (5.4) |
| Conditional wait | 16.10 (0.01) | 20.96 (0.08) | 40.44 (0.45) | 15.03 (0.34) |
| Laplace map, width 8 | 490 (0.2) | 855 (2.7) | 771 (2.5) | 747 (5.8) |
| Cauchy map, width 8 | 966 (0.7) | 1,891 (2.4) | 934 (7.4) | 1,464 (11.4) |
| Lognormal map, width 8 | 385 (0.6) | 617 (1.9) | 587 (8.5) | 605 (9.2) |

Boost.Random had lower draw medians for all four laws here. Kiln
uses ordered engine requests, error checks and binary search for
mixtures. Vectorization applies to deterministic coordinates where
speculation cannot advance an engine past the first failure.

Direct scalar iteration reduced the width-one medians for Laplace,
Cauchy and lognormal maps from 5,592, 7,965 and 6,035 ns to 1,850,
6,831 and 1,783 ns on AMD. On Intel the corresponding changes
were 3,021, 4,625 and 3,343 ns to 1,302, 4,514 and 1,105 ns.
Individual Intel batches were noisy. At n = 7 the Laplace width-one
and width-eight medians were 72 and 40 ns on AMD, 50 and 80 ns on
Intel. At n = 4,099 width eight reduced all three map medians on
both hosts. Keep width one as the portable default.

The Mojo driver built in 2.29 s and 4.01 s with 105,669 and
115,144 text bytes on AMD and Intel respectively. Peak timed RSS
was 11,776 and 19,384 KiB. In a separate Intel GDB trace of
`KGEN_CompilerRT_AlignedAlloc`, construct 17 phases with weights
and rates (i+1)/32. The compact path requested one 408-byte buffer.
Replacing the first weight and rate with 10⁻³⁰⁰ used 219 allocations
totaling 19,000 bytes including temporary big integers. Each batch
transform at width four used one 136-byte buffer. The four samplers
each filled a 17-element array without a buffer allocation.
