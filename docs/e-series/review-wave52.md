# E205–E208 · Signal measurements

[API](../signal-metrics.md) · [Panel](../references.md#boostmath-signal-sparsity-and-quality) · [Driver](../../benchmarks/signal_metrics.mojo)

## Derivation

Sort magnitudes using the standard library. The gap before position i
separates i(n−i) unordered pairs. Summing these nonnegative terms
avoids cancellation near uniformity. Normalize gaps and magnitudes
by the same peak. The Hoyer ratio cancels that scale as well.

The existing centered oracle calculation supports one span pair.
The streaming version uses the parallel variance identity on the
clean column and sums squared residuals separately with compensation.
A common offset leaves both quantities unchanged.

For positive component powers S and N and component kurtoses a and b,
the fourth moment is aS² + 6SN + bN². Divide by N², put r = S/N
and let k be the total kurtosis. Solve

    (k − a)r² + 2(k − 3)r + (k − b) = 0

Treat a vanished quadratic coefficient separately. Normalize the
coefficients and compute one root with the sign that avoids
cancellation. Recover the other from the product of the roots.
This computes r directly without subtracting nearly equal powers.
The centered second and fourth moments share a scaled pass.

## Checks and boundaries

The 4,096 cases gave 114,688 comparisons with Boost over four
widths. The largest error divided by max(1, |reference|) was below
1.06 × 10⁻¹⁴. The independent model used direct pair differences,
integer sums of centered powers with the common denominator retained,
and the default signal fraction √((3−k)/2). All 122,880 independent
comparisons were within 1.77 × 10⁻¹⁵. Both limits were 2 × 10⁻¹⁰.
All four invalid-width probes failed at compile time as expected.

Boost sorts Gini input in place. Kiln sorts a magnitude copy.
Zero power for Hoyer and zero over zero for the oracle are typed
errors. Boost returns infinity for the blind estimator on constant
signals and can return NaN when no mixture fits. Kiln reports either
case explicitly. Native tests cover zero, one and two admissible
roots, lost variation, extreme scales, rollback and every split of
a translated pair. The two-root example has equal component kurtoses
of one and total kurtosis 41/25. The selected ratio is four.

## Measurement

Median microseconds over 4,099 samples, CPU 3 on AMD Threadripper PRO
9955WX, contraction disabled. Each of three runs used two warmups
and seven timed batches. All 3,780 checksums agreed over five lengths
and both builds. The Gini times include copying. The streaming oracle
constructs a fresh summary, consumes one block and reads its ratio.

| Workload | Boost | Width 1 | Width 2 | Width 4 | Width 8 |
|---|---:|---:|---:|---:|---:|
| Absolute Gini | 17.08 | 23.88 | 16.15 | 13.69 | 14.16 |
| Hoyer | 1.54 | 8.98 | 3.73 | 1.89 | 0.99 |
| Centered oracle | 3.11 | 14.17 | 5.46 | 3.00 | 1.67 |
| M2M4 | 14.43 | 13.25 | 6.61 | 3.38 | 1.76 |

Fusing Gini's validation, peak and magnitude copy changed scalar time
from 26.41 to 23.88 microseconds here. Width eight went from 12.47
to 14.16. Scalar median absolute deviations exceeded two microseconds
for both builds. Input distribution, ordering and width matter.
