# E197–E200 · Histograms and tails

[API](../streaming-tails.md) · [Panel](../references.md#boostaccumulators-density-and-tails) · [Driver](../../benchmarks/streaming_tails.mojo)

## Calibration and retention

Prepare and check every label before publishing the new grid. Replay
the cached rows, release them and add the last calibration row. Each
finite positive weight increases the total once. Each column gains
that weight in exactly one bin. Start with a scaled index estimate,
handle the outer bins explicitly and check the candidate against the
rounded labels. If that check fails, binary search returns the final
label at or below the sample, with index zero for an underflow.
This also covers spacings whose reciprocal would overflow.

A max heap of the retained lower tail exposes the least extreme key at
the root. A smaller incoming key displaces that candidate. By induction
the heap always contains the smallest min(k,n) keys. Negating the input
gives the upper case. Sorting a copy preserves future updates and
gives direct order statistics. An overflowing sum is recomputed in
units of the largest included magnitude.

## Reference differences

The 2,048-stream panel produced 184,264 directly comparable bin fields,
quantiles and whole-order means. All agreed exactly. Independent checks
used sorted samples, exact dyadic weights, a count of the satisfied
bin thresholds and rational arithmetic on each rounded rank. The
largest normalized difference for mean checks was below 2.3 × 10⁻¹⁶.
The tolerance was 4 × 10⁻¹³ times max(1, |reference|).

Two specific conventions differ from the pinned implementation.

- Boost tests `rank < size` for a quantile and `rank <= size` for a
  whole-order mean. It returned NaN at the final retained rank in
  4,096 quantile calls. Kiln returned the stored value in every case.
- Let q be the included tail fraction, j the rounded-up rank, v the
  cutoff and A the whole-order mean. The Boost coherent extractor
  computes A + (v/j) q on the left and A + (v/j)(q − j/n) on the
  right. The conditional expression places the subtraction only in
  the right branch. Its comment describes the subtraction for both
  branches. Kiln integrates the empirical tail for exactly nq units
  of mass. It differs from the extractor beyond tolerance in 8,191
  lower and 7,017 upper cases out of 8,192 comparable calls per side.
  The independent sorted model checks all 20,480 fractional means.

Tests also cover both extreme directions on every prefix, constant
samples, boundary neighbors, subnormals, calibration retry, weighted
scaling, column independence, cancellation and reset. Standard sorting
supports the snapshot and the independent prefix check. There is no
equivalent adaptive grid or bounded two-rule tail estimator in the
inspected standard library. The compiler rejects unsupported widths,
a mismatched update and attempting to update a frozen snapshot.

## Timing

Median microseconds on AMD Threadripper PRO 9955WX CPU 3, 4,099
observations. Each histogram workload processes eight translated
streams, with 13 calibration observations and 32 regular bins.
Each tail workload processes one stream with capacity 514, then
queries the 1/16 extreme quantile and whole-order mean. Measurements
include initialization and result disposal. Three runs, two warmup
and seven timed batches each. All 2,520 checksums agreed over five
lengths. Contraction was disabled.

| Operation | Boost | Width 1 | Width 2 | Width 4 | Width 8 | Initial width 8 |
|---|---:|---:|---:|---:|---:|---:|
| Probability mass | 73.89 | 294.62 | 161.45 | 102.20 | 65.78 | 183.03 |
| Weighted mass | 78.99 | 289.19 | 158.83 | 99.95 | 66.03 | 183.40 |
| Lower tail | 22.38 | 16.54 | — | — | — | — |
| Upper tail | 38.45 | 17.67 | — | — | — | — |

The direct estimate replaced five or six binary decisions per column
on ordinary inputs. Boost led the scalar histograms. Its tail times
had median absolute deviations of 7.11 and 11.46 microseconds.
Do not infer a general speed advantage from that comparison.
