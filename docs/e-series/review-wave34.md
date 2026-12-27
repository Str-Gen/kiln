# E133–E136 · Count sampling

[API](../count-sampling.md) · [Reference procedure](../references.md#count-sampler-panels) · [Driver](../../benchmarks/count_sampling.mojo)

## Generation

The pinned standard library supplies uniform and normal streams.
A native test wraps its Philox `Random.step()` as a word source
and compares 4,096 geometric draws with manual assembly of the
same 26 and 27 low bits and a direct `std.math` inverse. Other
native checks use exact dyadic cells, a five-coin enumeration,
binomial reflection, geometric sums, Poisson mass recurrence,
invalid parameters, shifted spans, overflow and repeating words
that always fail the acceptance test.

Reflect the binomial into p ≤ 1/2. For mode below 11 and Poisson
rate below 10, form the probability of zero and advance the mass
by adjacent ratios. At uniforms above 0.999999, accumulate the
upper tail in reverse to preserve the last cells. At mean below
11 the probability beyond 95 is bounded by (11e/96)⁹⁶ < 10⁻⁴⁸.
That is below the grid spacing. For larger means, share the
geometry of Hörmann's BTRD and PTRD rejection methods. The central
rectangle uses one uniform. Remaining proposals use two. Check
the support before conversion to `Int`, handle zero denominator
proposals and compare to the probability in log space where
a direct recurrence is unsuitable.

Geometric generation counts leading one bits for p = 1/2.
At other p it uses the exact complement of a 53-bit unit and
the precomputed log failure probability. The negative binomial
sum and mixture paths target the same law. Conditioning on a gamma
rate of shape r and scale (1−p)/p gives the negative binomial
mass after integrating the Poisson law. The mixture uses a
Marsaglia–Tsang cube proposal and the existing midpoint
Box–Muller pair. Its normal magnitude is below 9. At r ≥ 9 the
rate multiplier relative to its mean is below 16, keeping the
conditional Poisson rate in range when the mean is at most 2³⁶.
The stream is scalar so rejection advances one draw at a time.

## Accuracy and replay

For each of 39 parameter sets, sample 131,072 values in each
library. Check mean and second moment about the known mean. At
seven integer thresholds around the mean check both mass and CDF.
The predeclared count tolerance was 7√(Nq(1−q)) + 5. The mean
tolerance was 7√(variance/N) and the second moment tolerance
was 9 variance √((excess kurtosis + 2)/N), each with an additive
10⁻¹⁰ times the larger of one and the absolute target moment.
Both libraries passed. The largest observed fraction of any
tolerance was 0.499. The focused tests use the same bounds at
32,768 draws per setting.

For 34 settings the shared methods agreed on all 4,456,448
outputs and the next 53-bit word. This includes three sums of
Boost geometric draws and a long-double comparison at 2⁴⁰.
All eight native Boost negative binomial streams were checked
statistically. The five large-shape mixtures use different
proposals and have no common word sequence.

At 2⁴⁰, adding an offset before taking its floor initially caused
18 one-count discrepancies with the long-double reference.
Split the mean at the integer boundary first. This fixed all 18.
Boost's double calculation made a different rejection decision
at zero-based draw 10,497. For candidate 1,099,512,124,546,
the log threshold was −1.031112784. Subtracting large terms
gave a bound of −1.031005859. A 113-bit log gamma calculation
gave −1.031161490320, so rejection was correct. Kiln centers
the log ratio and uses a series through degree eight for
relative displacements smaller than 2⁻⁸. The [test](../../tests/test_poisson_sampler.mojo)
preserves both distinguishing word inputs. The double reference
also passed the statistical tests.

## Measurements

One pinned Threadripper PRO 9955WX logical CPU, Mojo 1.3.0
(`421b1046`), release build with `--fp-mode contract=off`, and
g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Construct outside timing. Reset the engine before each sample.
Measure filling and summing a preallocated buffer, two warmups
and seven samples per process in three processes. Repeat
max(4,32768//n) times at n = 7, 257 and 4,099. All 1,890 checksums
were stable. The eight shared benchmark streams matched between
libraries. The table shows median ± MAD in ns for 4,099 draws.

| Sampler | Initial | Final | Boost |
|---|---:|---:|---:|
| Binomial 17, 0.125 | 52,652 ± 727 | 52,584 ± 445 | 66,874 ± 1,000 |
| Binomial 512, 0.375 | 88,524 ± 411 | 88,230 ± 332 | 80,297 ± 418 |
| Binomial 10⁶, 0.99 | 66,798 ± 509 | 66,807 ± 549 | 46,643 ± 564 |
| Negative binomial 4, 0.35 | 211,076 ± 140 | 150,881 ± 112 | 371,574 ± 375 |
| Negative binomial 128, 0.625 | 299,631 ± 280 | 329,545 ± 622 | 320,090 ± 282 |
| Geometric 0.125 | 53,066 ± 33 | 38,668 ± 54 | 20,910 ± 19 |
| Geometric 0.5 | 42,474 ± 50 | 12,539 ± 7 | 21,010 ± 20 |
| Poisson 4 | 92,475 ± 534 | 94,174 ± 345 | 86,046 ± 438 |
| Poisson 10 | 201,184 ± 621 | 188,009 ± 466 | 111,999 ± 478 |
| Poisson 10⁶ | 94,301 ± 225 | 98,763 ± 198 | 38,113 ± 638 |

The initial build used a general geometric transform and log
gamma at very small Poisson counts. The bit path benefits fair
trials. The series and additional range checks cost time in some
rejection workloads. The final executable text was 70,076 bytes.

## Integration

Eight focused tasks took 4.5 seconds on four workers. Eight package
clients took 4.4 seconds on five. Formatting left 1,376 files
unchanged. The package measured 5,365,587 bytes. The lock stayed
unchanged. Compilation rejected a missing engine policy, a
single-word range and an output span with the wrong element type.

All 798 tasks passed in 312.7 seconds with seven workers. The
400 test runners reported 1,969 passing cases and three successful
standalone runners. All 398 examples passed. Generic x86-64 passed
the 13 focused tests. The eight clients and benchmark compiled for
generic AArch64 without execution. Link checks covered 610 relative
links. Intel and Arm execution are pending.
