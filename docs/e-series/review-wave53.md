# E209–E212 · Stable transforms

[API](../log-transforms.md) · [Panel](../references.md#boostmath-stable-transforms) · [Driver](../../benchmarks/log_transforms.mojo)

## Evaluation

With z = exp(−|x|), use z/(1+z) for negative inputs and 1/(1+z)
otherwise. The derivative z/(1+z)² retains the positive tail. Split
very negative exponential arguments before squaring to avoid early
underflow. Logit below 1/4 uses log(p/(1−p)), scaling subnormals by
2⁵⁴ before taking logs. There the omitted subtraction from one rounds
to one. Otherwise use log1p((2p−1)/(1−p)). The subtraction 2p−1 is
exact in this interval. The standard library supplies exp, log and
log1p. The inspected pin has no direct equivalents of these four
operations in the standard modules.

For finite a and b, remove the larger argument and add
log1p(exp(−|a−b|)). For a reduction, remove exactly one maximal term
and compensate the residual sum in lanes. That term contributes the
one in log1p. Scaling by 2⁵¹² before combining the small terms
preserves the tail when the sum of many individually unrepresentable
terms is representable. One native case combines zero with 4,096
copies of −748, giving about 5.73 × 10⁻³²².

## Checks

All 721,208 finite comparisons against Boost agreed. All 958,880
independent checks against 85-digit decimal arithmetic agreed,
including the derivative computed as exp(x)/(1+exp(x))².
The greatest normalized difference across both sets was below
4.44 × 10⁻¹⁶. The limit was 5 × 10⁻¹⁴ relative for nonzero
sigmoids, slopes and logits, with a one-subnormal floor, and
5 × 10⁻¹⁴ times max(1, |reference|) for sums. Compile probes
rejected invalid widths for all four operations.

The pinned headers give different results at several boundaries.

| Input | Boost | Kiln |
|---|---|---|
| Sigmoid at −720 | 0 | 2.03223 × 10⁻³¹³ |
| Logit at the smallest positive binary64 value | Exception | About −744.44007 |
| Log-space addition of −∞ and 1 in either order | −∞ | 1 |
| Reduction of two negative infinities | NaN | −∞ |

The direct pair header returns either nonfinite argument early.
The reduction subtracts one negative infinity from another. Kiln
uses the logarithm of a zero contribution in both cases. The
reference reduction assumes nonempty input, so the empty case has
a separate native test.

## Timing

Median microseconds over 4,099 inputs, CPU 3 on AMD Threadripper PRO
9955WX, contraction disabled. Three runs with two warmups and seven
timed batches each. All 3,780 checksums agreed over five lengths and
both builds. Elementwise measurements include result allocation.

| Operation | Boost | Width 1 | Width 2 | Width 4 | Width 8 |
|---|---:|---:|---:|---:|---:|
| Sigmoid | 9.87 | 28.86 | 7.60 | 3.79 | 2.00 |
| Logit | 22.13 | 42.02 | 21.49 | 12.59 | 7.06 |
| Pair sum | 29.95 | 91.26 | 35.89 | 18.12 | 9.28 |
| Reduction | 10.98 | 29.44 | 12.31 | 6.34 | 3.33 |

The initial logit used two log1p calls around one half. Rewriting
the ratio reduced width-eight time from 11.35 to 7.06 microseconds.
Boost led each width-one comparison in this panel.
