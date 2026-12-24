# E069–E072 · Gamma family

[Signed log gamma, ratios and derivatives](../gamma-functions.md)
share indexed errors, lane traversal, Euler–Maclaurin coefficients
and a rare two-term calculation for decisions near overflow. The
ordinary ψ paths use `SeriesAccumulator` for the recurrence blocks.
The inference tails now share the scaled exponential and the
first five Stirling coefficients with this group.

## Accuracy

The [Boost protocol](../references.md#gamma-family-panels) fixes
the source, formulas, data, widths and tolerances. The numbers below
are maximum |test−reference|/(1+|reference|) across the four native
widths 1, 2, 4 and 8. Every row on the Intel launch machine passed
the 3×10⁻¹² bound. E069 also matched every sign. Its positive ratios
satisfied the additional relative check, with a worst observed
difference of 1.03×10⁻¹³ against Boost and the decimal model.

| ID | Input rows | Native rows | Against Boost | Independent model |
|---|---:|---:|---:|---:|
| E069 signed log and ratios | 10,270 | 41,080 | 8.22×10⁻¹⁴ | 8.25×10⁻¹⁴ |
| E070 digamma | 6,162 | 24,648 | 1.49×10⁻¹⁵ | 1.49×10⁻¹⁵ |
| E071 trigamma | 6,162 | 24,648 | 3.75×10⁻¹⁶ | 5.62×10⁻¹⁶ |
| E072 orders 2…16 | 92,430 | 369,720 | 2.43×10⁻¹⁵ | 3.61×10⁻¹⁵ |

Space-delimited raw records are in the ignored
`profiling/E0NN/intel/{mojo,boost}.csv` for NN in 69…72.

| ID | Native SHA-256 | Boost SHA-256 |
|---|---|---|
| E069 | `99e18997bb09d4bf5ed12dc8d6278b04446d7221a157bca40dc2db352a1c643d` | `376e5a0afc3e2c821f8a606fb587fba7c86031cc009164d7003cd57795a38f61` |
| E070 | `1050ecc7d5e7c0a3a13d4733ec7feffc3242822946d86ce4a58e09abe5b5297d` | `bff29ceeb9a9cfd94624f64797d333c3f9522e9d6f392b5f86cf322a74560605` |
| E071 | `f19e403887df9ab49d4b5d50260833eac975b34c67c08b0c68b672ce3a1607c8` | `8ed01ed7cae5e0ed78874fafb8fdc7092d25598aea30d287709dededa53ea74b` |
| E072 | `27374a9b4a0df0c76e4b3d057145e2b5c054f21bfb0676b9de69e3d43d4817b4` | `f13b934f9f120e31c593a93ef4157956abcece38b2a2d195ceb2bfdaa32107d2` |

For the independent model generate Bernoulli fractions up to B₄₈
using the binomial recurrence. Shift to ≥ 64 one step at a time,
including for negative inputs, and apply 24 terms of Stirling's
series. Obtain derivatives by differentiating each term directly.
This avoids the native cotangent polynomial and small-input Taylor
series. Use 84 decimal digits, increasing to at least 60 plus
the input's base-ten exponent for ratios. Form both a rounded
denominator argument and an independently retained shift. For the
latter, add the two exact binary64 inputs at the working precision.
Round only the results before comparing.

### Exponents and poles

A separate run covered 46,732 results. Take x = 2ᵉ at every
e in −1074…1023. Evaluate the signed logarithm and derivatives
of orders 0, 1, 2, 3, 7, 10 and 16 at x and, for e < 0, −x.
For ratios also emit their logarithms.

- Compare x and 2x in both directions whenever both fit. Compare
  x with 1 in both directions at e < −1018 and e > 1018.
- Retain offsets 1/2 at x and −1/2 at x > 1. Add a retained
  offset x at 1 for e < 0, otherwise 10⁻¹⁰⁰ at x.
- For k = 0…51 set z = 2ᵏ, d = 2^(k−52). Check −z−d, −z+d/2,
  −z+1/2 and the last value ±d for k < 51. Compare z and z+d
  in both directions. At maximum finite x also check the unary
  panel, offsets ±1 and the ratio of identical arguments.

Below −256, reduce to the positive fractional part, its
complement and 1−x using the reflection identity. The first
reference calculation rounded the two fractional derivatives
before subtracting. This led to 130 disagreements near negative
half-integers. Retaining full precision until after subtraction
removed them with the same error limits. Require 3×10⁻¹² relative
error plus four minimum subnormals for ordinary ratios and positive
derivative orders, including signed zeros. Check the logarithms
and order zero with the normalized bound. The 35,345 finite
results included 166 subnormals and 4,916 zeros. The other
11,387 calls raised the expected overflow.

### Overflow decisions

For round-to-nearest binary64 the positive boundary is
M = 2¹⁰²⁴ − 2⁹⁷⁰. For every order m in 0…16 take the closest
binary64 x to (m!/M)^(1/(m+1)), its 12 neighbors on each side
and both signs. The pole term dominates here. Clear denominators
and compare m! with M·|x|^(m+1) using integers. Direct powers
misclassified 11 of these 850 inputs. Normalization, product
residuals and quotient refinement gave the same decisions and
all the same rounded finite values as the integer model.

For log gamma find the first positive input with log Γ(x) ≥ M.
For ratios use log M and solve for each transition close to x = 175
and close to exp(−log M − log Γ(y)) at the following fixed y.

```text
0.125  0.5  1  1.25  1.5  2  5  8  12.5  16  24.75
```

Omit the tiny-input transitions with an estimated x ≤ 5×10⁻³²¹.
Also vary a negative retained offset at x in 2³³, 10¹⁵, 10³⁰,
10⁶⁰, 10¹²⁰, 10²⁰⁰ and 10³⁰⁰. Use the same decimal model.
Start with −log M/log x and refine the offset by dividing the
log ratio error by log x. For each of the 28 transitions, find
the first overflowing argument in the direction of increasing
magnitude of the result. Include the 160 representable arguments
on either side, giving 8,988 checks.

The original exponential saturated early on 4,160 of these
inputs. Splitting large exponents left 131 decisions where the
rounded logarithm was insufficient. Recomputing the residual
relative to 1024 log 2 with two terms resolved all 131. The
largest finite relative difference was 8.15×10⁻¹⁴. These panels
exercise selected transitions and do not establish correct rounding
throughout the domain.

## Timing protocol

Use the Intel Core Ultra 7 255H with AVX2, powersave, pinned to
P core 3, Mojo 1.3.0 (421b1046), G++ 16.2.1 and the
[recorded flags](../references.md#inference-panels). Prepare
inputs outside timing at lengths n = 7, 67, 1,027 and 8,195.
Repeat the [input sequence](../../benchmarks/gamma_inputs.mojo)
modulo 1,027. Use j = 0, 1 and 6 for unary operations with
j = 6 defined as 32+v. For derivatives only, divide the j = 0
values by 32. Measure orders 0, 1, 2, 5, 12 and 16.
Use the four ratio panels for both ratios and their logarithms.

Time a complete call, including result allocation and disposal.
The native drivers use the public batch APIs. The C++ driver
loops over scalar Boost calls into a fresh vector, reserving n
signed results or initializing n doubles. Use the
[shared timing code](../../benchmarks/gamma_timing.mojo) and
equivalent C++ barriers. Retain the output, summing |y|+y/4 for
the first, middle and last entries, plus 1+sign for signed logs.
Check each accumulated score against the decimal model with a
normalized limit of 10⁻⁹. Demand finite positive times and
complete, unique records.

Run a separate native warmup and three measured rounds with
native first in rounds one and three. Each process discards two
samples and keeps seven. Rotate the first width and use
max(2,⌊1024/n⌋) calls per sample. Report the median of the
three process medians, in time per batch. These timings describe
one CPU and include the different checking and dispatch costs.

Selected medians in nanoseconds follow. Width 1 is the scalar
implementation. Boost receives a runtime order in the E072 loop,
while Mojo specializes that parameter. The signed record stores
one double and one machine word in each build. All 15,540 measured
records passed the checksum and coverage checks.

| Function | n | j | 1 | 2 | 4 | 8 | Boost |
|---|---:|---:|---:|---:|---:|---:|---:|
| Signed log | 7 | 0 | 181.1 | 199.0 | 145.2 | 248.2 | 257.1 |
| Signed log | 8195 | 0 | 46,579.5 | 45,146.5 | 29,426.5 | 30,803.0 | 305,557.5 |
| Signed log | 8195 | 1 | 144,551.5 | 129,380.5 | 87,614.5 | 82,104.0 | 436,116.5 |
| Signed log | 8195 | 6 | 41,793.0 | 37,245.0 | 23,202.5 | 20,303.5 | 263,590.5 |
| Ratio | 8195 | 0 | 228,110.0 | 165,555.0 | 103,031.5 | 95,122.5 | 497,336.0 |
| Retained offset | 8195 | 0 | 235,925.5 | 161,665.0 | 99,714.0 | 89,354.0 | 313,018.5 |
| Ratio | 8195 | 2 | 19,500.5 | 17,330.0 | 10,233.0 | 11,654.0 | 46,499.0 |
| Retained offset | 8195 | 2 | 280,112.5 | 190,562.5 | 116,083.5 | 96,651.0 | 170,908.5 |
| Log ratio | 8195 | 2 | 22,809.5 | 16,712.5 | 9,160.0 | 11,301.5 | 56,804.5 |
| Log retained | 8195 | 2 | 102,986.0 | 99,220.0 | 64,306.5 | 57,748.0 | 238,523.0 |
| Ratio | 8195 | 3 | 760,677.5 | 495,372.5 | 305,529.0 | 251,614.0 | 302,293.5 |
| Retained offset | 8195 | 3 | 771,456.0 | 493,301.5 | 285,438.0 | 228,572.5 | 274,460.0 |
| Digamma | 7 | 0 | 43.7 | 54.3 | 45.8 | 83.7 | 23.6 |
| Digamma | 8195 | 0 | 33,844.0 | 38,642.0 | 27,902.0 | 26,978.0 | 23,615.5 |
| Digamma | 8195 | 1 | 111,296.0 | 107,192.0 | 76,444.0 | 64,717.5 | 203,763.5 |
| Digamma | 8195 | 6 | 50,524.0 | 54,502.0 | 40,310.5 | 36,282.5 | 32,591.0 |
| Trigamma | 7 | 0 | 44.0 | 55.6 | 45.9 | 81.5 | 21.3 |
| Trigamma | 8195 | 0 | 35,565.0 | 39,561.0 | 29,034.5 | 27,977.0 | 21,957.0 |
| Trigamma | 8195 | 1 | 81,531.0 | 83,019.5 | 60,165.5 | 51,565.5 | 55,251.5 |
| Trigamma | 8195 | 6 | 18,897.5 | 30,095.5 | 23,725.5 | 22,840.0 | 24,962.0 |
| Order 16 | 7 | 0 | 163.8 | 140.1 | 91.0 | 126.5 | 1,927.6 |
| Order 2 | 8195 | 0 | 116,182.0 | 67,862.0 | 48,156.0 | 48,993.5 | 2,310,270.5 |
| Order 16 | 8195 | 0 | 177,706.0 | 125,983.5 | 72,945.0 | 74,028.0 | 7,161,142.0 |
| Order 2 | 8195 | 1 | 84,690.5 | 87,321.5 | 69,169.5 | 55,498.5 | 992,563.0 |
| Order 16 | 8195 | 1 | 107,998.0 | 100,036.5 | 74,562.5 | 68,280.5 | 2,923,045.0 |
| Order 2 | 8195 | 6 | 66,899.0 | 31,443.0 | 25,795.5 | 24,326.0 | 568,450.0 |
| Order 16 | 8195 | 6 | 68,846.0 | 31,962.5 | 24,888.5 | 24,158.0 | 1,299,883.0 |

At n = 8,195 and j = 0, order 16 at width 4 took about 41% of
the scalar time. The same choice for trigamma at j = 6 took
more time than width 1. Boost took less time on several small
positive digamma and trigamma cases. Keep width selection explicit.
The ratio speed at j = 2 reflects an exact equality shortcut in
the ordinary call. Only the retained-offset results perform the
nontrivial ratio on this input.

### Paired alternatives

Run three variants in one native executable, rotating the first
variant within each width by sample and turn. Use the same lengths,
modes, samples and process count. Keep the same outputs and checks.
All 37,296 measured scores passed. Use ratios within a round,
since the combined program can change code layout and clock rate.
The ranges below divide the original median by the final median
for width 4 and n = 8,195 over the three processes.

| Operation | j | Original / final |
|---|---:|---:|
| Signed log gamma | 0 | 1.180–1.193 |
| Signed log gamma | 1 | 3.666–3.695 |
| Retained offset | 0 | 1.152–1.169 |
| Retained offset | 2 | 2.595–2.628 |
| Digamma | 0 | 3.365–3.422 |
| Digamma | 1 | 1.052–1.071 |
| Trigamma | 0 | 3.098–3.115 |
| Trigamma | 6 | 1.054–1.059 |
| Order 16 | 0 | 3.345–3.367 |
| Order 16 | 1 | 1.454–1.458 |

The original signed implementation used stdlib `lgamma` outside
all-positive groups with x ≥ 8 and appended into reserved storage.
The original ratio used independent `lgamma` values in the separated
small-argument branch, with no equal-input or large-x shortcut.
The intermediate version added the final reflection and ratio
formulas and wrote into fixed-length storage. The final version
also handles near-overflow decisions with an extra residual.

For derivatives the original used one shift and one accumulator
update per step, stopping at 8+m. It scaled the asymptotic term
one multiplication at a time. The intermediate variant grouped
eight terms, split the final power and used the order-dependent
cutoffs in the [kernel description](../gamma-functions.md).
The final variant adds the Taylor evaluation at orders 0 and 1
and the singular-term refinement. At j = 0 the original/intermediate
ratios were 1.896–1.912 for digamma and 2.855–2.869 for trigamma.
An initial Taylor experiment did arithmetic for coefficients at
runtime. Explicit `comptime` bindings remove that work.

### Validation scope

All 24 new test cases and 97 related cases passed locally.
Sixteen examples gave identical output from sources and the
compiled package. The 57,344 inference rows and 35,150 tail-grid
records remained byte-identical after sharing helpers. Thirteen
invalid width, order and accumulator instantiations failed compilation.
The four new test runners passed on generic x86-64. The build
also produced generic AArch64, Cortex-A78 and Zen 5 objects.
Native execution on blue1 remains pending.

GNU `size` reports 219,107, 72,359, 75,747 and 109,530 bytes
of text for the Intel benchmark drivers in ID order. Each
executable includes the runtime and multiple specializations.

## Integration

For the isolated Intel checkout, `pixi run fmt` left 1,139 files
unchanged and `pixi run build` wrote a 4,590,238-byte package. All
336 default test tasks passed. The 333 test suites reported 1,721 cases
with zero failures or skips. Three assertion-only tasks also passed.
All 334 examples completed. The existing unused assignment warning in
`tests/test_linked_deque.mojo` remains. The SHA-256 of
`profiling/local/wave18/files.sha256` was
`a34a8e4f6b0f815bcdfc3186474583743a185c1efb5371bb59b77864c3614a76`.
The code, task manifest and lock matched the recorded inputs again
after the run.
