# E213–E216 · Elementary differences

[API](../elementary-differences.md) · [Panel](../references.md#boostmath-elementary-differences) · [Driver](../../benchmarks/elementary_differences.mojo)

## Evaluation

Power minus one uses `expm1(y log |x|)` when the product has
magnitude below one half and the power is nonnegative. Use `log1p`
near one. For an odd power of a negative base, negate the magnitude
before subtracting. A perturbed base near one uses the original
increment in `log1p`. Outside this interval, repair underflow with
a split exponential. The pinned standard power operator returned
zero for 2⁻¹⁰⁷⁴ in the initial check. The native regression requires
the smallest positive binary64 value.

Rationalizing the square-root difference gives x/(1+√(1+x)).
For |x| ≤ 1/4, evaluate the even Taylor series of sinh(x)/x through
x¹² by fused multiply-add. The next term is at most 2⁻²⁸/15!.
Beyond 700 divide one exponential factor by |x| before multiplying
by the other. The quotient can be finite after sinh itself overflows.
The ordinary range uses standard `sinh` directly.

## Accuracy

Each of 393,360 results was checked against Boost and against
100-digit decimal evaluation of the mathematical expression.
The relative error budget was 4 × 10⁻¹³ for nonzero references,
with an absolute check at zero. The table gives upper bounds on
the largest observed discrepancies. Extreme subnormal and overflow
cases have separate native tests. Four invalid width probes failed
at specialization.

| Operation | Decimal | Boost |
|---|---:|---:|
| Power minus one | 1.07 × 10⁻¹⁴ | 1.07 × 10⁻¹⁴ |
| Perturbed power | 1.26 × 10⁻¹⁴ | 1.26 × 10⁻¹⁴ |
| Square-root difference | 2.22 × 10⁻¹⁶ | 4.73 × 10⁻¹⁶ |
| Cardinal hyperbolic sine | 2.89 × 10⁻¹⁶ | 3.91 × 10⁻¹⁶ |

## Timing

Median microseconds over 4,099 elements, CPU 3 on AMD Threadripper
PRO 9955WX, contraction disabled. Three runs with two warmups and
seven measured batches. All 3,780 checksums were stable over five
lengths, both native builds and Boost.

| Operation | Boost | Width 1 | Width 2 | Width 4 | Width 8 |
|---|---:|---:|---:|---:|---:|
| Power minus one | 24.00 | 128.76 | 56.62 | 28.49 | 15.66 |
| Perturbed power | 46.08 | 97.83 | 35.62 | 17.66 | 9.37 |
| Square-root difference | 25.00 | 8.91 | 4.84 | 2.51 | 1.33 |
| Cardinal hyperbolic sine | 36.74 | 33.13 | 16.58 | 8.50 | 4.46 |

Boost led the scalar power cases. Skipping unnecessary logarithms
in uniform blocks reduced width-eight power-minus-one time from
18.14 to 15.66 microseconds on these inputs.
