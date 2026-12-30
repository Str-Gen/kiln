# E261–E264 · Elliptic complements

[Contracts and analysis](../elliptic-complements.md) · [Reference panels](../references.md#boostmath-elliptic-complements) · [Driver](../../benchmarks/elliptic_complements.mojo)

RG shares one set of duplicate coordinates between the terminal
RF and RD series. D reuses the Legendre amplitude and turning-point
checks with a separate integrand. Zeta and lambda use a common
compile-time interface for checked amplitudes. Both retain separate
endpoint rules. Keeping the phase of a periodic function and
tracking the advance of a nonperiodic integral need different
large-angle strategies.

The four source runners (23 tests) and examples passed on Intel
and AMD. Both packages passed all eight clients. The locked AMD
wave at `dc3f6c7` passed 3,202 cases, three standalone checks and
730 examples. All eight new clients also
passed generic x86-64 and AddressSanitizer runs on AMD and compiled
to AArch64 Linux objects. Arm execution remains unverified. Separate
probes reject width 16 for each API. Independent models use direct
quadrature, limits, symmetry, complementary integrals and adjacent
floating values around poles, turning points and subnormal ties.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
substituting `benchmarks/elliptic_complements.mojo` and the five
Boost.Math calls below on doubles, with the default policy.
Pin to CPU 3 on idle machines. Run three processes per driver,
alternating order. Use two warmups and seven timed batches per
process, each with max(2,⌊8192/n⌋) iterations. Each operation builds
a new length-n result list or vector, consumes it, sums its values
individually rounded to units of 10⁻⁶ and releases the storage.
Both the scalar loop and all widths include allocation and disposal.

Use n = 7, 33, 257 and 4,099. Prepare n+1 entries outside timing,
skipping the first for unaligned input. For i from zero through n−1
compute the following inputs deterministically.

* x is zero if i is divisible by seven and ((17i+2) mod 127)/128 otherwise.
* k is (1 + ((37i+3) mod 257))/260.
* p is (((19i+5) mod 513) − 256)/64. Set z = 1 + |p|.

Evaluate RG(x,k,z), complete D(k), incomplete D(k,p), Jacobi
zeta(k,p) and Heuman lambda(k,p). Compare scalar calls to batches
of widths 1, 2, 4 and 8. Also form RG via separate RF and RD calls
using the normalized identity on these well-scaled inputs. Check
each element against the scalar result to 2×10⁻¹³ times the larger
of one and its magnitude before timing.

## Results

All 5,208 measured batches agreed on checksums. The following
medians and median absolute deviations are µs per 4,099-element
iteration. AMD is a Threadripper PRO 9955WX with AVX-512. Intel
is a Core Ultra 7 255H with AVX2.

| Host and function | Scalar | Width 4 | Width 8 | Boost loop |
|---|---:|---:|---:|---:|
| AMD RG | 357.44 ± 0.23 | 97.25 ± 0.03 | 50.74 ± 0.02 | 349.09 ± 0.18 |
| AMD complete D | 290.24 ± 0.18 | 78.48 ± 0.02 | 40.56 ± 0.01 | 57.38 ± 0.02 |
| AMD incomplete D | 464.19 ± 0.07 | 159.27 ± 0.40 | 103.69 ± 0.06 | 304.27 ± 0.28 |
| AMD zeta | 451.54 ± 0.15 | 189.02 ± 0.32 | 116.84 ± 0.11 | 348.21 ± 0.22 |
| AMD lambda | 498.35 ± 0.21 | 171.72 ± 0.23 | 105.21 ± 0.07 | 596.98 ± 0.41 |
| Intel RG | 789.02 ± 3.08 | 223.69 ± 0.24 | 168.13 ± 0.38 | 619.82 ± 0.98 |
| Intel complete D | 530.09 ± 2.20 | 177.03 ± 0.23 | 132.05 ± 0.17 | 104.66 ± 0.18 |
| Intel incomplete D | 859.98 ± 1.96 | 344.83 ± 0.46 | 274.30 ± 0.41 | 643.52 ± 0.80 |
| Intel zeta | 988.53 ± 2.09 | 430.04 ± 3.46 | 375.98 ± 1.29 | 637.39 ± 1.08 |
| Intel lambda | 1,008.14 ± 2.09 | 408.15 ± 1.23 | 351.61 ± 1.78 | 1,034.85 ± 1.36 |

Width eight reduced median time over scalar calls on this panel.
Separate RF and RD calls took 567.04 ± 0.18 µs on AMD and
1,101.70 ± 3.43 µs on Intel. The fused scalar path saved work.
For seven AMD points RG took 633 ns scalar and 135 ns at width
eight, including the short group. Repeated inputs, endpoint-heavy
panels and other processors may favor different widths.

Intel showed two timing ranges within the same measurement.
RG scalar samples ranged from 355 to 793 µs and width eight from
76 to 172 µs. A repeat alternating the opposite way kept all
checksums and sampled CPU 3's reported frequency every 25 ms.
Medians during the three Mojo processes were 5.10, 2.30 and
5.10 GHz. The repeated Intel Boost RG loop took 278 µs median.
This variability limits comparisons between executables.

The Mojo driver took 2.46 and 4.47 s to build on AMD and Intel,
with 166,031 and 181,262 text bytes. Peak timed RSS was 11,776 and
19,548 KiB respectively. Separate GDB traces on both processors
counted calls to `KGEN_CompilerRT_AlignedAlloc`. Use a 257-element
input with (i+1)/260 for every column. Each of the five batches at
widths 1, 4 and 8 used one 2,056-byte allocation for its results.
The five scalar calls used none.
