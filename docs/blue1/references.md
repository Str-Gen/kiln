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
