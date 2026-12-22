# Blue1 expansion references

Use the [Mojo 1.3 protocol](../references.md#kiln-comparison-protocol-on-mojo-13)
including the linked stdlib, licenses, compiler flags, hosts, affinity and
single-thread timing procedure. The [Boost HEAD](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
resolved again on December 22, 2026. Module links below identify its
gitlinks under the Boost Software License 1.0. Paths start at include/boost.
Build independent scratch drivers `experiments/Bnn/compare.mojo` and
`sources/Bnn/compare.cpp` with that protocol. For each n and zero-based
case below, start fresh for two warmups and nine timed samples. Time one
complete trace including construction, operations and result consumption
unless specified. Emit CSV n, case, integer result, elapsed ns. Compare
first three fields exactly across languages and CPUs before interpreting
timings. Store logs and CSV under `profiling/Bnn/{intel,amd}`. Tables give
median µs (min–max). Tiny cases include timer noise. These are whole
workload costs, with no inference about individual operation latency.
All algorithms run on the calling thread. ARM platforms remain unverified.

## B01

[bit_navigation](bit_navigation.md) uses [dynamic_bitset 6e5931fef13f0da404c5066918ce89e4736b8842](https://github.com/boostorg/dynamic_bitset/blob/6e5931fef13f0da404c5066918ce89e4736b8842/include/boost/dynamic_bitset.hpp).
For n bits start clear. Set positions from zero below n by strides
1, 257 and n+1 respectively. Collect the ordered indices (Boost
dynamic_bitset<uint64_t> find_first/find_next into a vector) then
walk first/next again checking every index and exhaustion (Boost npos).
Return the sum of (rank+1)(index+1), rank starting at zero.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---|---|---|---|
| 0 0 | 0.042 (0.040–0.044) | 0.012 (0.011–0.030) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 1 | 0.041 (0.040–0.044) | 0.012 (0.011–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.021) |
| 0 2 | 0.042 (0.040–0.044) | 0.011 (0.011–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 1 0 | 0.116 (0.110–0.170) | 0.020 (0.019–0.088) | 0.061 (0.050–0.080) | 0.030 (0.030–0.050) |
| 1 1 | 0.113 (0.110–0.183) | 0.019 (0.018–0.021) | 0.060 (0.050–0.070) | 0.030 (0.030–0.031) |
| 1 2 | 0.113 (0.108–0.133) | 0.021 (0.018–0.027) | 0.060 (0.040–0.080) | 0.030 (0.030–0.030) |
| 63 0 | 1.387 (1.348–1.606) | 0.448 (0.437–0.568) | 0.441 (0.440–0.451) | 0.331 (0.320–0.450) |
| 63 1 | 0.112 (0.110–0.118) | 0.020 (0.019–0.034) | 0.060 (0.050–0.071) | 0.030 (0.030–0.040) |
| 63 2 | 0.112 (0.109–0.136) | 0.020 (0.019–0.021) | 0.070 (0.040–0.070) | 0.030 (0.030–0.040) |
| 64 0 | 1.378 (1.349–1.449) | 0.416 (0.406–0.453) | 0.451 (0.411–0.460) | 0.340 (0.321–0.381) |
| 64 1 | 0.111 (0.107–0.130) | 0.020 (0.019–0.032) | 0.060 (0.050–0.070) | 0.030 (0.030–0.040) |
| 64 2 | 0.113 (0.107–0.159) | 0.020 (0.017–0.027) | 0.060 (0.050–0.070) | 0.030 (0.030–0.040) |
| 65 0 | 1.517 (1.452–1.538) | 0.435 (0.422–0.470) | 0.481 (0.461–0.481) | 0.351 (0.350–0.381) |
| 65 1 | 0.120 (0.115–0.142) | 0.022 (0.020–0.035) | 0.060 (0.050–0.070) | 0.030 (0.030–0.040) |
| 65 2 | 0.118 (0.115–0.124) | 0.021 (0.018–0.047) | 0.060 (0.050–0.070) | 0.030 (0.030–0.030) |
| 4099 0 | 68.819 (68.291–342.174) | 25.110 (25.058–25.174) | 19.890 (19.860–20.030) | 18.919 (18.878–19.009) |
| 4099 1 | 0.629 (0.624–0.705) | 0.139 (0.130–0.205) | 0.231 (0.230–0.251) | 0.140 (0.140–0.170) |
| 4099 2 | 0.295 (0.286–0.311) | 0.058 (0.058–0.075) | 0.120 (0.101–0.131) | 0.060 (0.050–0.070) |
| 1048579 0 | 7719.013 (7562.662–8066.324) | 10294.130 (9953.423–10551.021) | 6586.159 (6022.499–7067.756) | 7442.002 (7429.362–7509.543) |
| 1048579 1 | 27.599 (27.411–37.303) | 31.159 (31.111–32.453) | 26.661 (26.631–27.922) | 25.137 (25.108–25.208) |
| 1048579 2 | 10.265 (10.166–10.720) | 6.781 (6.751–6.805) | 12.299 (12.288–14.412) | 6.740 (6.730–6.760) |

## B02

[bounded_string](bounded_string.md) uses [static_string 2ff9d3535e853f4913e85e7fea28f84b04ea5d81](https://github.com/boostorg/static_string/blob/2ff9d3535e853f4913e85e7fea28f84b04ea5d81/include/boost/static_string/static_string.hpp).
Start empty. For i from 0 to n exclusive, if length is 256 erase
128 bytes at 32d for case d. Insert bytes [65,0,98,122] via replace
at zero for d=0 or floor(length/d) otherwise. Sum byte i modulo
current length after each edit, then add final bytes weighted by
one-based position. Kiln capacity 256. Boost static_string<256>
rejected exact fill on both CPUs because the pointer replace overload
uses >= in its length guard. Use 257 for Boost to replay the same
successful edits through length 256. Kiln tests exact fill independently.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---|---|---|---|
| 1 0 | 0.049 (0.045–0.053) | 0.019 (0.015–0.037) | 0.020 (0.020–0.060) | 0.030 (0.020–0.030) |
| 1 1 | 0.054 (0.051–0.061) | 0.023 (0.020–0.044) | 0.020 (0.020–0.030) | 0.030 (0.020–0.031) |
| 1 2 | 0.055 (0.051–0.057) | 0.020 (0.018–0.024) | 0.020 (0.020–0.030) | 0.030 (0.020–0.030) |
| 64 0 | 8.730 (8.679–8.891) | 0.462 (0.453–0.491) | 3.886 (3.885–3.906) | 0.341 (0.330–0.400) |
| 64 1 | 1.260 (1.096–1.340) | 0.361 (0.342–0.374) | 0.410 (0.390–0.420) | 0.271 (0.270–0.281) |
| 64 2 | 5.475 (5.385–5.551) | 0.473 (0.425–0.534) | 2.263 (2.243–2.273) | 0.311 (0.310–0.340) |
| 4099 0 | 790.833 (790.175–885.652) | 28.347 (28.319–28.362) | 354.165 (353.593–575.509) | 17.746 (17.697–17.787) |
| 4099 1 | 67.054 (66.744–82.041) | 18.136 (17.991–18.266) | 22.764 (22.704–22.805) | 11.548 (11.407–11.688) |
| 4099 2 | 445.624 (379.594–483.170) | 22.942 (22.901–22.963) | 200.492 (200.263–204.218) | 15.053 (15.033–15.113) |
| 65537 0 | 4518.773 (4490.724–4665.034) | 453.536 (453.042–468.166) | 5685.971 (5682.506–5699.462) | 283.448 (283.277–285.501) |
| 65537 1 | 398.899 (383.670–469.041) | 289.543 (288.888–294.911) | 363.699 (363.459–364.621) | 187.563 (186.672–190.087) |
| 65537 2 | 2694.957 (2672.332–2723.785) | 365.865 (365.812–381.135) | 3219.930 (3211.848–3225.898) | 239.852 (239.661–247.583) |

The first table uses scalar directional suffix loops. The second uses
stdlib unsafe_memmove for the same overlap-safe shift.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---|---|---|---|
| 1 0 | 0.046 (0.044–0.047) | 0.021 (0.014–0.038) | 0.020 (0.020–0.030) | 0.020 (0.020–0.030) |
| 1 1 | 0.047 (0.045–0.048) | 0.021 (0.019–0.039) | 0.020 (0.020–0.030) | 0.030 (0.020–0.040) |
| 1 2 | 0.046 (0.045–0.048) | 0.019 (0.018–0.024) | 0.020 (0.020–0.030) | 0.030 (0.020–0.030) |
| 64 0 | 1.636 (1.614–1.705) | 0.464 (0.454–0.483) | 0.331 (0.330–0.361) | 0.340 (0.331–0.370) |
| 64 1 | 0.723 (0.717–0.781) | 0.365 (0.342–0.381) | 0.250 (0.250–0.261) | 0.270 (0.260–0.280) |
| 64 2 | 1.592 (1.571–1.690) | 0.466 (0.430–0.554) | 0.300 (0.290–0.301) | 0.310 (0.300–0.331) |
| 4099 0 | 124.698 (124.627–124.870) | 28.867 (28.838–28.931) | 17.947 (17.907–17.987) | 17.817 (17.797–21.413) |
| 4099 1 | 34.717 (34.556–34.789) | 18.134 (18.063–18.210) | 10.576 (10.485–10.636) | 11.558 (11.427–11.658) |
| 4099 2 | 123.892 (123.854–124.265) | 22.941 (22.905–22.990) | 17.587 (17.566–20.681) | 15.032 (15.022–15.063) |
| 65537 0 | 1071.234 (756.976–1752.517) | 462.345 (461.592–486.076) | 286.522 (286.262–509.078) | 284.329 (284.109–286.052) |
| 65537 1 | 195.155 (194.867–221.178) | 290.493 (289.351–300.216) | 168.684 (168.475–170.458) | 186.992 (185.910–202.786) |
| 65537 2 | 702.414 (702.173–723.023) | 366.383 (366.315–393.947) | 283.117 (281.485–303.588) | 239.501 (238.870–244.689) |

## B03

[devector](devector.md) uses [container 4b9cff56a71d530eb17156edb66cea3f33dfd64c](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/devector.hpp).
Starting empty push integers i from 0 to n exclusive.
Case 0 always pushes front, case 1 pushes front on even i and back
otherwise, case 2 pushes back then removes front whenever size exceeds
128. Return sum removed plus one-based position weighted final values.
Use devector<long long>. Peak live sizes n, n and min(n,129).

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---|---|---|---|
| 0 0 | 0.042 (0.040–0.044) | 0.012 (0.011–0.016) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 1 | 0.042 (0.040–0.044) | 0.012 (0.011–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 2 | 0.041 (0.039–0.045) | 0.012 (0.011–0.013) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 16 0 | 0.293 (0.290–0.515) | 0.117 (0.089–0.313) | 0.141 (0.140–0.210) | 0.101 (0.100–0.190) |
| 16 1 | 0.218 (0.211–0.240) | 0.082 (0.079–0.174) | 0.111 (0.090–0.121) | 0.090 (0.090–0.100) |
| 16 2 | 0.305 (0.296–0.342) | 0.091 (0.089–0.130) | 0.150 (0.150–0.161) | 0.100 (0.100–0.140) |
| 4099 0 | 20.130 (19.978–283.485) | 4.711 (4.682–4.927) | 9.124 (8.943–9.755) | 3.745 (3.696–4.286) |
| 4099 1 | 24.996 (24.949–25.193) | 4.167 (4.133–4.195) | 11.838 (11.768–11.918) | 3.415 (3.395–3.446) |
| 4099 2 | 27.214 (26.922–27.704) | 2.868 (2.781–3.084) | 13.070 (13.049–13.089) | 3.676 (3.666–3.695) |
| 131071 0 | 636.272 (596.079–690.709) | 1038.051 (1019.980–1097.505) | 274.505 (272.871–361.065) | 497.000 (493.645–500.606) |
| 131071 1 | 442.270 (379.142–487.208) | 912.998 (884.971–949.643) | 261.905 (259.392–282.316) | 427.755 (425.612–444.572) |
| 131071 2 | 418.193 (344.163–492.211) | 80.696 (79.629–81.598) | 406.023 (397.871–412.132) | 111.358 (111.288–114.874) |
