# E085–E088 · Spectral tools

The [API guide](../spectral-tools.md) covers normalization, failure
indices, computational bounds and lifetime. Follow the
[spectral panels](../references.md#spectral-panels) for exact
reference revisions, grid construction, precision and tolerances.

## Intel correctness

All 584,248 native fields met the preset budgets. Widths 1, 2, 4
and 8 returned identical binary64 values. The absolute column
reports the largest difference from the 113-bit reference. The
budget column reports the maximum fraction of the allowed error
used by any field. These bounds are rounded up. For Jacobi, large
polynomial derivatives reached magnitudes where a difference of
one is small relative to the value.

| Component | Reference fields | Native fields | Absolute | Fraction of budget | Default Boost outside budget |
|---|---:|---:|---:|---:|---:|
| [Chebyshev](../../tests/test_chebyshev.mojo) | 32,864 | 131,456 | 6.55·10⁻¹¹ | 0.026 | 0 |
| [Transform](../../tests/test_chebyshev_transform.mojo) | 14,606 | 58,424 | 2.75·10⁻¹⁴ | 0.015 | 0 |
| [Jacobi](../../tests/test_jacobi.mojo) | 32,864 | 131,456 | 1 | 0.061 | 2 |
| [Harmonics](../../tests/test_spherical_harmonic.mojo) | 65,728 | 262,912 | 2.79·10⁻¹³ | 0.405 | 2,882 |

The reference counts cover the requested fields, excluding scale
columns. The adaptive coefficient counts for the eight functions
were 2, 3, 12, 139, 62, 375, 689 and 1,092 for both implementations
and the direct cosine sums. The native tests also check every order
from 1 through 71 against scalar cosine sums and reconstruct the
samples. A discontinuous step exhausts its two-grid budget.

### Endpoint and normalization checks

An early endpoint correction returned 7.999999999999999 for U₇(1).
The ordinary recurrence at ±1 generates only small integers.
Keeping it at these exact points eliminated that error. Impulse
series, their derivatives and both endpoint signs are checked
through degree 1,024.

The two Jacobi disagreements at n = 192 are at
x = −(1−2⁻⁵³), (α,β) = (5/2,−1/2), and
x = 1−2⁻⁵³, (α,β) = (−3/4,5/4). Use exact rational arithmetic
to sum over j from 0 to n

`binom(n+α,j) binom(n+β,n−j) ((x+1)/2)^j ((x−1)/2)^(n−j)`.

The two rounded values, 0.04069037626603434 and
0.00534479255396673, agree with the 113-bit pass. Kiln's largest
difference divided by the predecessor scale on these two points
was below 8.09·10⁻¹⁶. The tests keep both cases and check symmetry,
small expansions and Gauss–Legendre products with weight
(1−x)(1+x)².

All 2,882 harmonic discrepancies were at m = n. In the
[Boost prefix](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/spherical_harmonic.hpp#L30-L44)
the associated Legendre function and gamma ratio are computed
separately. For n = 127, 1/254! rounds to zero in binary64.
The raw pass gave 828 zero components outside the budget. At
n = 192, 2,054 components were nonfinite or rejected. The default
[policy](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/policies/policy.hpp#L113-L118)
does not promote double. Running both affected families explicitly
in x86-64 `long double` met the unchanged budgets.

Check all 1,444 affected angle pairs directly from the diagonal
identity using exact factorials and 110 decimal digits. Compute

`(−sin θ/2)^n sqrt((2n+1)!)/(sqrt(4π) n!) · (cos(nφ) + i sin(nφ))`.

Use the exact dyadic angles, reduce each argument by 2¹⁶, sum
25 terms of each sine and cosine expansion and apply 16 angle
doublings. Compute π as 16 atan(1/5)−4 atan(1/239) using 110
alternating terms. Rounding each disputed component once matched
the 113-bit reference in all 2,882 cases. Kiln's largest absolute
difference divided by √((2n+1)/(4π)) was below 2.13·10⁻¹⁵ on
that subset. Native tests include the addition theorem through
degree 512 and a degree-2,600, order-700 example at θ=0.3 and
φ=1.25 where the initial diagonal underflows.

### Shared FFT and recurrence checks

Each of the three FFT candidates passed direct Fourier sums at
every length from 1 to 269 and at 511, 512, 513, 701, 769, 1,024,
1,027 and 2,048. Use inputs ((17j²+31j+5) mod 37 − 18)/20 and
sum the real and imaginary parts separately with phase
−2π((jk) mod n)/n. Compare every nonnegative frequency through
⌊n/2⌋ with absolute tolerance 10⁻¹¹ for all four widths.

The [periodic interpolation](../cardinal-interpolation.md) replay
passed 38,872 Boost rows including both derivatives and the squared
norm. The maximum difference divided by max(1,abs(reference)) was
below 1.86·10⁻¹¹. The [orthogonal panels](review-wave21.md)
reproduced all 525,824 fields byte for byte after sharing the
endpoint kernel.

## Timing procedure

Use the Intel Core Ultra 7 255H with AVX2, powersave, fixed to P
core 3. Use Mojo 1.3.0 (421b1046), G++ 16.2.1 and the
[inference flags](../references.md#inference-panels). The
[coordinates](../../benchmarks/orthogonal_inputs.mojo) and
[functions](../../benchmarks/spectral_inputs.mojo) are deterministic.
No random seed is needed.

- [E085](../../benchmarks/chebyshev.mojo), [E087](../../benchmarks/jacobi.mojo)
  and [E088](../../benchmarks/spherical_harmonic.mojo) time complete
  batches of the first k = 7, 67 and 1,027 points from groups 0,
  2, 4, 6 and 7. Use all four modes. Prepare coordinates and the
  coefficient series outside the timer. Each call produces a fresh
  list of k real or complex values. C++ reserves k slots. Kiln
  zero-initializes real outputs and reserves complex outputs.
  For E087 modes 1 and 2 and E088 mode 3 evaluate Boost in
  `long double` then store binary64. Use double elsewhere.
  These affected modes include the cost of the wider arithmetic.
- [E086](../../benchmarks/chebyshev_transform.mojo) times complete
  fitting including sampling, FFT setup, scratch allocation and
  coefficient storage. Use groups 1, 3, 6, 7 and 8 with function
  modes 0, 2, 3, 5 and 7. Use k = 7, 31, 256, 1,027 and 256
  respectively for repetition counts. In group 8, k is the initial
  grid size. Each call includes every refinement. The score starts
  at the number of retained coefficients. None of the evaluation
  timings includes a fit.

Use the [batch timer](../../benchmarks/gamma_timing.mojo). Make
inputs opaque and outputs observable. Add abs(y)+y/4 for the
first, middle and last results, including each component for
complex values. Use the same three positions in the coefficients
for E086. Sum max(2,⌊1024/k⌋) calls per sample. Validate against
113-bit reference fields with tolerance 4·10⁻¹²(1+abs(expected)).
Take two warmups and seven samples, rotating the first width.
Warm the host with an additional native process. Run three rounds,
using Boost first in round two and Mojo first in the other two.
Report the median of the process medians in ns per complete batch.

For paired comparisons alternate the first version across samples
and widths. Use three processes per driver, encoding version v in
the width field as 100v+w. For the FFT, v=0 uses full padding, all
stage roots and one complex slot per real input. Version 1 limits
the lags to the required spectrum. Version 2 also generates roots
from one quadrant. Version 3 additionally packs even and odd
samples into a half-length complex FFT on power-of-two grids. For
harmonics v=0 builds the diagonal per group by successive products
and finishes with a scalar tail. Version 1 shares the order factor,
uses exponentiation by squaring and pads the tail with live inputs.
Versions 2 and 3 additionally interleave two and four groups for
widths above one, capping the block at 16 points.

## Intel results

All 21,525 timing checksums matched the reference to within
3.60·10⁻¹³ after dividing by 1+abs(expected). The 28,560 paired
checksums also passed. Spread gives the smallest and largest
process medians at width four. Pair gives the range of baseline
time divided by variant 3 time in separate paired trials at
width four. Here g is the group from the reference protocol
and m the zero-based operation or input function.

| Driver | k | g | m | w1 | w2 | w4 | w8 | Boost | Spread | Pair |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| E085 | 7 | 7 | 0 | 1,172.3 | 249 | 519.2 | 249.7 | 2,569.4 | 517.9–521.1 | — |
| E085 | 67 | 4 | 0 | 1,671.1 | 720.5 | 728.2 | 677.7 | 1,655.1 | 727.6–729.6 | — |
| E085 | 1,027 | 0 | 0 | 1,653 | 977.5 | 873.5 | 694.5 | 1,394 | 869–873.5 | — |
| E085 | 1,027 | 7 | 0 | 204,020 | 55,080.5 | 62,598.5 | 47,978.5 | 376,081 | 62,533–155,844.5 | — |
| E085 | 1,027 | 7 | 1 | 153,688 | 49,136 | 44,397 | 43,435.5 | 374,132.5 | 43,226.5–96,762 | — |
| E085 | 1,027 | 7 | 2 | 152,992 | 48,901.5 | 44,116 | 43,206.5 | 373,246.5 | 40,702–90,260.5 | — |
| E085 | 1,027 | 7 | 3 | 204,344 | 67,056 | 40,445.5 | 37,296.5 | 649,239 | 37,344–82,720 | — |
| E086 | 7 | 1 | 0 | 388.6 | 361 | 366.1 | 376.9 | 726.6 | 361.6–802.4 | 1.138–1.141 |
| E086 | 31 | 3 | 7 | 1,625.1 | 1,420.8 | 1,336.3 | 1,321.9 | 2,837.8 | 1,309.2–2,908.6 | 1.155–1.178 |
| E086 | 256 | 6 | 0 | 3,204.8 | 2,746.5 | 2,481.8 | 2,420.2 | 10,585.2 | 2,442.2–5,401.5 | 1.452–1.473 |
| E086 | 256 | 6 | 7 | 4,729 | 4,277.2 | 3,844.2 | 3,390.2 | 14,048.8 | 3,826–8,453 | 1.243–1.272 |
| E086 | 1,027 | 7 | 0 | 61,162 | 46,882.5 | 42,547.5 | 42,153.5 | 78,415 | 42,019.5–92,757 | 2.109–2.131 |
| E086 | 1,027 | 7 | 5 | 72,774 | 57,520.5 | 51,988 | 52,927.5 | 95,546 | 51,829–112,592 | 1.912–1.918 |
| E086 | 256 | 8 | 2 | 5,027.5 | 4,053.2 | 3,568.8 | 3,485 | 11,878.2 | 3,558.8–7,828.8 | 1.294–1.320 |
| E086 | 256 | 8 | 3 | 3,932.8 | 3,366 | 3,076 | 3,069.5 | 10,440.5 | 3,055.2–6,737.5 | 1.364–1.369 |
| E087 | 7 | 7 | 0 | 8,583.4 | 1,676 | 2,078.5 | 1,427.6 | 8,883.5 | 2,077.5–2,078.5 | — |
| E087 | 67 | 4 | 0 | 11,851.3 | 3,530.4 | 3,368.5 | 4,378.9 | 9,040 | 3,367.5–3,368.9 | — |
| E087 | 1,027 | 0 | 0 | 9,920 | 2,201.5 | 1,871 | 1,959 | 1,678.5 | 1,870.5–1,936.5 | — |
| E087 | 1,027 | 7 | 0 | 1,340,015.5 | 280,322.5 | 275,960 | 361,952.5 | 1,282,413.5 | 275,947–276,028 | — |
| E087 | 1,027 | 7 | 1 | 1,339,909 | 280,189 | 275,535.5 | 361,508 | 3,093,814.5 | 275,398–275,817 | — |
| E087 | 1,027 | 7 | 2 | 1,340,153.5 | 280,165 | 275,746 | 362,704 | 3,088,094 | 275,516–276,150 | — |
| E087 | 1,027 | 7 | 3 | 1,319,463.5 | 276,111 | 271,303.5 | 356,160 | 1,289,372.5 | 270,677.5–271,430 | — |
| E088 | 7 | 7 | 0 | 11,844.4 | 2,517.5 | 3,173.1 | 3,169.4 | 9,211.4 | 3,157.7–3,189.5 | 2.155–2.169 |
| E088 | 67 | 4 | 0 | 19,032.3 | 5,834.2 | 5,970.3 | 5,941.2 | 11,907.2 | 5,935.1–6,098.5 | 1.142–1.273 |
| E088 | 1,027 | 0 | 0 | 27,428 | 22,585.5 | 22,894 | 22,829 | 41,608.5 | 22,782–25,250 | 0.860–0.912 |
| E088 | 1,027 | 7 | 0 | 1,735,328.5 | 437,426.5 | 393,748 | 389,457 | 1,340,946 | 391,328.5–394,236 | 1.242–1.424 |
| E088 | 1,027 | 7 | 1 | 1,751,207.5 | 459,499 | 417,983 | 410,599.5 | 1,480,457 | 417,072–419,573 | 1.292–1.478 |
| E088 | 1,027 | 7 | 2 | 1,751,185 | 457,352.5 | 416,793.5 | 410,329.5 | 1,477,217.5 | 414,643–417,565 | 1.292–1.436 |
| E088 | 1,027 | 7 | 3 | 309,234 | 256,295 | 255,587 | 250,161.5 | 3,221,307.5 | 254,392–255,881.5 | 1.850–1.897 |

Keep the half-size power-of-two transform and shorter arbitrary
padding. For 1,027 nodes the shortened convolution uses 2,048
complex slots instead of 4,096. The paired checks show the effect
of combining padding and root generation there. At 256 nodes the
real transform packs 128 complex samples. Function evaluation
still matters, as modes 0 and 7 illustrate. The process spread
for E085 and E086 sometimes exceeded a factor of two. Treat
small differences between separate runs as inconclusive.

For Jacobi the width-four and width-two paths were close on the
larger high-degree batches. Width eight cost more time there.
The scalar Boost pass was faster than every native width at
degree zero in the row above. Interleaving harmonic recurrences
helped at width four on these high orders. At m = 3 the diagonal
is the whole latitude calculation, so sharing its normalization
and raising the sine by squaring matters even with no recurrence
steps. At width eight the two interleaving variants both reach
the 16-point cap. The wider Boost configurations are accuracy
controls and have a different arithmetic cost.

GNU `size` reported 115,626, 115,894, 76,941 and 72,317 text bytes
for the four native drivers including all widths, timing and input
generation.

## Verification

Thirteen Intel test runners passed 87 cases. All 13 examples had
identical output from source and package. Thirteen invalid uses
were rejected, including a write to the coefficient span and
reading it after replacing its owner. Generic x86-64 execution
passed 52 cases in nine runners. Cross compilation covered
generic AArch64, Cortex-A78 and Zen 5. Execution on blue1 remains
pending.

The clean Intel suite left all 1,213 Mojo files unchanged under
formatting and built a 4,849,450-byte package. All 352 test tasks
passed, with 1,816 cases in 349 runner summaries and three
standalone assertion programs. No tests were skipped. All 350
examples ran. The existing unused loop variable warning in the
linked deque test remains. The source manifest matched before
and after verification.
