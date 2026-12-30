# Blue1 Horizon evidence

[Verification status](horizon_status.md) · [Per-ID build records](horizon_verification.tsv) · [B01–B32 audit](audit.md) · [Peak memory](horizon_memory.md)

Follow the [Mojo 1.3 protocol](../references.md#kiln-comparison-protocol-on-mojo-13).
The native sources, tests, examples and any maintained drivers build
from a clean export with the unchanged compiler and lockfile, independently
of every reference below. Use the [audit commands](audit.md#native-verification)
on both hosts. Each contract links the corresponding example and tests.
Use the example's basename with underscores replaced by hyphens for the
`test-*` and `example-*` tasks. The package check uses the example as a
separate consumer. Run the entire offline suite and maintained drivers
after each group of four changes.

## External replay

On 2026-12-22 Boost [HEAD](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
resolved to `0a88d6c4156283adb7e9333321bae8c9824a443c`.
The module links identify the gitlinks at that revision.
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/0a88d6c4156283adb7e9333321bae8c9824a443c/LICENSE_1_0.txt)
applies except for the separately noted Rational header in D50.
Inspect local headers, verify the revision of each
checkout and check the C++ dependency file for stray system headers.
Keep independent scratch adapters in `experiments/Dnn/compare.mojo` and
`sources/Dnn/compare.cpp`. Use Mojo 1.3.0 (421b1046) with
`-O3 --fp-mode contract=off -I src` and GCC 16.2.1 (Intel) or 13.3.0
(AMD) with `-std=c++17 -O3 -ffp-contract=off -DNDEBUG` and the module
include paths. Run single-threaded on logical CPU 3, Intel Core Ultra 7
255H P-core (AVX2) under the shared lock and AMD Ryzen Threadripper PRO
9955WX (AVX-512). ISA defaults differ. Frequency, load and siblings can
affect measurements. ARM64 Linux and Apple Silicon remain unverified.

Unless a section specifies otherwise, start one wrapping UInt64 stream
per assignment with seed 100 times the numeric ID plus one. For each
n in 0, 16, 4099, 65537, then each case in order, then each sample
−2 through 8, generate n inputs x by advancing the protocol recurrence
once per input and taking the high 32 bits. All indices start at zero.
Emit decimal fields with LF. With `--trace`, print n, case, sample and
output length separated by spaces, then each output integer on its own
line. On each host compare every byte across engines before timing.
When both hosts are available, also compare their complete traces
and timing keys. A single-host table leaves that check open.

With no argument, replay each sample twice from fresh state, retaining
the full untimed result and checking the second result after timing.
Exclude input generation, output reservation, final validation and
teardown. Use monotonic nanoseconds, consume outputs across a compiler
barrier, then fold the retained integers by h ← 65537h + value modulo
2⁶⁴ from zero. Skip the first two samples when reporting CSV n, case,
sample, h, ns. Require the first four fields to match as well. Store
raw traces, manifests, build logs and CSV under `profiling/Dnn/{intel,amd}`.
Tables show median µs per batch and observed minimum–maximum over nine
samples. Very short batches include clock overhead. Treat differences
as workload observations with the stated adapters and compiler defaults.
A comparison of primitives covers only the named operations.

### Lifetime checks for timing

Mojo can release a local immediately after its last use. In
a retained-version study this charged destruction of all live
roots to the final read. A replay kept fixtures and results
live across the ending clock read, then checked output and
released the remaining owners. Keep the output barrier before
the clock as well. This separates final teardown from the
operation. Reclamation intrinsic to the operation, such as
evicting a record, remains inside the interval.

The tables for D06, D07, D09, D13, D16, D18–D20, D23–D31,
D33–D36, D39 and D40 use these retained-lifetime replays on
the same frozen inputs. Use the suffix `held` on each scratch
directory, for example `experiments/D06held`, `sources/D06held`
and `profiling/D06held`. The external source stayed identical.
Every one of 31,576,260 original trace lines across these 23
assignments was reproduced on both CPUs with 2,736 timing keys
per engine and host. The original times are superseded.
Differences between runs also include ordinary measurement
variation. Some median rankings changed.

The same replay also covers D45, D46, D48–D60, D62–D64 and D69.
Across all 42 replays, the original and retained traces agreed
over 41,468,275 lines per engine and host. Each engine produced
5,580 retained timing rows per host. The Boost adapters were
byte-identical to their respective originals. The later
[native-only replays](#native-panels) are counted separately.

## D01

[LRU contract](lru_cache.md). Boost.MultiIndex
[`sequenced`](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/sequenced_index.hpp)
with [`hashed_unique`](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/hashed_index.hpp)
on the key uses find, replace, project, relocate to end and pop_front.
The adapter supplies LRU policy. The native List model independently
checks that policy. Use signed 64-bit keys and values, limit 257.

* Case 0 starts empty and writes (i,i) on every step, including first
  allocation and eviction under a scan.
* Cases 1 and 2 prefill (j,j) for j in [0,257) outside timing. Case 1
  reads x mod 257. Case 2 uses key x mod 1021, reads if x mod 4 is zero
  and otherwise writes value i.

Reserve 2n+514 Int slots per result. Time the n operations including
two writes per step, 16n logical output bytes with zero caller buffer
growth. Emit the evicted pair or (−1,−1) on write, key and value or
key and −1 on read. After timing append all live key/value pairs in
recency order. The traces match over 4,654,056 lines per engine and
host. Mojo's B07 representation allocates a token per new entry and
makes a second probe on new inserts. Both the scan and the steady
read workload cost more than the Boost adapter at the largest size
on both machines. No SIMD or dispatch threshold is selected.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.032 (0.030–0.034) | 0.024 (0.023–0.025) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.040 (0.032–0.115) | 0.025 (0.023–0.032) | 0.020 (0.010–0.030) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.034 (0.021–0.045) | 0.024 (0.024–0.030) | 0.020 (0.010–0.030) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.652 (0.613–0.690) | 0.347 (0.331–0.361) | 0.521 (0.520–0.531) | 0.180 (0.170–0.190) |
| 16 / 1 | 0.420 (0.387–0.498) | 0.154 (0.146–0.159) | 0.341 (0.320–0.371) | 0.060 (0.060–0.110) |
| 16 / 2 | 0.735 (0.641–0.867) | 0.367 (0.297–0.474) | 0.651 (0.531–0.751) | 0.170 (0.130–0.230) |
| 4099 / 0 | 264.847 (260.514–271.380) | 88.806 (86.997–89.288) | 225.050 (222.446–229.236) | 44.287 (44.246–44.377) |
| 4099 / 1 | 93.522 (92.221–100.326) | 30.843 (29.023–38.566) | 79.470 (78.208–79.920) | 14.813 (14.642–15.504) |
| 4099 / 2 | 254.638 (248.935–270.033) | 168.195 (163.573–182.928) | 224.048 (216.758–228.045) | 65.199 (63.365–75.074) |
| 65537 / 0 | 4603.972 (4586.298–5847.548) | 1686.828 (1665.140–1710.803) | 4198.547 (4186.779–4207.651) | 803.923 (779.797–813.498) |
| 65537 / 1 | 3380.025 (3326.994–4716.082) | 807.547 (510.825–823.938) | 1263.987 (1259.971–1266.271) | 285.992 (278.140–291.941) |
| 65537 / 2 | 9220.559 (9142.391–9317.203) | 2958.507 (2757.949–3093.571) | 3823.531 (3792.814–3838.825) | 1285.059 (1280.062–1302.766) |

## D02

[Weighted LRU](weighted_lru_cache.md) uses the D01 Boost indexes.
Erase an existing key and append the new row, using an independent
signed sum of charges. Pop from the front while the sum exceeds 257.
The adapter supplies the policy. Its small charges fit a signed 64-bit
sum. Rejection uses a branch in Boost and a caught error in Mojo.

For n in 0, 16, 4099, 16385 prefill (j,j,1) for j in [0,257).
Time n actions and result writes with budget 257. Write value i.

* Case 0 replaces key x mod 127 at weight (x >> 8) mod 9.
* Case 1 writes key i+257 at weight 257 when i is divisible by 257
  and one otherwise, inducing bursts of evictions.
* Case 2 reads key x mod 127 when x is divisible by four. Otherwise
  write that key at weight (x >> 8) mod 269, rejecting weights above 257.

Emit victim count followed by each (key,value,weight) triple, or −2
for rejection, or −1 and the read value (−1 on miss). Append the total
charge after every step. After timing append all live triples in recency
order. Reserve 6n+2048 Int slots per result. Each accepted write adds
at most one possible victim. Even allowing all 257 initial records this
leaves room for outputs without caller growth. The native API allocates
an owned result List for victims, while the adapter emits directly into
the buffer. All 3,004,152 trace lines matched. The native runs at 16,385
operations cost more on both hosts for every workload. The timing includes
the cost of ownership transfer and checking the weight policy.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.035 (0.031–0.043) | 0.025 (0.023–0.026) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.037 (0.031–0.043) | 0.024 (0.023–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.038 (0.035–0.181) | 0.024 (0.023–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 5.414 (4.490–7.261) | 1.260 (1.076–1.565) | 2.183 (1.773–2.884) | 0.551 (0.490–0.691) |
| 16 / 1 | 15.194 (15.106–17.505) | 4.413 (4.301–4.825) | 5.518 (5.448–5.639) | 1.542 (1.492–1.562) |
| 16 / 2 | 15.928 (15.331–17.914) | 5.093 (4.825–5.204) | 5.929 (5.718–6.110) | 1.582 (1.542–1.622) |
| 4099 / 0 | 588.262 (575.129–602.516) | 193.652 (190.045–195.113) | 242.927 (240.243–256.988) | 89.976 (89.204–92.490) |
| 4099 / 1 | 661.030 (655.342–674.290) | 201.116 (198.109–205.435) | 239.091 (238.089–252.171) | 67.923 (67.703–68.103) |
| 4099 / 2 | 569.150 (555.852–607.385) | 148.210 (147.110–151.622) | 235.195 (231.359–238.350) | 67.192 (66.341–69.214) |
| 16385 / 0 | 2313.940 (2252.917–2369.413) | 761.545 (756.521–765.872) | 959.478 (951.416–963.474) | 364.791 (362.507–365.902) |
| 16385 / 1 | 2719.593 (2711.458–2738.465) | 788.022 (779.242–800.475) | 994.040 (982.813–1014.021) | 272.431 (271.880–274.545) |
| 16385 / 2 | 2236.318 (2197.051–2248.973) | 579.690 (568.489–603.584) | 910.124 (904.605–916.733) | 263.738 (262.666–265.641) |

## D03

[Expiry index](expiry_index.md). Use mutable Boost.Heap
[`d_ary_heap`](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp)
of arity four and reverse lexicographic comparator for a min-heap
of (deadline,ticket,key). Keep handles in Boost.Container
[`map`](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/map.hpp).
Use push or update, erase for cancellation and pop through the supplied
time, with the adapter assigning increasing tickets. The key field never
decides a tie. The clock stays monotone and below signed 64-bit limits.

Use n in 0, 16, 4099, 16385. Start at time zero. Cases 1 and 2 prefill
keys j in [0,257) at j mod 17 before timing. The scheduled deadline
is the current time plus (x >> 8) mod 17.

* Case 0 schedules a new key i each step, starting empty.
* Case 1 reschedules x mod 257 each step.
* Case 2 uses the same keys, scheduling on x mod 7 in [0,3], cancelling
  on 4 or 5, otherwise advancing time by one and expiring through it.

Time the n actions and result writes. Emit the new-binding or successful
cancellation bit, or the count and all expired keys in order. Append live
count and next deadline (−1 if empty) after each step. After timing drain
the remaining (deadline,key) pairs in order. Reserve 5n+1024 Int slots
per result. At most n+257 schedules can be returned. Boost emits keys
directly, Mojo returns owned batches. All 2,626,894 lines matched.
The native medians are higher at n=16,385 on both hosts. The timings
include directory maintenance and the native handle identity checks.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.031 (0.030–0.032) | 0.025 (0.023–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.031 (0.030–0.032) | 0.025 (0.023–0.042) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.031 (0.030–0.033) | 0.023 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 1.307 (1.232–1.448) | 0.613 (0.548–0.664) | 0.571 (0.551–0.620) | 0.541 (0.481–0.661) |
| 16 / 1 | 2.175 (1.690–2.519) | 0.948 (0.766–1.186) | 0.731 (0.631–0.801) | 0.240 (0.170–0.250) |
| 16 / 2 | 14.003 (2.438–22.262) | 12.211 (2.563–19.004) | 4.547 (1.012–6.981) | 2.484 (0.781–4.177) |
| 4099 / 0 | 856.613 (844.520–870.252) | 692.452 (662.780–745.420) | 419.974 (416.879–435.538) | 242.316 (227.263–245.190) |
| 4099 / 1 | 476.433 (473.455–490.475) | 384.311 (377.337–461.471) | 171.539 (170.427–176.807) | 157.959 (148.845–162.315) |
| 4099 / 2 | 886.205 (859.470–914.472) | 786.483 (749.956–817.521) | 343.378 (337.410–353.754) | 311.891 (302.006–318.110) |
| 16385 / 0 | 4074.722 (4048.088–4102.104) | 2993.926 (2922.799–3449.595) | 2094.801 (2087.361–2109.434) | 1055.854 (1051.186–1057.396) |
| 16385 / 1 | 1938.491 (1915.770–1969.544) | 1650.185 (1564.593–1743.624) | 729.752 (720.848–815.411) | 638.774 (636.200–643.401) |
| 16385 / 2 | 3327.284 (3307.347–3388.009) | 2943.375 (2902.774–2979.349) | 1327.043 (1320.563–1335.666) | 1188.964 (1169.385–1227.833) |

## D04

[LFU contract](lfu_cache.md). Boost.MultiIndex
[`ordered_unique`](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/ordered_index.hpp)
indexes on key and [`composite_key`](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/composite_key.hpp)
of frequency and last successful access. Update by replace. At capacity
remove the first row in composite order before a new insertion. Assign
frequency one on insertion, increment on read hit or replacement. Use
an increasing signed 64-bit ticket starting at zero. No counter reaches
its limit in this replay. Native error tests cover exhaustion.

Use n in 0, 16, 4099, 16385 and limit 257. Reserve the native slots
and the 3n+771 Int output buffer before timing. Cases 1 and 2 prefill
(j,j) for j in [0,257).

* Case 0 starts empty and writes (i,i).
* Case 1 reads x mod 17.
* Case 2 uses key x mod 1021 when i is divisible by three and x mod 17
  otherwise. Read if (x >> 8) is even and otherwise write value i.

Time the n actions and a victim query after each one. Emit read key and
value (−1 on miss), or the evicted key and value (−1,−1 if none), then
the next victim key. Append all live (key,value,frequency) triples by
ascending key after timing. This writes 24n logical bytes in the measured
region without output growth. The Boost adapter reads its leftmost
iterator. The native victim query descends a tree. Both maintain the
eviction order, with the policy external to Boost.
All 2,114,970 trace lines matched. The native medians are higher at
n=16,385 in all three cases on both CPUs. A hit changes priority by
deleting and reinserting a map entry. This is a node allocation cost
even for the 17-key hot working set. No improvement is claimed.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.032 (0.031–0.034) | 0.024 (0.023–0.026) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.032 (0.032–0.033) | 0.025 (0.023–0.028) | 0.020 (0.020–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.032 (0.032–0.034) | 0.023 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.020–0.020) |
| 16 / 0 | 1.124 (1.112–1.193) | 0.500 (0.474–0.563) | 0.541 (0.531–0.541) | 0.340 (0.311–0.381) |
| 16 / 1 | 2.809 (2.374–3.187) | 1.557 (1.332–1.778) | 1.122 (1.041–1.442) | 0.591 (0.441–0.821) |
| 16 / 2 | 3.062 (2.663–4.335) | 1.595 (1.339–1.958) | 1.122 (1.002–1.443) | 0.671 (0.551–0.842) |
| 4099 / 0 | 1009.957 (1004.799–1020.043) | 427.668 (383.434–445.965) | 444.341 (442.408–461.176) | 165.840 (164.157–169.506) |
| 4099 / 1 | 811.738 (796.130–849.726) | 454.283 (411.004–521.247) | 322.337 (309.256–339.592) | 182.225 (166.041–204.278) |
| 4099 / 2 | 1099.469 (1068.224–1182.332) | 741.674 (681.720–755.600) | 431.301 (419.463–440.155) | 294.895 (285.901–314.515) |
| 16385 / 0 | 4141.370 (4098.656–4164.782) | 1921.916 (1856.522–2057.867) | 1817.483 (1807.168–1826.737) | 723.642 (719.987–729.691) |
| 16385 / 1 | 3054.607 (3033.794–3131.793) | 1609.899 (1551.501–1730.335) | 1224.038 (1212.300–1237.678) | 659.706 (640.557–696.131) |
| 16385 / 2 | 4069.828 (3994.701–4196.901) | 2487.660 (2359.605–2634.389) | 1622.038 (1587.135–1639.114) | 1019.358 (965.588–1081.983) |

### Wave 1 verification

The D01–D04 input digest was
`948bcf9cd454c3a86d085e02962198c04da8acdc1c263787577fb5be2d875d7c`.
Compute SHA-256 over the LF-separated output of `sha256sum` on all
regular files under src, tests, examples and benchmarks plus pixi.toml
and pixi.lock, sorted by path in the C locale. Each clean offline
export passed 99 tasks, with 460 passes and zero failures or skips in
96 TestSuite runners. Four cache runners contributed 16 cases. The
source and package example outputs matched on both machines. The two
maintained drivers agreed outside timing columns on 5,600 and 108 data
rows. All four policies remain scalar. The older B07 and B10 contracts
remain in the suite.

## D05

[Ranked multimap](ranked_multimap.md). Boost.MultiIndex
[`ranked_non_unique`](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/ranked_index.hpp)
indexes signed 64-bit rows on the key. Use unhinted insertion and
rank of the resulting iterator, lower_bound_rank, upper_bound_rank,
nth and erase by iterator. Use n in 0, 16, 4099, 16385.

* Case 0 inserts (floor(i/4),i) into an empty map. Emit each new rank.
* Case 1 prefills (x mod 257,i) for the batch. At k=(x >> 8) mod 259,
  emit both ranks, count in [k,k+10) by lower-rank subtraction, then
  the pair at x mod n. There are no probes at zero length.
* Case 2 prefills (0,j) for j in [0,257). Emit and erase the pair at
  x mod 257. Insert (i mod 7,i+257) and emit its rank.

Time the n actions and in-loop writes. Reserve 7n+514 Int slots per
result, covering at most 5n scalar writes plus final pairs. Append
the complete ordered sequence after timing. Boost traverses iterators
to validate output. Mojo validates by selection. The latter costs
O(n log(n+2)) outside timing.
All 2,954,248 trace lines matched. At n=16,385 the native median was
lower for ordered construction and higher for the read and edit mixes
on both machines. Traversal, rank-of-result and compiler choices differ.
The ordered build result does not predict general insertion cost.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.031 (0.030–0.032) | 0.024 (0.023–0.025) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.031 (0.030–0.034) | 0.024 (0.024–0.026) | 0.020 (0.020–0.020) | 0.010 (0.010–0.020) |
| 0 / 2 | 0.032 (0.031–0.033) | 0.024 (0.023–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.621 (0.605–0.676) | 0.408 (0.386–0.722) | 0.281 (0.271–0.290) | 0.401 (0.320–0.461) |
| 16 / 1 | 0.838 (0.675–1.134) | 1.039 (0.791–1.336) | 0.271 (0.240–0.450) | 0.281 (0.240–0.441) |
| 16 / 2 | 3.836 (3.588–4.060) | 2.246 (2.022–2.586) | 1.342 (1.212–1.743) | 1.142 (1.011–1.242) |
| 4099 / 0 | 214.015 (212.463–232.620) | 544.248 (526.840–594.707) | 206.872 (203.547–208.916) | 245.381 (244.669–257.208) |
| 4099 / 1 | 783.940 (767.591–794.067) | 1541.759 (1531.385–1581.380) | 607.377 (601.678–626.456) | 569.770 (561.267–589.750) |
| 4099 / 2 | 564.864 (555.373–610.172) | 1001.232 (923.960–1066.315) | 467.827 (462.958–483.100) | 387.645 (376.658–394.656) |
| 16385 / 0 | 1063.060 (1052.158–2329.157) | 3695.130 (3465.830–3925.857) | 1217.758 (1156.265–1275.134) | 1470.309 (1468.066–1478.231) |
| 16385 / 1 | 8378.126 (8302.169–8506.323) | 7690.993 (7540.782–7938.640) | 3540.553 (3480.083–3570.489) | 2960.849 (2876.181–3036.122) |
| 16385 / 2 | 5017.856 (4929.012–5130.025) | 3784.337 (3621.833–3854.129) | 1910.975 (1870.032–1938.516) | 1498.843 (1493.905–1514.426) |

## D06

[Lexicographic windows](lexicographic_index.md). Use the D04
Boost.MultiIndex ordered unique composite key on the two signed fields.
For a missing lower or upper endpoint call lower_bound or upper_bound
with just the first field using [Boost.Tuple](https://github.com/boostorg/tuple/blob/704830d883825357a83e49a2aed2a07e734a74bb/include/boost/tuple/tuple.hpp)
make_tuple. Use lower_bound on both fields for a supplied endpoint.

For n in 0, 16, 257, 4099 prefill 4,112 rows (a,2z,16a+z)
for a in [0,257) then z in [0,16). Time n windows using first field
x mod 263 and b=(x >> 8) mod 33.

* Case 0 reads the entire prefix.
* Case 1 reads from b inclusive for odd x or up to b exclusive otherwise.
* Case 2 reads [b,b+3).

For each query emit the match count and every (second,value) in order.
Reserve 33n+1 Int slots for a maximum of 16 matches per query. There
is no temporary output per query. The flat map lends a span, while
the tree walks iterators and records the count as it visits rows. Both
timings include the same logical output writes. Index construction and
update costs fall outside the timed queries.
All 2,533,512 trace lines matched. At 4,099 probes the native median
was lower for whole prefixes and one-sided queries on both hosts.
The narrow two-sided query was more costly on both. The result depends
on window width and the different storage layouts.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.014 (0.014–0.015) | 0.013 (0.011–0.014) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.015 (0.014–0.015) | 0.014 (0.012–0.019) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.015 (0.014–0.036) | 0.014 (0.011–0.015) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 1.465 (1.381–1.580) | 1.195 (1.031–1.478) | 1.302 (1.222–1.442) | 0.972 (0.901–1.182) |
| 16 / 1 | 1.722 (1.623–1.935) | 1.062 (0.898–1.151) | 1.182 (1.131–1.282) | 0.751 (0.641–1.021) |
| 16 / 2 | 1.797 (1.468–2.154) | 1.088 (0.923–1.224) | 1.122 (1.011–1.161) | 0.591 (0.511–0.731) |
| 257 / 0 | 19.758 (17.891–23.567) | 18.131 (17.220–20.792) | 17.697 (16.415–18.938) | 14.822 (14.091–15.243) |
| 257 / 1 | 28.923 (28.630–31.114) | 25.637 (23.540–28.709) | 24.437 (24.026–25.970) | 13.540 (13.421–14.301) |
| 257 / 2 | 30.532 (29.252–30.823) | 24.764 (23.178–27.094) | 24.186 (23.626–25.438) | 11.157 (10.576–12.178) |
| 4099 / 0 | 257.011 (248.789–267.473) | 403.579 (399.503–415.050) | 229.517 (227.333–235.766) | 361.295 (357.450–363.779) |
| 4099 / 1 | 454.552 (449.396–481.919) | 504.371 (494.741–522.222) | 384.280 (379.973–390.209) | 425.953 (424.311–429.168) |
| 4099 / 2 | 494.213 (481.565–504.005) | 445.495 (436.425–469.242) | 400.544 (397.180–426.684) | 366.884 (364.550–367.756) |

## D07

[Random access](random_access_index.md). Boost.MultiIndex
[`random_access`](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/random_access_index.hpp)
with the D01 hashed unique key uses project, iterator subtraction,
relocate and rearrange with references to live rows.

Use n in 0, 16, 257, 4099. Prefill (j,3j+1) for j in [0,257).
For each step let k=x mod 257. Resolve k to its handle and position p.
Emit p, the position after any relocation and the value at position k.
The permutation in case 3 occurs before resolving k.

* Case 0 reads only.
* Case 1 moves to max(0,p−1).
* Case 2 moves to t=(x >> 10) mod 257. Use Boost insertion position
  t+1 when p<t, t otherwise, since removing p shifts later positions.
* Case 3 at multiples of 32 builds a permutation assigning new position
  j the old position (37j+k) mod 257. Apply it, emitting all keys by
  position immediately. Other steps just read.

Time n steps, including any permutation preparation and output writes.
Preallocate the 257-element order buffer and 12n+771 Int output slots.
Mojo uses one additional 257-Int inverse per permutation for validation.
Boost receives a valid reference range. Append all final (key,value)
pairs by position after timing. The external adapter excludes invalid
references and repeated destinations.
All 1,060,697 trace lines matched. At 4,099 steps on both hosts
the native permutation mix had the lower median, while the other
three cases cost more. A distant native relocation swaps adjacent
owners, repairing two token positions per step. The result gives
no evidence for an optimization based on a fixed distance cutoff.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.019 (0.014–0.028) | 0.011 (0.010–0.015) | 0.020 (0.010–0.021) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.020 (0.014–0.026) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.020 (0.014–0.029) | 0.011 (0.010–0.015) | 0.020 (0.010–0.020) | 0.020 (0.020–0.020) |
| 0 / 3 | 0.020 (0.014–0.023) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.020–0.021) |
| 16 / 0 | 0.246 (0.237–0.326) | 0.071 (0.069–0.074) | 0.210 (0.200–0.220) | 0.070 (0.070–0.080) |
| 16 / 1 | 0.284 (0.274–0.313) | 0.111 (0.101–0.217) | 0.290 (0.260–0.321) | 0.140 (0.120–0.150) |
| 16 / 2 | 3.649 (1.885–4.893) | 0.661 (0.529–0.775) | 1.111 (0.901–1.282) | 0.561 (0.440–0.621) |
| 16 / 3 | 1.571 (1.483–234.050) | 1.463 (1.240–1.698) | 1.352 (1.332–1.432) | 1.502 (1.442–1.812) |
| 257 / 0 | 3.596 (3.483–3.793) | 0.835 (0.823–0.869) | 3.044 (2.994–3.105) | 0.871 (0.871–0.872) |
| 257 / 1 | 3.978 (3.962–4.099) | 2.001 (1.875–2.117) | 3.496 (3.476–3.585) | 1.562 (1.512–1.613) |
| 257 / 2 | 65.248 (59.491–68.741) | 10.747 (9.961–11.923) | 16.865 (16.104–17.366) | 8.934 (8.593–9.174) |
| 257 / 3 | 15.072 (14.840–17.186) | 14.223 (13.868–14.620) | 12.940 (12.809–13.851) | 16.395 (15.694–17.566) |
| 4099 / 0 | 59.376 (59.193–60.390) | 25.135 (23.662–25.655) | 49.024 (48.654–49.524) | 21.653 (21.603–21.743) |
| 4099 / 1 | 71.277 (66.979–75.926) | 37.942 (36.239–38.922) | 55.464 (55.154–55.804) | 32.158 (31.718–32.869) |
| 4099 / 2 | 1016.826 (1002.332–1036.045) | 195.138 (175.515–210.119) | 266.082 (263.918–282.797) | 145.700 (142.004–153.111) |
| 4099 / 3 | 222.970 (220.967–225.293) | 257.330 (252.419–260.259) | 190.448 (189.656–192.630) | 252.260 (228.995–262.677) |

## D08

[Simultaneous replacement](bulk_replace.md). Use the D01 Boost.MultiIndex
hashed unique key and D04 ordered unique composite key on (priority,
original ticket). The adapter saves each old row, removes those keys,
inserts the proposed rows with the saved tickets and, on conflict,
deletes the accepted prefix and restores all saved rows. The native
implementation validates before detaching. The external adapter only
models batches with distinct live targets.

Use n in 0, 16, 257, 4099. Prefill (id,priority,stamp,ticket) =
(j,j mod 7,j,j) for j in [0,127). For each i use width w=2 in
case 0 and 17 in cases 1 and 2. At offset j in [0,w), target
(x+j) mod 127 and propose id (x+((j+1) mod w)) mod 127,
priority ((x >> 8)+j) mod 7, stamp 127+17i+j. In case 2 replace
the final destination with (x+w) mod 127 to force an outside conflict.

Time n batches including allocation and construction of proposal lists,
replacement and result writes. Emit the success bit, then stamp and
priority at each target in proposal order. At n≤16 include every
ordered id after each proposal. After timing emit all (id,priority,stamp)
in the ordered view. Reserve 35n+2413 Int slots. The 2,413 cover
16 complete traversals and the final triples. Both engines use O(w)
transaction buffers, with hash table cleanup as described in the native
contract. The rejected workload includes Boost adapter rollback.

Both hosts matched 3,724,380 trace lines and 108 timing keys.
For n=4099, accepted swaps and rotations took longer in the native
implementation on both machines. The rejected workload cost less
because the native preflight avoids deleting and restoring nodes.
The latter comparison includes a specific rollback strategy.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.033 (0.031–0.041) | 0.012 (0.011–0.013) | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.032 (0.031–0.033) | 0.012 (0.011–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.032 (0.030–0.034) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 23.320 (21.587–37.368) | 6.285 (6.088–6.645) | 9.204 (8.833–12.860) | 5.839 (5.609–6.209) |
| 16 / 1 | 100.155 (94.199–371.430) | 21.921 (19.108–23.344) | 35.854 (34.011–274.795) | 16.334 (15.333–17.226) |
| 16 / 2 | 28.660 (26.957–33.278) | 32.503 (30.726–36.143) | 14.492 (13.991–14.763) | 26.000 (24.547–27.752) |
| 257 / 0 | 122.436 (118.668–175.350) | 35.469 (33.729–37.764) | 73.891 (72.830–76.906) | 29.044 (28.172–30.616) |
| 257 / 1 | 749.695 (737.676–799.425) | 310.100 (305.754–321.064) | 635.289 (629.631–640.046) | 311.840 (309.997–318.901) |
| 257 / 2 | 167.629 (163.116–192.622) | 509.806 (498.199–518.405) | 146.541 (144.768–148.023) | 511.883 (501.677–521.447) |
| 4099 / 0 | 1617.467 (1604.610–1789.880) | 646.924 (640.916–656.843) | 1464.800 (1456.288–1474.265) | 646.545 (641.788–650.322) |
| 4099 / 1 | 11832.775 (11724.179–11873.076) | 11222.992 (11186.602–11298.603) | 10245.103 (10221.198–10284.212) | 5169.572 (5151.175–5184.185) |
| 4099 / 2 | 2661.454 (2588.857–2707.468) | 18476.639 (18353.814–18616.845) | 2332.300 (2329.526–2339.230) | 8488.682 (8456.915–8519.789) |

### Wave 2 verification

The D05–D08 input digest was
`d54f2a14cfb9da1c058c0796b10a4d9773081826e91d947df1e8087e37c1ece8`.
Each host passed 103 tasks offline, with 473 passes and zero failures
or skips across 100 TestSuite runners. The four new runners contributed
13 cases. All four source and package consumers matched, as did the
5,600 and 108 maintained driver rows outside timing columns. Independent
contracts cover failed edits and record lifetimes. External comparisons
do not establish equivalence of allocation, rollback or handle semantics.

## D09

[Stable multiset construction](sorted_multiset.md) compares valid results
with Boost.Container
[flat_multiset](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/flat_set.hpp)
using the ordered_range constructor. Keys are (rank, stamp), ordered
by rank alone. Use n in 0, 16, 4099, 16385. At each i, case 0 supplies
(i,x), case 1 supplies (floor(i/8),x) with multiplicity 1+x mod 4,
case 2 supplies (floor(i/4),x) on the left and (floor(i/6),−1−x) on
the right. Prebuild input lists. Time construction through a compiler
barrier. Emit all resulting pairs in iteration order afterwards, with
space reserved for 8n+1 integers.

The Boost adapter expands case 1 or left-first merges case 2 inside
the timer into auxiliary storage reserved for 4n or 2n pairs. Its
ordered_range assumes sorted input. Mojo validates input and allocates
one red-black node per expanded element. Boost stores a contiguous array.
Neither the tree shape nor rejection behavior has an external comparison.

Both hosts matched 2,479,214 trace lines and 108 timing keys.
All three n=16385 construction medians were higher in Mojo. The ratio
was largest for a single expanded run, where Boost can copy a flat
array directly. The linear comparison bound says nothing about relative
allocation and pointer-linking costs.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.035 (0.034–0.035) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.033 (0.032–0.035) | 0.011 (0.010–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.034 (0.033–0.036) | 0.011 (0.011–0.013) | 0.020 (0.020–0.021) | 0.020 (0.010–0.021) |
| 16 / 0 | 0.402 (0.348–0.498) | 0.015 (0.014–0.017) | 0.180 (0.170–0.261) | 0.020 (0.020–0.030) |
| 16 / 1 | 1.037 (0.814–1.105) | 0.084 (0.056–0.104) | 0.451 (0.401–0.491) | 0.060 (0.050–0.070) |
| 16 / 2 | 0.747 (0.717–0.877) | 0.069 (0.062–0.077) | 0.350 (0.340–0.361) | 0.040 (0.040–0.050) |
| 4099 / 0 | 41.794 (40.839–42.686) | 1.218 (1.052–1.310) | 41.362 (40.621–65.298) | 0.821 (0.812–0.822) |
| 4099 / 1 | 109.677 (108.084–113.060) | 41.770 (40.730–44.904) | 122.464 (112.370–186.711) | 25.719 (25.028–26.049) |
| 4099 / 2 | 89.935 (86.859–93.628) | 51.305 (50.623–55.152) | 92.209 (91.589–94.913) | 27.741 (27.662–27.872) |
| 16385 / 0 | 206.138 (202.873–213.517) | 3.913 (3.888–3.965) | 200.142 (199.542–200.502) | 3.155 (3.135–3.175) |
| 16385 / 1 | 583.851 (578.812–590.519) | 164.330 (162.144–166.037) | 559.565 (557.502–563.751) | 130.638 (129.145–139.421) |
| 16385 / 2 | 477.713 (475.956–484.811) | 132.163 (129.441–143.333) | 474.266 (471.512–476.930) | 70.156 (69.665–72.199) |

## D10

[Flat-map batch upsert](flat_map_upsert.md) compares against sequential
[Boost.Container flat_map](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/flat_map.hpp)
insert_or_assign. Use n in 0, 16, 4099, 16385. Preload n entries with
(rank, stamp, value) = (2i, −1, −1−x). Prebuild n changes (k,i,x),
where k = 2i+1, floor(i/4) or 2i for cases 0, 1 or 2. Compare by rank.
Time one native batch, including consuming the input, or n sequential
Boost updates using a retained input vector. Emit the number added
and all resulting triples in order after timing. Reserve 6n+1 integers.
A native result requests exactly 24 bytes per entry here. Sequential
insertion can shift a quadratic number of bytes, while updating all
existing keys leaves Boost's storage intact. The bound on n limits
this adverse case. Boost does not cover rejection of unsorted batches.

Both hosts matched 2,790,810 trace lines and 108 timing keys on the
revised capacity check. Large n=16385 medians favored the native
batch in all three cases. Interleaved keys gave the largest gap.
This reflects the chosen merge versus sequential update algorithms.
Boost is making n independent searches and can shift the suffix at
each insertion. No conclusion follows about alternative batch APIs.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.015 (0.014–0.015) | 0.011 (0.010–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.015 (0.014–0.016) | 0.011 (0.010–0.011) | 0.020 (0.020–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.015 (0.014–0.016) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.105 (0.102–0.117) | 0.121 (0.119–0.124) | 0.100 (0.090–0.101) | 0.100 (0.100–0.120) |
| 16 / 1 | 0.061 (0.059–0.063) | 0.052 (0.051–0.056) | 0.060 (0.060–0.070) | 0.050 (0.040–0.050) |
| 16 / 2 | 0.077 (0.074–0.109) | 0.059 (0.058–0.060) | 0.080 (0.070–0.080) | 0.050 (0.040–0.050) |
| 4099 / 0 | 20.313 (19.542–52.299) | 1691.608 (1685.506–1700.356) | 15.544 (15.273–16.845) | 1124.758 (1055.864–1262.386) |
| 4099 / 1 | 11.970 (11.634–12.686) | 503.863 (495.565–517.590) | 10.325 (8.954–11.518) | 292.381 (285.771–298.441) |
| 4099 / 2 | 16.903 (16.727–18.413) | 120.478 (117.008–121.211) | 12.439 (12.409–12.679) | 92.350 (91.127–97.638) |
| 16385 / 0 | 86.315 (84.559–87.176) | 71382.128 (70958.009–71664.039) | 61.924 (61.583–71.188) | 17720.667 (17670.401–17749.941) |
| 16385 / 1 | 49.465 (48.816–51.178) | 18146.406 (18047.235–18189.913) | 40.942 (39.940–42.595) | 4299.941 (4291.177–4317.126) |
| 16385 / 2 | 72.484 (71.560–73.241) | 1087.743 (1082.952–1095.805) | 50.035 (49.926–50.486) | 437.320 (430.580–440.565) |

## D11

[Ordered map transfer](node_transfer.md) compares Boost.Container
[map](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/map.hpp)
extract and insert with a
[node_handle](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/node_handle.hpp).
The adapter uses equal default allocators. On conflict, reinsert the
returned node into the source. No payload reconstruction is needed.

Use n in 0, 16, 4099, 16385. At key i the left value is x, the right
value −1−x. Prebuild only left for case 0 or both for case 1. For case
2 exclude multiples of three on the left and keys congruent to one on
the right. In cases 0 and 1 transfer each key in ascending order from
left to right. In case 2 transfer x mod (n+1) from left to right when
bit 20 of x is set and from right to left otherwise.

Time n transfers, recording 1 for moved, 0 for missing or −1 for
conflict. After each transfer for n≤16 and after timing for all n,
emit each map's size and sorted key/value pairs, left first. Reserve
5n+1058 integers. The native small snapshots include temporary List
copies. Large cases use constant scratch per transfer. Native private
link and lifetime checks cover identity independently.

Both hosts matched 2,656,544 trace lines and 108 timing keys.
At n=16385 successful transfers took longer in Mojo. Conflict-only
and mixed transfer medians were lower in Mojo, which avoids extracting
a conflicting key. Intel conflict samples have considerable spread.
AddressSanitizer builds at `-O1 --sanitize address` passed 33 cases
per machine on this snapshot, covering node transfer, sorted multiset,
flat-map upsert, red-black tree, ordered collections, MultiIndex and
bulk replacement. The checks exercise selected paths only.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.032 (0.031–0.033) | 0.025 (0.023–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.032 (0.032–0.033) | 0.024 (0.023–0.025) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.032 (0.031–0.034) | 0.024 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 2.648 (2.622–2.786) | 0.981 (0.972–1.006) | 0.941 (0.931–0.952) | 0.450 (0.431–0.741) |
| 16 / 1 | 3.312 (3.290–10.476) | 2.083 (2.034–2.268) | 1.372 (1.362–1.392) | 0.871 (0.851–1.031) |
| 16 / 2 | 3.308 (3.090–3.672) | 1.727 (1.514–2.191) | 1.262 (1.182–1.472) | 0.872 (0.691–1.182) |
| 4099 / 0 | 201.279 (199.741–209.876) | 140.428 (136.073–150.318) | 242.155 (240.483–245.200) | 62.073 (61.933–62.284) |
| 4099 / 1 | 101.017 (100.582–101.854) | 444.271 (431.043–455.307) | 112.019 (108.724–116.045) | 288.816 (285.321–296.177) |
| 4099 / 2 | 241.417 (234.423–252.851) | 798.968 (782.574–811.290) | 255.456 (244.930–263.097) | 422.077 (414.165–424.621) |
| 16385 / 0 | 1111.704 (1092.836–1127.020) | 612.936 (598.610–643.843) | 1314.093 (1306.451–1331.620) | 273.723 (272.301–276.738) |
| 16385 / 1 | 1053.652 (472.736–1087.801) | 2410.313 (2404.575–2483.599) | 586.065 (583.461–590.120) | 1489.899 (1482.077–1493.434) |
| 16385 / 2 | 2746.289 (2702.498–2822.683) | 4268.696 (4235.865–4320.788) | 1367.614 (1348.756–1386.653) | 2189.445 (2182.975–2205.369) |

## D12

[HashMap retain](hash_retain.md) compares Boost.Unordered
[unordered_flat_map](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_flat_map.hpp)
erase_if followed by rehash(0). Compare removed count and contents.
Hash functions, capacity, tombstones and probe order differ. In
particular rehash can leave Boost in the same allocation.

Use the default sizes with four cases. Reserve n entries (8n for case
2), insert (i,x), then erase multiples of five. Time retain or both
Boost operations through a compiler barrier. Keep keys where
(i+x) mod 32 is below 32, 16, 1 or 0 respectively. Then emit removed
count, remaining count and retained (key,value) pairs in key order by
probing every original key. Reserve 2n+2 integers. Check native
tombstones independently. At n=65537, initial native slot counts are
262144 or 2097152 for the sparse case. The new table overlaps the
old one briefly and has the size specified in the contract.

Both hosts matched 1,876,626 trace lines and 144 timing keys.
The native medians were higher in all four cases at n=65537. The
sparse workload exposes the cost of scanning every allocated slot.
The engines differ in initial occupancy and growth policy, so this
measurement cannot isolate the predicate or the probing scheme.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.038 (0.037–0.039) | 0.019 (0.017–0.020) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.038 (0.036–0.039) | 0.018 (0.018–0.019) | 0.020 (0.020–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.038 (0.035–0.040) | 0.019 (0.018–0.020) | 0.030 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 3 | 0.038 (0.037–0.039) | 0.019 (0.017–0.020) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.208 (0.201–0.258) | 0.030 (0.028–0.033) | 0.080 (0.080–0.081) | 0.030 (0.030–0.031) |
| 16 / 1 | 0.158 (0.127–0.237) | 0.048 (0.042–0.089) | 0.070 (0.060–0.090) | 0.050 (0.040–0.070) |
| 16 / 2 | 0.334 (0.278–0.375) | 0.064 (0.052–0.091) | 0.110 (0.091–0.131) | 0.070 (0.050–0.080) |
| 16 / 3 | 0.092 (0.085–0.093) | 0.040 (0.037–0.055) | 0.040 (0.040–0.041) | 0.040 (0.030–0.040) |
| 4099 / 0 | 92.972 (91.224–100.093) | 36.103 (35.817–37.373) | 14.953 (14.762–136.036) | 26.830 (26.720–26.891) |
| 4099 / 1 | 109.632 (108.555–114.018) | 36.117 (34.189–38.174) | 36.325 (35.183–37.837) | 19.159 (18.598–21.402) |
| 4099 / 2 | 184.992 (183.181–200.213) | 10.699 (10.248–10.794) | 55.244 (54.272–55.975) | 9.344 (9.154–9.524) |
| 4099 / 3 | 54.853 (29.878–60.220) | 4.497 (4.468–4.517) | 5.839 (5.819–5.879) | 3.926 (3.916–3.946) |
| 65537 / 0 | 2119.675 (2054.240–2227.361) | 629.632 (624.538–664.197) | 744.133 (743.222–746.627) | 434.296 (433.785–437.210) |
| 65537 / 1 | 1911.180 (1872.579–1930.196) | 605.758 (595.227–620.540) | 741.319 (735.870–747.178) | 439.323 (437.280–471.812) |
| 65537 / 2 | 2754.641 (2712.454–3957.164) | 278.615 (276.657–287.738) | 1481.056 (1474.396–1492.713) | 208.574 (205.661–213.242) |
| 65537 / 3 | 438.373 (433.853–449.683) | 77.272 (77.132–83.786) | 388.856 (388.046–391.732) | 65.729 (65.529–67.151) |

### Wave 3 verification

The D09–D12 input digest was
`b8c05f4ea497bb98d77669a99b17509fc8bdb0220263293e492949d2306254a0`.
Both clean offline builds passed 107 tasks, with 486 passes and zero
failures or skips across 104 TestSuite runners on each host. The four
new runners contributed 13 cases. All four source and package consumers
and both maintained driver outputs (5,600 and 108 rows excluding
timings) matched. The suite includes earlier red-black tree and scalar
hash table clients after the shared changes. All four additions use
scalar algorithms.

## D13

[BitRank](bit_rank.md) compares valid set-bit counts to an adapter
that enumerates positions with find_first and find_next on a
[Boost.DynamicBitset](https://github.com/boostorg/dynamic_bitset/blob/6e5931fef13f0da404c5066918ce89e4736b8842/include/boost/dynamic_bitset/dynamic_bitset.hpp)
of uint64_t blocks. Use six cases. In each, prebuild n bits by setting
i when x mod 64 is below 1, 63 or 32 according to case mod 3.

For cases 0–2 time building the directory from transferred bits, or
enumeration into an initially empty vector. Then emit all prefix
counts for end 0 through n. For cases 3–5 build the same structures
but time n queries at end = (x >> 6) mod (n+1), followed by end n.
Include output writes into n+1 reserved integers in the query timer.
Boost uses lower_bound on the positions. Each native sample occupies
8 bytes per 512 bits plus one final Int. The adapter stores at least
eight bytes per set bit in addition to the bits. This is a result
model with a different preprocessing and memory tradeoff.

Both hosts matched 4,597,560 trace lines and 216 timing keys.
At n=65537 the native construction and query medians were lower on
both hosts at all three densities. The directory uses 130 samples
here and moves the original words into the index.
The position vector's construction cost depends
strongly on set density. This comparison concerns the enumeration
adapter, with no direct Boost rank directory in scope.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.041 (0.041–0.045) | 0.025 (0.024–0.025) | 0.030 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.042 (0.041–0.048) | 0.024 (0.023–0.025) | 0.030 (0.020–0.031) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.042 (0.041–0.042) | 0.025 (0.023–0.027) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 3 | 0.033 (0.032–0.034) | 0.024 (0.023–0.026) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 4 | 0.033 (0.032–0.034) | 0.025 (0.024–0.026) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 5 | 0.033 (0.032–0.035) | 0.024 (0.024–0.026) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.043 (0.041–0.044) | 0.026 (0.025–0.192) | 0.020 (0.020–0.030) | 0.020 (0.010–0.070) |
| 16 / 1 | 0.043 (0.041–0.044) | 0.143 (0.122–0.188) | 0.020 (0.020–0.031) | 0.070 (0.060–0.121) |
| 16 / 2 | 0.043 (0.042–0.044) | 0.093 (0.080–0.140) | 0.030 (0.020–0.030) | 0.060 (0.050–0.070) |
| 16 / 3 | 0.124 (0.114–0.160) | 0.097 (0.093–0.137) | 0.061 (0.060–0.070) | 0.030 (0.030–0.050) |
| 16 / 4 | 0.130 (0.116–0.165) | 0.199 (0.112–0.288) | 0.060 (0.050–0.081) | 0.070 (0.060–0.100) |
| 16 / 5 | 0.129 (0.120–0.142) | 0.162 (0.145–0.236) | 0.060 (0.060–0.081) | 0.060 (0.050–0.071) |
| 4099 / 0 | 0.083 (0.080–0.104) | 0.569 (0.458–0.661) | 0.030 (0.030–0.040) | 0.211 (0.201–0.251) |
| 4099 / 1 | 0.086 (0.081–0.114) | 23.710 (23.695–24.868) | 0.030 (0.030–0.041) | 8.753 (8.723–8.853) |
| 4099 / 2 | 0.098 (0.094–0.102) | 12.601 (12.452–15.150) | 0.040 (0.030–0.041) | 4.717 (4.667–5.088) |
| 4099 / 3 | 99.857 (90.905–108.280) | 191.582 (180.605–202.705) | 22.224 (21.713–23.966) | 61.844 (52.960–64.968) |
| 4099 / 4 | 109.856 (100.622–123.164) | 413.221 (411.551–491.743) | 22.824 (22.324–24.637) | 163.557 (162.655–168.996) |
| 4099 / 5 | 105.081 (90.736–110.879) | 384.846 (382.417–388.525) | 28.012 (26.670–29.224) | 147.312 (145.520–149.265) |
| 65537 / 0 | 0.679 (0.671–0.695) | 16.503 (15.718–16.934) | 0.270 (0.260–0.271) | 5.609 (5.158–6.009) |
| 65537 / 1 | 0.678 (0.665–0.708) | 795.068 (769.422–825.185) | 0.261 (0.260–0.290) | 232.581 (231.870–233.733) |
| 65537 / 2 | 0.682 (0.673–0.694) | 462.962 (408.303–538.096) | 0.271 (0.261–0.290) | 119.791 (119.380–151.488) |
| 65537 / 3 | 1758.135 (1739.622–1770.974) | 5540.155 (5510.450–5629.365) | 702.270 (700.788–717.143) | 2192.870 (2164.968–2262.776) |
| 65537 / 4 | 1757.740 (1683.757–1772.330) | 9510.603 (9487.718–9531.057) | 704.704 (699.686–709.572) | 3889.793 (3880.578–4064.156) |
| 65537 / 5 | 1746.701 (1583.530–1826.048) | 8757.485 (8622.636–9295.932) | 703.552 (700.047–712.616) | 3574.125 (3528.187–3967.289) |

## D14

[Bit selection](bit_select.md) uses the D13 sizes, six input density
cases and Boost.DynamicBitset revision with the D14 seed. In cases
0–2 enumerate set positions and in 3–5 use find_first_off and
find_next_off for clear positions. Append sentinel n. Given t
matching bits, time n requests for ordinal (x >> 6) mod (t+1),
writing results. Outside timing, also emit every ordinal 0 through t
including the sentinel. Reserve 2n+1 integers.

Construction is excluded. The adapter directly indexes its vector
of t+1 positions, while Mojo searches the existing directory with
no extra per-value array. These timings predate the constant-time
select directories. The Boost methods supply enumeration only.

Both hosts matched 6,896,808 trace lines and 216 timing keys.
The native query medians were higher in all six n=65537 cases.
Precomputing positions trades more storage on dense inputs for a
single indexed load. Sparse inputs may use fewer bytes in the
position list than in a full dense bitset and its rank directory.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.037 (0.036–0.038) | 0.024 (0.023–0.026) | 0.020 (0.020–0.020) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.037 (0.035–0.040) | 0.024 (0.023–0.025) | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.037 (0.036–0.038) | 0.024 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 3 | 0.037 (0.036–0.037) | 0.023 (0.022–0.025) | 0.020 (0.020–0.020) | 0.020 (0.010–0.021) |
| 0 / 4 | 0.037 (0.036–0.037) | 0.024 (0.022–0.025) | 0.020 (0.010–0.020) | 0.020 (0.020–0.020) |
| 0 / 5 | 0.037 (0.035–0.037) | 0.024 (0.023–0.026) | 0.020 (0.020–0.020) | 0.010 (0.010–0.020) |
| 16 / 0 | 0.356 (0.316–0.379) | 0.105 (0.101–0.110) | 0.110 (0.100–0.130) | 0.030 (0.030–0.040) |
| 16 / 1 | 0.345 (0.324–0.417) | 0.104 (0.099–0.106) | 0.120 (0.120–0.140) | 0.030 (0.030–0.040) |
| 16 / 2 | 0.323 (0.317–0.360) | 0.105 (0.102–0.107) | 0.120 (0.110–0.121) | 0.030 (0.030–0.040) |
| 16 / 3 | 0.382 (0.329–0.437) | 0.103 (0.099–0.107) | 0.130 (0.120–0.150) | 0.030 (0.030–0.040) |
| 16 / 4 | 0.321 (0.317–0.417) | 0.103 (0.099–0.111) | 0.100 (0.100–0.120) | 0.040 (0.030–0.040) |
| 16 / 5 | 0.331 (0.325–0.358) | 0.103 (0.102–0.107) | 0.120 (0.110–0.130) | 0.040 (0.030–0.040) |
| 4099 / 0 | 219.883 (209.067–230.750) | 18.739 (18.644–23.034) | 74.152 (71.498–75.644) | 5.318 (5.308–5.328) |
| 4099 / 1 | 316.055 (308.509–333.976) | 18.733 (18.607–18.929) | 123.396 (122.585–124.728) | 5.318 (5.308–5.328) |
| 4099 / 2 | 276.044 (272.535–280.114) | 18.764 (18.676–20.202) | 109.485 (107.662–111.138) | 5.318 (5.318–5.328) |
| 4099 / 3 | 332.299 (326.199–333.837) | 18.737 (18.542–18.920) | 128.494 (127.733–130.227) | 5.328 (5.318–5.338) |
| 4099 / 4 | 235.055 (210.809–241.608) | 18.779 (18.613–26.770) | 81.373 (71.418–83.376) | 5.328 (5.318–5.328) |
| 4099 / 5 | 297.321 (292.998–308.262) | 18.699 (18.587–22.919) | 116.095 (115.625–117.257) | 5.328 (5.318–6.931) |
| 65537 / 0 | 5347.662 (5323.953–5456.692) | 427.039 (424.963–435.005) | 2209.525 (2191.628–2224.237) | 128.074 (127.733–129.776) |
| 65537 / 1 | 6878.421 (6763.514–7014.494) | 301.678 (300.070–302.509) | 2891.344 (2881.830–2896.842) | 85.690 (85.569–88.383) |
| 65537 / 2 | 6401.401 (6341.099–6484.598) | 302.411 (299.173–318.754) | 2676.049 (2664.562–2687.146) | 85.799 (85.218–92.239) |
| 65537 / 3 | 7260.006 (7215.368–7940.373) | 301.031 (300.184–302.372) | 2995.662 (2988.561–3007.148) | 85.930 (85.740–87.622) |
| 65537 / 4 | 5778.515 (5683.346–5846.679) | 428.213 (426.103–437.119) | 2319.731 (2303.798–2331.078) | 128.854 (128.605–130.857) |
| 65537 / 5 | 6784.603 (6718.621–6934.053) | 300.101 (298.809–321.515) | 2770.882 (2763.210–2781.979) | 85.569 (85.269–92.499) |

## D15

[Bit range edits](bit_ranges.md) compare set(pos,len,true), reset(pos,len)
and flip(pos,len) on the D13 Boost.DynamicBitset revision with default
scalar native edits. The adapter skips empty edits. Use n in 0, 16,
4099, 16385. Begin with m=4n+1 clear bits. Set a=x mod (m+1),
z=(x >> 8) mod (m+1). For case 0 use [a,min(m,a+7)), for cases 1
and 2 use [min(a,z),max(a,z)). Apply set, reset or flip according to
(x >> 24) mod 3, except case 2 always flips. Time n edits and emit the
bit at min(lo,m−1) after each. At n≤16 include every bit after each
edit. Emit all bits after timing as well. Reserve 5n+1041 integers.

Both representations store ceil(m/64) words without growth. The native
bounds checks are timed. Only valid inputs are compared externally.

Both hosts matched 3,417,084 trace lines and 108 timing keys.
At n=16385 the scalar seven-bit workload had a lower median on AMD
and a higher median on Intel than the adapter. Both larger-window
cases cost more in scalar Mojo on both hosts. The comparison below
isolates the effect of explicit widths in Mojo.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.031 (0.030–0.032) | 0.024 (0.023–0.025) | 0.020 (0.010–0.020) | 0.011 (0.010–0.020) |
| 0 / 1 | 0.032 (0.031–0.033) | 0.023 (0.023–0.024) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.031 (0.030–0.033) | 0.024 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 2.109 (2.014–2.750) | 1.501 (1.430–1.549) | 0.861 (0.831–0.962) | 0.771 (0.721–0.792) |
| 16 / 1 | 2.075 (2.038–2.698) | 1.485 (1.434–1.567) | 0.871 (0.851–0.902) | 0.751 (0.721–0.791) |
| 16 / 2 | 1.999 (1.956–2.027) | 1.432 (1.416–1.519) | 0.921 (0.921–0.931) | 0.751 (0.741–0.772) |
| 4099 / 0 | 87.162 (83.685–89.517) | 75.742 (66.040–80.386) | 32.750 (32.480–33.100) | 31.677 (31.337–34.352) |
| 4099 / 1 | 286.983 (285.561–303.902) | 195.206 (191.733–196.212) | 142.905 (142.124–146.280) | 77.407 (76.266–79.219) |
| 4099 / 2 | 278.650 (276.091–283.857) | 223.255 (208.318–237.335) | 140.451 (139.450–143.767) | 92.179 (90.516–100.021) |
| 16385 / 0 | 395.953 (374.195–425.720) | 323.069 (319.208–337.030) | 161.033 (159.942–162.215) | 195.044 (194.424–199.030) |
| 16385 / 1 | 4471.210 (4419.442–4548.367) | 1185.103 (1171.349–1196.616) | 1437.119 (1428.126–1442.567) | 639.064 (628.478–644.583) |
| 16385 / 2 | 4250.799 (4230.946–4266.377) | 1568.755 (1560.957–1588.206) | 1403.479 (1398.481–1412.272) | 764.023 (762.121–769.591) |

### D15 scalar and SIMD measurements

Reproduce the native-only experiment with the flags, processors and
affinity above. The scratch copy in `experiments/D15/tooling/ranges.mojo`
has the same edit kernels as the formatted library. Use
`widths.mojo --verify` to check all words against single-bit operations
for the 3,264 reset, set and flip fixtures described in the contract.
Both hosts passed widths 1, 2, 4 and 8. The measured target widths
for UInt64 were 4 (Intel) and 8 (AMD).

For timing, loop over n = 0, 1, 7, 9, 16, 63, 512, 4099, 65537,
then word offsets 0, 1, 3, operations 0 reset, 1 set, 2 flip, and
samples −2 through 8. Allocate n+offset+3 words. Advance the recurrence
from seed 1501 once per word, using all 64 bits. Start at offset×64+13
and edit 64n bits. Vary width order by cycling 1, 2, 4, 8 with
the first lane advanced by sample+2 positions. Before timing, copy
the same initial bitset and compute a scalar result. Repeat the
non-inlined edit max(9, floor(32768/max(1,n))) rounded up to odd
times, then consume the bitset through a compiler barrier. This makes
the expected result one scalar edit even for toggles. Compare all
words after timing. This measures repeated edits to a warm window,
including idempotent stores. Allocation and validation are excluded.
There is no scratch buffer in the edit itself.

Keep 2,916 rows per host after two warmups per combination. For
n in 63, 512, 4099, 65537, all three wider choices lowered medians
by more than 5% relative to scalar at each operation and offset on
each host. This is a descriptive threshold. Short edits can cost
more at every wider choice. Retain the scalar default and offer
explicit widths for longer ranges. The following tables use offset
zero and show median nanoseconds per edit with minimum–maximum.
Divide raw nanoseconds by iteration count at full precision.
Round only the final values to two decimals. An earlier six-digit
intermediate affected four scalar cells at n = 65,537 by less
than 0.05 ns per edit. The threshold check is unchanged.

#### intel

| n / operation | scalar | 2 lanes | 4 lanes | 8 lanes |
|---|---:|---:|---:|---:|
| 1 / 0 | 2.56 (2.55–2.70) | 2.95 (2.95–3.31) | 3.34 (3.24–3.34) | 3.17 (3.14–3.34) |
| 1 / 1 | 2.56 (2.55–2.79) | 2.95 (2.95–3.66) | 3.15 (3.14–3.21) | 3.15 (3.14–3.75) |
| 1 / 2 | 2.56 (2.55–2.63) | 2.95 (2.76–3.04) | 3.15 (3.14–3.16) | 3.14 (3.14–4.24) |
| 16 / 0 | 4.41 (4.35–6.08) | 4.34 (4.29–4.43) | 4.74 (4.70–4.93) | 5.05 (5.01–5.45) |
| 16 / 1 | 4.02 (3.94–5.40) | 4.17 (4.15–4.44) | 4.55 (4.50–4.75) | 5.09 (4.84–7.45) |
| 16 / 2 | 4.93 (4.73–5.15) | 4.12 (3.95–4.88) | 4.03 (3.96–4.12) | 4.74 (4.59–5.69) |
| 512 / 0 | 77.42 (77.26–77.63) | 23.22 (23.06–23.51) | 24.34 (23.31–25.08) | 24.89 (23.97–27.69) |
| 512 / 1 | 77.54 (76.91–77.72) | 23.23 (23.05–24.57) | 24.23 (23.45–24.37) | 24.66 (23.95–27.71) |
| 512 / 2 | 86.22 (86.00–86.42) | 57.52 (57.40–58.29) | 45.05 (44.88–45.18) | 45.35 (45.23–45.46) |
| 65537 / 0 | 9246.89 (9226.33–9606.11) | 6301.67 (5922.78–6558.00) | 6106.44 (5983.11–6338.44) | 6177.89 (6031.67–7676.67) |
| 65537 / 1 | 9261.89 (9231.44–9600.78) | 6024.89 (5955.78–6493.00) | 6088.33 (5979.00–6266.44) | 6037.00 (5762.11–6423.78) |
| 65537 / 2 | 12685.44 (12578.56–13141.78) | 9293.11 (9148.44–9673.89) | 7557.11 (7496.67–7715.11) | 7542.78 (7476.56–8481.89) |

#### amd

| n / operation | scalar | 2 lanes | 4 lanes | 8 lanes |
|---|---:|---:|---:|---:|
| 1 / 0 | 2.41 (2.41–2.42) | 3.33 (3.33–3.36) | 3.52 (3.52–3.55) | 2.97 (2.97–2.97) |
| 1 / 1 | 2.41 (2.41–2.44) | 2.97 (2.97–2.97) | 2.97 (2.96–3.15) | 2.97 (2.96–2.97) |
| 1 / 2 | 2.41 (2.41–2.47) | 3.55 (3.52–3.89) | 3.71 (3.70–4.08) | 2.97 (2.97–2.97) |
| 16 / 0 | 4.72 (4.71–4.72) | 4.27 (4.26–4.27) | 4.70 (4.70–5.01) | 5.53 (5.53–5.55) |
| 16 / 1 | 4.42 (4.40–4.93) | 4.19 (4.19–4.19) | 4.60 (4.60–4.61) | 5.51 (5.50–5.52) |
| 16 / 2 | 5.01 (5.01–5.03) | 4.27 (4.26–4.64) | 4.27 (4.26–4.64) | 10.39 (4.80–10.76) |
| 512 / 0 | 106.17 (105.69–106.17) | 23.42 (23.26–23.42) | 23.88 (23.72–24.03) | 24.05 (24.03–24.18) |
| 512 / 1 | 103.08 (102.92–103.23) | 23.42 (23.26–23.43) | 23.88 (23.72–23.89) | 24.20 (24.18–24.20) |
| 512 / 2 | 106.15 (106.02–106.46) | 66.09 (65.94–66.42) | 30.66 (30.35–30.82) | 21.58 (20.95–21.88) |
| 65537 / 0 | 12195.00 (12137.22–12286.33) | 2373.67 (2371.33–2377.00) | 2372.44 (2369.11–2379.11) | 2371.33 (2370.22–2517.11) |
| 65537 / 1 | 12141.67 (12138.33–12201.67) | 2372.56 (2371.44–2385.78) | 2372.56 (2370.33–2385.78) | 2371.44 (2370.22–2373.56) |
| 65537 / 2 | 12411.00 (12270.67–12449.89) | 6285.00 (6271.67–6440.89) | 4080.67 (4017.22–4214.11) | 2783.11 (2725.22–2819.89) |

## D16

[Block import and export](bit_blocks.md) compare from_block_range and
to_block_range on the D13 Boost.DynamicBitset revision. Use n in
0, 16, 4099, 16385 and six cases. Form n words using consecutive
x values for the low half and the reversed sequence for the high
half. Use 64n bits for cases 0 and 1. In cases 2–5 remove the highest
1+(first x mod 63) bits and zero this padding, with zero blocks
always empty. Cases 4 and 5 reverse each numeric word for MSB-first
input. The external adapter uses a scalar 64-step bit loop for this
conversion. A bit-order conversion is outside the Boost operation.

Even cases time copying import including conversion and Boost
destination construction, odd cases time allocating export in the
original order from an already imported set. Outside timing, emit
the logical size followed by low then high 32-bit halves of each
exported word. For import cases export in LSB-first order. Reserve
2n+1 integers. Mojo allocates an exact-length result independently
of spare input capacity, Boost imports into a sized bitset and
exports into a reserved vector. Malformed input checks are native.

Each host matched all 2,706,528 trace lines and 216 timing keys.
The native medians are lower for all six 16,385-word fixtures.
The copying and initialization paths differ, especially for the
adapter's MSB reversal and vector push loop. These figures describe
the complete adapters. They do not isolate elementary word operations.


| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.022 (0.020–0.050) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.018–0.021) | 0.011 (0.010–0.011) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.022 (0.021–0.041) | 0.011 (0.011–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 3 | 0.020 (0.019–0.021) | 0.011 (0.010–0.011) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 4 | 0.021 (0.020–0.022) | 0.011 (0.011–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.021) |
| 0 / 5 | 0.020 (0.019–0.021) | 0.010 (0.010–0.012) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.027 (0.026–0.028) | 0.015 (0.015–0.018) | 0.030 (0.020–0.030) | 0.020 (0.020–0.020) |
| 16 / 1 | 0.025 (0.025–0.027) | 0.014 (0.013–0.014) | 0.030 (0.020–0.030) | 0.020 (0.020–0.030) |
| 16 / 2 | 0.027 (0.026–0.028) | 0.020 (0.019–0.024) | 0.030 (0.020–0.030) | 0.030 (0.020–0.030) |
| 16 / 3 | 0.025 (0.025–0.026) | 0.014 (0.013–0.015) | 0.020 (0.020–0.030) | 0.020 (0.020–0.030) |
| 16 / 4 | 0.030 (0.029–0.031) | 0.173 (0.171–0.177) | 0.030 (0.030–0.031) | 0.260 (0.250–0.261) |
| 16 / 5 | 0.029 (0.027–0.033) | 0.171 (0.168–0.175) | 0.030 (0.020–0.030) | 0.210 (0.200–0.221) |
| 4099 / 0 | 0.570 (0.536–1.309) | 10.916 (9.330–11.930) | 0.261 (0.250–72.760) | 3.455 (3.415–3.475) |
| 4099 / 1 | 0.632 (0.604–0.734) | 5.651 (5.525–5.906) | 0.271 (0.260–0.291) | 4.106 (4.076–4.136) |
| 4099 / 2 | 0.520 (0.483–0.567) | 9.578 (9.241–10.964) | 0.291 (0.281–0.310) | 3.485 (3.416–3.486) |
| 4099 / 3 | 0.569 (0.540–0.609) | 5.409 (5.235–5.530) | 0.280 (0.260–0.290) | 4.136 (4.076–4.147) |
| 4099 / 4 | 1.399 (1.381–1.747) | 47.506 (47.464–48.035) | 1.212 (1.212–1.231) | 62.014 (61.452–62.134) |
| 4099 / 5 | 1.272 (1.227–1.389) | 44.852 (43.417–45.110) | 1.212 (1.212–1.222) | 48.994 (48.844–49.144) |
| 16385 / 0 | 1.995 (1.817–2.193) | 40.910 (39.570–42.446) | 0.981 (0.921–7.601) | 15.233 (15.173–15.334) |
| 16385 / 1 | 1.926 (1.823–1.985) | 22.496 (22.023–23.987) | 1.202 (1.141–2.103) | 15.384 (15.303–15.474) |
| 16385 / 2 | 1.984 (1.789–2.076) | 40.814 (40.366–42.956) | 1.092 (1.081–1.111) | 15.323 (15.273–15.403) |
| 16385 / 3 | 1.900 (1.805–2.179) | 22.442 (21.712–23.685) | 1.172 (1.142–1.882) | 15.273 (15.133–15.393) |
| 16385 / 4 | 4.670 (4.659–5.207) | 193.345 (192.346–193.534) | 4.687 (4.667–4.907) | 247.964 (247.063–249.907) |
| 16385 / 5 | 4.653 (4.620–4.972) | 179.963 (174.439–194.378) | 4.687 (4.667–9.164) | 194.984 (194.714–195.846) |

### Indexed cache check and review of waves 1–4

Replay a capacity-four D01 cache over D06 windows in a D10 flat
map. Insert 17 pages by sorted batch, key (p div 4,p mod 4).
Each page occupies 65 words in LSB-first order, with bit
p+17j set whenever below 4,099. Set the first padding bit of page 16.
Look up one exact window, check for one row, import via D16, then
move into D13 on a miss before insertion. On hits touch and borrow.
Check each eviction and the key sequence against a four-element List.
Exclude that oracle and diagnostic snapshots from page counts.

Run 65,536 requests starting at i=0 per stream with seed 1602 reset
each time, advancing x even on failures. At multiples of 97 alternate
pages 16 and 17 starting with 16, rejecting bad padding or a missing
page without changing order. Otherwise use p = i mod 16 for cyclic,
x mod 16 for random, and the same reduced mod 3 if (x >> 8) mod 16
is nonzero for concentrated traffic. Check rank at t = (x >> 8)
mod 4100 against max(0,t−p+16) div 17. Check select at k = (x >> 14)
mod 250 against min(4099,p+17k).

On both hosts the package consumer reported these counts. Measure logical
page writes by summing initialized words and rank samples at each
load. Check the two List capacities as well. Each miss requested
65 UInt64 and 10 Int slots in two independent buffers. Live payload
after a request is at most 2,400 bytes, with up to 600 additional
bytes during a replacement. No page data is copied on a hit.
This accounting excludes the source table, headers, cache metadata,
allocator rounding and physical memory traffic.

| Stream | Hits | Loads | Rejections | Page buffers requested | Payload bytes written |
|---|---:|---:|---:|---:|---:|
| Cyclic | 0 | 64,860 | 676 | 129,720 | 38,916,000 |
| Random | 16,366 | 48,494 | 676 | 96,988 | 29,096,400 |
| Concentrated | 60,987 | 3,873 | 676 | 7,746 | 2,323,800 |

The cyclic case gets no reuse. A caller that can already retain
the immutable directories should avoid rebuilding them per request.
The measured limits also favor borrowing large values. A copy on a
cache hit would duplicate both buffers. Keep select as a space-saving
operation with bounded word scanning. Keep SIMD range changes opt-in
given the short-window measurements. The review found no reason to
expand these sixteen APIs before the histogram and graph work.
Remaining release risks include hash collision costs, allocator
failure behavior and the absence of ARM validation.

### Wave 4 verification

The D13–D16 build input digest was
`40916d70591ef81e4537136a2c62cdf89e63f2a5a7c8c560d3a7cce67dab9c6f`.
Both clean offline builds passed 111 tasks with 498 passes, zero
failures and zero skips in 108 TestSuite runners per host. The
four new runners contributed 12 cases. All four examples matched
separate package consumers. Both maintained drivers agreed across
5,600 and 108 rows excluding timing fields. AddressSanitizer passed
20 cases in the four new and two existing bitset runners on each host.

## D17

[Integer bins](integer_histogram.md) compare Boost.Histogram
[axis::integer](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/axis/integer.hpp)
with signed 64-bit inputs on [−128,129). The external histogram uses
vector<uint64_t> storage. Boost subtracts before converting and uses
a smaller index type, so extreme signed differences are tested only
in Mojo.

Prebuild 259 zero counts. For case 0 use k=(x mod 257)−128, for
case 1 use k=(x mod 2049)−1024, and for case 2 use k=0 unless
x mod 16 is zero, then k=((x >> 8) mod 257)−128. Time n index
queries, writes of those indices and fills with increment (x >> 16)
mod 8. Emit all 259 counts including flows in ascending bin order
after timing. Reserve n+259 integers. No batch buffer is required.

The 2,332,836 trace lines and 108 timing keys matched per host.
At 65,537 observations, the native path has lower medians for each
case on both CPUs. The wide range with frequent out-of-bounds
coordinates is the slowest case for both adapters. These timings
include writing one index per query and classifying again on fill.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.039 (0.033–0.048) | 0.011 (0.009–0.012) | 0.020 (0.010–0.021) | 0.010 (0.010–0.020) |
| 0 / 1 | 0.039 (0.038–0.040) | 0.011 (0.010–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.039 (0.038–0.041) | 0.011 (0.010–0.012) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.115 (0.114–0.119) | 0.049 (0.046–0.052) | 0.050 (0.040–0.050) | 0.050 (0.040–0.051) |
| 16 / 1 | 0.155 (0.102–0.227) | 0.080 (0.043–0.144) | 0.080 (0.060–0.090) | 0.050 (0.040–0.071) |
| 16 / 2 | 0.105 (0.085–0.165) | 0.042 (0.037–0.045) | 0.051 (0.030–0.081) | 0.050 (0.040–0.060) |
| 4099 / 0 | 15.116 (14.941–15.507) | 9.031 (8.972–9.096) | 8.303 (8.293–8.323) | 8.292 (8.252–8.313) |
| 4099 / 1 | 56.605 (55.648–73.924) | 28.648 (24.352–34.215) | 13.220 (12.039–17.236) | 9.524 (8.974–10.175) |
| 4099 / 2 | 14.803 (14.246–293.064) | 7.575 (7.498–7.713) | 8.603 (8.233–9.053) | 9.174 (8.753–9.374) |
| 65537 / 0 | 107.361 (106.842–120.668) | 205.643 (203.813–232.263) | 132.951 (132.741–134.483) | 176.897 (176.266–189.657) |
| 65537 / 1 | 431.938 (431.119–434.335) | 608.920 (603.309–631.309) | 401.666 (399.823–416.750) | 466.084 (463.500–468.157) |
| 65537 / 2 | 104.183 (103.029–113.962) | 180.257 (176.810–196.784) | 144.709 (142.715–147.182) | 191.990 (190.508–193.182) |

## D18

[Weighted bins](weighted_histogram.md) use the D17 Boost.Histogram
revision with
[axis::variable](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/axis/variable.hpp)
and [weighted_sum](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/accumulators/weighted_sum.hpp)
via make_weighted_histogram. Prebuild two histograms with 258 edges
(2i + i mod 2)/2. Use coordinate (x mod 2088)/8 − 2, replaced by
0.25 in case 1 if x mod 16 is nonzero, and weight
((x >> 16) mod 257)/16 − 8. Time n fills into the first histogram
in cases 0 and 1. In case 2 prefill by alternating between the two,
starting on the first, then time only the merge into the first.

Emit each bin of the first histogram, both flows included, in order
after timing. Multiply weight sums by 16 and square sums by 256.
These are exact small integers on this dyadic domain. Reserve 518
integers. Native accumulators use four doubles per bin, including
two error terms, and merge through a replacement buffer. Boost uses
two with ordinary addition. Independent tests cover cancellation
and failure handling beyond this matched subset.

Each host matched all 68,508 trace lines and 108 timing keys.
At n = 65,537 case 0 has a lower native median on Intel and a
higher one on AMD. The concentrated fills and fixed-size merge
have higher native medians on both CPUs. The native operation
checks finiteness, preserves correction terms and prepares
for rollback.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.015 (0.014–0.015) | 0.025 (0.024–0.026) | 0.020 (0.020–0.021) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.014 (0.014–0.015) | 0.025 (0.024–0.026) | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 0 / 2 | 1.207 (1.204–1.221) | 0.332 (0.319–0.347) | 1.202 (1.192–1.662) | 0.160 (0.160–0.171) |
| 16 / 0 | 0.476 (0.434–0.524) | 0.379 (0.258–0.554) | 0.410 (0.380–0.500) | 0.140 (0.110–0.221) |
| 16 / 1 | 0.458 (0.450–0.470) | 0.208 (0.151–0.253) | 0.370 (0.350–0.381) | 0.110 (0.090–0.121) |
| 16 / 2 | 1.215 (1.207–1.229) | 0.330 (0.308–0.334) | 1.202 (1.192–1.232) | 0.160 (0.150–0.171) |
| 4099 / 0 | 207.548 (203.568–222.515) | 320.932 (317.139–360.384) | 163.336 (160.903–388.006) | 111.148 (110.016–112.760) |
| 4099 / 1 | 119.674 (119.190–126.879) | 46.250 (44.692–48.440) | 93.611 (92.820–128.223) | 21.813 (21.383–22.855) |
| 4099 / 2 | 1.224 (1.215–1.334) | 0.326 (0.307–0.338) | 1.202 (1.202–1.272) | 0.150 (0.150–0.160) |
| 65537 / 0 | 3383.488 (3371.177–3408.011) | 5161.852 (5088.637–5218.744) | 2846.908 (2844.133–2850.623) | 2078.458 (2067.281–2090.646) |
| 65537 / 1 | 1955.024 (1932.592–4361.822) | 784.913 (775.900–844.858) | 1499.834 (1498.102–1503.169) | 366.073 (363.569–385.883) |
| 65537 / 2 | 2.926 (2.808–3.184) | 0.356 (0.336–0.374) | 1.222 (1.212–1.222) | 0.191 (0.150–0.201) |

## D19

[Per-bin profiles](profile_histogram.md) use the D17 Boost.Histogram
revision, make_profile with variable edges 0 through 256 and the
[mean accumulator](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/accumulators/mean.hpp).
Let k = (x mod 260) − 2. In case 2 replace k by zero if x mod 16
is nonzero. Put c = 2 + clamp(k,−1,256). Sample c+0.5 at k in
the first histogram and, in cases 1 and 2, c−0.5 in the second.
Time just the n fills for case 0 or the single merge after filling
for cases 1 and 2. Initialize both tables before the fills.

After timing emit count, mean if nonempty, and sample variance if
count exceeds one, per bin including flows from low to high. Encode
each Float64 by its signed 64-bit bit pattern. Reserve 774 integers.
Constant samples per shard and equal counts allow an exact check
of the merge correction and final division. General unequal merges,
roundoff, nonfinite results and atomic rejection use separate native
models. Boost stores three doubles per bin. Native bins store one
count and four doubles, and merge uses an independent output buffer.

The 60,336 trace lines and 108 timing keys matched on each host.
At n=65,537 the native fill median is lower on Intel and higher
on AMD. Both merge workloads have higher native medians on both
CPUs. Each merge scans exactly 258 bins, some of which can be
empty depending on the distribution. No general speedup follows.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.014 (0.014–0.015) | 0.025 (0.023–0.028) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 1.709 (1.706–1.808) | 0.388 (0.367–0.402) | 1.172 (1.171–1.182) | 0.160 (0.150–0.161) |
| 0 / 2 | 1.715 (1.699–1.751) | 0.382 (0.370–0.399) | 1.172 (1.162–1.182) | 0.151 (0.150–0.161) |
| 16 / 0 | 0.518 (0.499–0.531) | 0.383 (0.285–0.417) | 0.451 (0.421–0.471) | 0.121 (0.100–0.200) |
| 16 / 1 | 1.854 (1.832–1.884) | 0.670 (0.574–0.758) | 1.302 (1.292–1.312) | 0.200 (0.180–0.221) |
| 16 / 2 | 1.742 (1.719–1.827) | 0.431 (0.380–0.502) | 1.202 (1.182–1.212) | 0.171 (0.160–0.181) |
| 4099 / 0 | 266.784 (264.510–288.244) | 312.565 (311.429–330.494) | 240.954 (239.963–251.059) | 113.321 (112.370–117.107) |
| 4099 / 1 | 3.479 (3.437–3.775) | 0.812 (0.772–0.838) | 3.606 (3.596–3.626) | 0.410 (0.390–0.421) |
| 4099 / 2 | 2.220 (2.163–2.361) | 0.468 (0.420–0.559) | 1.673 (1.662–1.692) | 0.240 (0.210–0.261) |
| 65537 / 0 | 4401.807 (4370.222–4438.704) | 5042.355 (5028.440–5069.666) | 4173.861 (4156.135–4187.542) | 2063.024 (2051.016–2099.970) |
| 65537 / 1 | 3.514 (3.462–8.010) | 0.836 (0.821–0.853) | 3.645 (3.616–4.096) | 0.391 (0.390–0.420) |
| 65537 / 2 | 4.963 (4.890–5.106) | 0.474 (0.447–0.481) | 1.703 (1.702–1.843) | 0.230 (0.201–0.240) |

## D20

[Regular rebinning](rebinned_histogram.md) compares Boost.Histogram
[reduce with rebin](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/reduce.hpp)
and [regular axis](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/axis/regular.hpp).
Use n+4 unit bins starting at 0, with underflow 7 and overflow 11.
Bin i receives x mod 256 from input i for i below n or 1+(i mod 19)
for the last four. Set counts directly in Boost's UInt64 vector,
use midpoint fills in Mojo. Time only the new histogram construction,
factor 2, 3 or 4 in cases 0, 1 or 2. Both retain flows and move an
incomplete group to overflow. Emit counts in increasing order with
flows after timing. Reserve n+6 integers. The result requires one
counter per output bin and two flow counts. Native tests cover other
policies, checked additions and classification of real coordinates.

All 830,566 trace lines and 108 timing keys matched per host.
At n = 65,537 the native medians are lower on Intel for all
three factors and on AMD for factors 2 and 4. For factor 3
on AMD the medians are within 1% with overlapping ranges.
The fixed integer grouping and the general reduce operation
differ in setup.
The comparison covers one regular axis, full groups, retained flows
and routing leftovers to overflow.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.027 (0.025–0.036) | 0.030 (0.029–0.031) | 0.031 (0.030–0.050) | 0.040 (0.040–0.080) |
| 0 / 1 | 0.036 (0.025–0.039) | 0.026 (0.024–0.027) | 0.030 (0.030–0.041) | 0.040 (0.040–0.050) |
| 0 / 2 | 0.026 (0.024–0.038) | 0.026 (0.025–0.030) | 0.040 (0.030–0.050) | 0.040 (0.040–0.051) |
| 16 / 0 | 0.044 (0.042–0.047) | 0.046 (0.043–0.054) | 0.050 (0.040–0.060) | 0.060 (0.060–0.090) |
| 16 / 1 | 0.045 (0.043–0.047) | 0.045 (0.044–0.047) | 0.050 (0.050–0.060) | 0.060 (0.060–0.070) |
| 16 / 2 | 0.045 (0.044–0.048) | 0.047 (0.045–0.058) | 0.050 (0.040–0.070) | 0.060 (0.060–0.060) |
| 4099 / 0 | 5.217 (5.176–5.702) | 10.340 (9.611–13.125) | 5.919 (5.819–5.999) | 6.320 (6.280–6.519) |
| 4099 / 1 | 5.612 (5.573–5.827) | 8.854 (8.464–11.073) | 5.809 (5.648–77.827) | 6.039 (5.989–6.149) |
| 4099 / 2 | 5.195 (5.160–6.808) | 7.265 (7.104–9.867) | 5.098 (5.017–5.168) | 5.789 (5.738–5.829) |
| 65537 / 0 | 84.874 (83.923–85.513) | 162.160 (160.245–167.880) | 95.664 (95.214–98.168) | 100.311 (97.487–104.948) |
| 65537 / 1 | 83.952 (82.394–92.986) | 135.710 (133.960–149.967) | 93.361 (92.810–95.234) | 92.981 (89.826–126.581) |
| 65537 / 2 | 83.043 (82.658–89.124) | 121.681 (120.579–134.200) | 82.725 (82.304–83.015) | 85.890 (85.630–88.344) |

### Wave 5 verification

The D17–D20 build input digest was
`ff4b8ce89c444c9a7021e396672c89152dce0a3996bb072cbe9a775e0c0e9a78`.
Both clean offline builds passed 115 tasks with 511 passes, zero
failures and zero skips in 112 TestSuite runners per host. The
four additions contributed 13 cases. All four examples matched
separate package consumers. Both maintained drivers agreed across
5,600 and 108 rows excluding timing fields. The original regular
and variable histogram tests passed with the shared classifier
changes. All new operations are scalar.

## D21

[Dense grids](dense_histogram_2d.md) compare D17 integer axes in
[Boost.Histogram](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/histogram.hpp)
with vector storage of UInt64. Cases 0–2 use R×C regular grids
32×48, 257×31 and 16×16 respectively, with unit bins starting at
zero. Prebuild a zero table. For each x let a = (x mod (R+4)) − 2
and b = ((x >> 12) mod (C+4)) − 2. In case 2 set a=b=0 unless
x mod 16 is zero. Use increment (x >> 24) mod 17. This recipe
also applies to D22–24 with their respective seeds.

Time n fills. After timing emit the entire logical grid including
both flows on each axis with the column index varying fastest,
independent of physical layout. Reserve 8,547 integers. Each dense
table stores eight bytes per physical cell excluding headers.
Native tests handle overflow and layout rejection.

Both hosts matched all 465,256 trace lines and 108 timing keys.
At 65,537 fills the native medians were lower on both dispersed
workloads and higher on the concentrated case on both machines.
The layout and the cost of checking UInt64 headroom differ.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.014 (0.014–0.146) | 0.012 (0.011–0.015) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.078 (0.068–0.091) | 0.012 (0.011–0.013) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.014 (0.014–0.015) | 0.012 (0.011–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.076 (0.067–0.097) | 0.192 (0.112–0.215) | 0.070 (0.060–0.080) | 0.070 (0.060–0.150) |
| 16 / 1 | 0.150 (0.107–0.182) | 0.133 (0.093–0.159) | 0.070 (0.070–0.071) | 0.070 (0.060–0.091) |
| 16 / 2 | 0.086 (0.073–0.107) | 0.052 (0.042–0.090) | 0.070 (0.060–0.100) | 0.050 (0.040–0.080) |
| 4099 / 0 | 23.112 (22.523–23.502) | 25.335 (24.625–25.843) | 11.888 (11.858–11.898) | 12.259 (12.038–16.014) |
| 4099 / 1 | 20.703 (20.253–20.928) | 23.140 (22.982–23.859) | 12.198 (12.178–12.209) | 12.269 (12.128–12.549) |
| 4099 / 2 | 19.633 (19.332–19.995) | 9.609 (9.335–9.931) | 12.128 (11.978–12.389) | 9.885 (9.555–10.036) |
| 65537 / 0 | 361.480 (358.461–379.663) | 427.879 (421.373–458.657) | 190.267 (189.636–192.311) | 280.554 (277.579–289.256) |
| 65537 / 1 | 327.277 (322.260–357.762) | 373.436 (369.125–400.526) | 195.635 (194.984–197.538) | 237.970 (236.136–270.659) |
| 65537 / 2 | 317.127 (310.694–329.283) | 154.538 (153.030–158.606) | 194.383 (193.502–196.206) | 163.937 (163.356–166.561) |

## D22

[Sparse grids](sparse_histogram_2d.md) use D21's replay with the
[Boost storage adaptor](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/storage_adaptor.hpp)
over [Boost.Unordered](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_map.hpp)
unordered_map from size_t to UInt64. When (x >> 8) mod 4 is zero
replace the fill with a logical zero assignment at (a,b), clamping
each index to its nearest flow if necessary. Time n edits from
empty, including storage growth. Emit and reserve as for D21.

Compare counts only. The external adaptor uses a flattened key.
A zero-weight addition may leave physical storage there. Native
occupied iteration, reclamation and axes whose product exceeds
the index range are checked independently.

All 465,256 trace lines and 108 timing keys matched on both
hosts. At 65,537 edits the native tuple-key table had higher
median times in all three cases on both CPUs. A sparse format
can save cells for a wide domain but adds lookup overhead.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.015 (0.014–0.016) | 0.012 (0.011–0.016) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.015 (0.014–0.015) | 0.012 (0.011–0.016) | 0.020 (0.010–0.020) | 0.011 (0.010–0.020) |
| 0 / 2 | 0.015 (0.015–0.016) | 0.012 (0.011–0.017) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.457 (0.305–0.852) | 0.190 (0.138–0.426) | 0.340 (0.220–0.631) | 0.280 (0.151–0.560) |
| 16 / 1 | 0.534 (0.303–0.579) | 0.244 (0.153–0.293) | 0.410 (0.280–0.440) | 0.300 (0.160–0.441) |
| 16 / 2 | 0.262 (0.232–0.294) | 0.112 (0.092–0.135) | 0.231 (0.200–0.250) | 0.111 (0.100–0.131) |
| 4099 / 0 | 144.311 (142.184–148.058) | 93.407 (92.085–97.001) | 107.513 (105.529–111.338) | 72.950 (70.246–73.641) |
| 4099 / 1 | 162.457 (161.243–168.918) | 115.910 (113.691–117.772) | 131.949 (129.465–134.783) | 97.437 (95.495–101.113) |
| 4099 / 2 | 65.911 (62.921–67.064) | 28.295 (27.492–28.683) | 51.898 (49.485–52.909) | 26.159 (25.839–26.730) |
| 65537 / 0 | 1790.145 (1773.104–1821.484) | 988.010 (975.742–1020.713) | 1549.088 (1544.341–1561.306) | 806.187 (801.070–813.979) |
| 65537 / 1 | 2034.419 (2018.144–2107.790) | 1191.694 (1178.128–1214.563) | 1774.338 (1766.246–1780.888) | 989.584 (977.806–1001.992) |
| 65537 / 2 | 1014.649 (1008.746–1022.497) | 432.116 (427.054–434.158) | 855.491 (851.986–866.669) | 462.138 (454.987–466.154) |

## D23

[Marginals](histogram_projection.md) compare dense
[Boost projection](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/project.hpp)
after the D21 fills. Time constructing both projections, first
axis 0, then axis 1, using inner coverage in case 1 and all cells
in cases 0 and 2. Emit the row totals in order including flows,
then the column totals likewise. Reserve 292 integers. Additional
result storage is R+C+4 counts. The number of input slots for
projection is fixed within a case even when n changes. Mixed flow
flags and sparse inputs are outside this comparison.

Both hosts matched all 18,260 trace lines and 108 timing keys.
The native median exceeded the reference median for each
geometry at n = 65,537. Native projection validates logical
indices and checks every contributing addition. The scratch
driver discards the preliminary fill interval on both sides.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 7.555 (7.516–7.585) | 2.613 (2.350–2.670) | 8.523 (8.452–8.523) | 1.652 (1.622–1.662) |
| 0 / 1 | 35.365 (35.325–35.465) | 8.299 (8.120–8.363) | 40.702 (40.471–40.792) | 5.308 (5.158–8.343) |
| 0 / 2 | 1.568 (1.527–1.598) | 0.526 (0.484–0.560) | 1.612 (1.602–1.623) | 0.351 (0.340–0.361) |
| 16 / 0 | 7.464 (7.423–7.552) | 2.433 (2.318–2.461) | 8.473 (8.433–8.523) | 1.672 (1.662–1.692) |
| 16 / 1 | 35.342 (35.308–38.277) | 8.288 (8.048–8.374) | 40.692 (40.451–42.374) | 5.288 (5.258–5.298) |
| 16 / 2 | 1.569 (1.564–1.618) | 0.500 (0.494–0.514) | 1.613 (1.602–1.633) | 0.340 (0.331–0.351) |
| 4099 / 0 | 7.466 (7.436–7.556) | 2.356 (2.326–2.408) | 8.523 (8.462–8.543) | 1.663 (1.652–1.693) |
| 4099 / 1 | 35.302 (35.237–35.879) | 8.302 (8.266–8.346) | 40.971 (40.831–41.112) | 5.298 (5.108–5.348) |
| 4099 / 2 | 1.580 (1.571–1.595) | 0.506 (0.497–0.577) | 1.623 (1.622–1.623) | 0.350 (0.340–0.361) |
| 65537 / 0 | 7.617 (7.454–10.134) | 2.404 (2.343–2.537) | 8.543 (8.463–8.573) | 1.643 (1.613–1.673) |
| 65537 / 1 | 35.628 (35.265–35.889) | 8.285 (6.834–9.010) | 40.772 (40.441–40.942) | 5.147 (5.077–5.208) |
| 65537 / 2 | 1.667 (1.598–2.050) | 0.517 (0.507–0.532) | 1.622 (1.613–1.633) | 0.360 (0.340–0.390) |

## D24

[Cropping and grouping](histogram_crop.md) use D21 with the D20
Boost regular axis on each dimension. For Boost fill at (a+0.5,
b+0.5) to put each observation strictly inside the intended bin
or flow. Before timing specify slice_and_rebin on the row interval
[1, 1+2 floor((R−2)/2)) with factor 2 and column interval
[2, 2+3 floor((C−3)/3)) with factor 3. Use crop in case 1, shrink
otherwise. Time the dense reduction, including a new result table,
with both flows on each output axis.

Emit discarded weight first, then all result cells in D21 order.
Reserve 8,548 integers. In the Boost adapter compute discarded
weight by subtracting complete totals after timing. The native
operation includes checked discard accumulation. Only full groups
are compared here, with small counts. As in D23 shape drives the
timed work. Native tests cover sparse grids and partial groups.

Both hosts matched all 77,792 trace lines and 108 timing keys.
The native median exceeded the Boost median for all three cases
after 65,537 observations. Native discard accounting occurs in
the reduction interval. The reference derives that field outside
the timed region, so the times cover different amounts of work.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 4.649 (4.638–4.720) | 8.960 (3.664–10.112) | 5.048 (5.047–5.077) | 4.477 (4.446–4.497) |
| 0 / 1 | 24.122 (24.060–24.655) | 11.656 (11.206–12.326) | 23.074 (23.045–23.075) | 21.583 (21.542–21.692) |
| 0 / 2 | 1.058 (1.028–1.121) | 0.445 (0.440–0.483) | 0.942 (0.941–0.952) | 0.801 (0.791–0.821) |
| 16 / 0 | 5.085 (4.904–5.116) | 2.320 (2.305–2.330) | 5.047 (5.028–5.068) | 4.126 (4.096–4.136) |
| 16 / 1 | 23.551 (23.407–23.624) | 11.364 (11.087–13.673) | 23.085 (22.994–25.298) | 20.832 (20.782–20.932) |
| 16 / 2 | 0.970 (0.941–0.994) | 0.465 (0.441–0.483) | 0.951 (0.941–0.952) | 0.792 (0.791–0.812) |
| 4099 / 0 | 4.700 (4.677–4.778) | 2.378 (2.334–2.394) | 5.047 (5.037–5.058) | 4.156 (4.127–4.177) |
| 4099 / 1 | 24.272 (22.708–29.238) | 9.515 (9.464–10.413) | 23.115 (23.104–23.195) | 20.191 (20.151–20.231) |
| 4099 / 2 | 0.933 (0.916–0.989) | 0.455 (0.445–0.588) | 0.952 (0.951–0.961) | 0.821 (0.821–0.831) |
| 65537 / 0 | 4.681 (4.540–5.530) | 2.350 (2.332–2.762) | 5.058 (5.038–5.078) | 4.166 (4.146–4.197) |
| 65537 / 1 | 23.171 (22.607–26.533) | 9.599 (9.458–10.251) | 23.165 (23.135–23.245) | 20.240 (20.120–21.873) |
| 65537 / 2 | 1.020 (0.950–1.388) | 0.475 (0.454–0.488) | 0.962 (0.941–0.972) | 0.801 (0.801–0.831) |

### Wave 6 verification

The D21–D24 build input digest was
`843e86b9ab3ff9f45542589fd39cbf242768b6641dba240832f73d17df03baaf`.
Each clean offline build passed 119 tasks with 523 passes,
zero failures and zero skips in 116 TestSuite runners. The
four additions contributed 12 cases. All four examples
matched their separate package consumers on both hosts.
The two maintained drivers agreed over 5,600 and 108 data
rows excluding timings. The grids and reductions are scalar.

## D25

[Direct CSR](csr_arcs.md) compares Boost.Graph
[compressed_sparse_row_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/compressed_sparse_row_graph.hpp)
in directed mode with edges_are_unsorted_multi_pass, 64-bit indices
and no properties. Use n arcs and V = floor(n/4)+1 in cases 0 and
2 or n+1 in case 1. Always use V=0 for n=0. For each input x use
source x mod V and destination (x >> 12) mod V. Case 1 substitutes
(n−1−i,n−i) at input index i. In case 2 if x mod 16 is nonzero
use (0,(x >> 12) mod min(16,V)). This graph recipe is also used
in D26–28 with their own seeds.

Time constructing the graph from the prepared borrowed pairs.
Emit V then, for each vertex in order, its degree and the complete
destination row. Reserve 2n+2 integers. The native graph owns V+1+n
Int slots. Validation is included only in Mojo. Boost receives valid
IDs throughout.

Both hosts matched all 3,448,115 trace lines and 108 timing
keys. The direct constructor had lower medians on both CPUs
for all three 65,537-arc inputs. Its backward scatter uses
the output offsets as cursors. This comparison covers graph
construction and excludes subsequent traversal.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.020 (0.019–0.020) | 0.014 (0.013–0.022) | 0.020 (0.020–0.030) | 0.020 (0.020–0.021) |
| 0 / 1 | 0.020 (0.019–0.021) | 0.014 (0.013–0.015) | 0.030 (0.020–0.030) | 0.020 (0.020–0.030) |
| 0 / 2 | 0.021 (0.019–0.021) | 0.014 (0.013–0.019) | 0.030 (0.020–0.030) | 0.020 (0.020–0.030) |
| 16 / 0 | 0.051 (0.048–0.065) | 0.055 (0.051–0.063) | 0.060 (0.050–0.061) | 0.060 (0.050–0.071) |
| 16 / 1 | 0.051 (0.045–0.069) | 0.059 (0.049–0.074) | 0.050 (0.050–0.060) | 0.070 (0.060–0.090) |
| 16 / 2 | 0.076 (0.069–0.085) | 0.070 (0.056–0.077) | 0.080 (0.070–0.080) | 0.080 (0.080–0.090) |
| 4099 / 0 | 8.673 (8.553–10.102) | 5.136 (5.050–5.360) | 5.949 (5.928–6.009) | 3.035 (2.964–3.185) |
| 4099 / 1 | 9.046 (8.976–9.158) | 19.053 (16.314–21.835) | 6.550 (6.520–6.710) | 7.732 (7.641–8.903) |
| 4099 / 2 | 15.095 (14.803–16.224) | 12.649 (12.540–14.014) | 14.061 (13.971–15.984) | 12.138 (12.028–12.248) |
| 65537 / 0 | 238.389 (237.292–269.647) | 374.268 (371.486–390.265) | 115.705 (114.764–116.486) | 143.106 (140.011–145.299) |
| 65537 / 1 | 156.627 (154.215–161.189) | 562.986 (551.637–597.216) | 109.265 (108.624–110.688) | 276.747 (257.919–287.223) |
| 65537 / 2 | 261.585 (253.859–294.529) | 388.767 (384.314–394.461) | 225.630 (225.431–226.862) | 260.413 (259.481–261.455) |

## D26

[Arc-preserving transpose](graph_transpose.md) uses Boost.Graph
[transpose_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/transpose_graph.hpp)
and [adjacency_list](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/adjacency_list.hpp).
Use D25 arcs with n = 0, 16, 4099, 16385. Prepare native CSR
and a Boost bidirectional vecS graph with a signed 64-bit bundled
edge position, inserting edges in original CSR order. Only time
constructing the reversed graph with original positions. Emit V
then each reversed degree followed by pairs of destination and
original position in row order. Reserve 3n+2 integers.

The bidirectional input and output maintain both edge directions.
The native input stores only outgoing arcs and the reverse output
needs one position per arc. Compare the resulting rows and edge
IDs. The allocation profiles differ.

Both hosts matched all 1,691,591 trace lines and 108 timing
keys. Native medians were lower across the three largest graph
cases on each machine. The two graph representations have
different adjacency storage costs, so the results tell us
about these complete conversions.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.062 (0.055–0.067) | 0.013 (0.012–0.014) | 0.030 (0.020–0.030) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.062 (0.052–0.097) | 0.012 (0.012–0.013) | 0.030 (0.030–0.031) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.052 (0.050–0.054) | 0.012 (0.012–0.013) | 0.030 (0.020–0.030) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.324 (0.313–0.387) | 0.613 (0.496–0.717) | 0.161 (0.160–0.180) | 0.421 (0.370–0.571) |
| 16 / 1 | 0.458 (0.438–0.568) | 0.755 (0.649–0.785) | 0.230 (0.220–0.250) | 0.651 (0.621–0.901) |
| 16 / 2 | 0.329 (0.309–0.387) | 0.465 (0.386–0.502) | 0.151 (0.140–0.160) | 0.311 (0.300–0.380) |
| 4099 / 0 | 33.154 (32.407–34.275) | 132.476 (128.351–136.699) | 32.198 (31.908–34.572) | 133.051 (131.959–144.488) |
| 4099 / 1 | 39.420 (38.274–40.147) | 193.652 (191.041–196.566) | 42.484 (42.404–42.654) | 153.451 (153.122–154.644) |
| 4099 / 2 | 28.472 (27.966–29.018) | 48.653 (48.261–51.167) | 26.850 (26.640–27.011) | 65.689 (64.508–65.899) |
| 16385 / 0 | 151.807 (148.997–160.481) | 566.226 (552.060–626.666) | 135.114 (134.463–161.924) | 594.477 (588.338–680.276) |
| 16385 / 1 | 162.460 (159.022–174.748) | 480.533 (443.504–529.916) | 171.509 (171.238–173.362) | 468.698 (459.494–471.141) |
| 16385 / 2 | 118.564 (113.211–127.869) | 186.336 (183.890–194.767) | 108.854 (108.414–109.616) | 252.131 (248.996–252.812) |

## D27

[Multi-source BFS](multi_source_bfs.md) compares Boost.Graph
[breadth_first_search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/breadth_first_search.hpp)
on the D25 CSR type at the D26 sizes. For V>0 use source 0, then
the first min(n,16) inputs modulo V, then 0 again. For V=0 use
no sources. Prepare CSR and sources outside timing. Time label
initialization, stable source deduplication and traversal. The
Boost adapter filters repeats before the multi-source call and
uses a visitor to propagate labels on tree edges. It uses a color
array and a separate FIFO. The native output order is also the FIFO.

Emit distance, owner and parent per vertex, then the reachable
count and full discovery order. Reserve 4n+5 integers. The check
covers every predecessor. Explicit path reconstruction, invalid
inputs and snapshot mutation checks are native.

All 1,297,044 trace lines and 108 timing keys matched on both
hosts. At 16,385 arcs native medians were higher in cases 0
and 2 on both hosts. Case 1 had a lower median on Intel and
a higher median on AMD. These timings include initializing
unreachable vertex labels.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.016 (0.015–0.016) | 0.015 (0.014–0.052) | 0.020 (0.020–0.030) | 0.030 (0.030–0.030) |
| 0 / 1 | 0.016 (0.015–0.016) | 0.015 (0.014–0.015) | 0.020 (0.020–0.030) | 0.030 (0.030–0.040) |
| 0 / 2 | 0.016 (0.015–0.016) | 0.015 (0.013–0.015) | 0.020 (0.020–0.021) | 0.030 (0.030–0.031) |
| 16 / 0 | 0.102 (0.095–0.131) | 0.100 (0.066–0.136) | 0.120 (0.100–0.170) | 0.101 (0.090–0.120) |
| 16 / 1 | 0.170 (0.139–0.224) | 0.150 (0.133–0.182) | 0.160 (0.140–0.161) | 0.150 (0.140–0.170) |
| 16 / 2 | 0.113 (0.105–0.141) | 0.094 (0.083–0.110) | 0.130 (0.110–0.130) | 0.110 (0.090–0.141) |
| 4099 / 0 | 20.807 (19.525–21.357) | 12.501 (11.478–14.213) | 17.446 (16.766–19.349) | 7.401 (6.670–7.812) |
| 4099 / 1 | 24.013 (23.806–24.435) | 22.173 (19.545–24.412) | 23.526 (23.426–243.738) | 27.311 (26.881–27.421) |
| 4099 / 2 | 8.128 (8.064–8.202) | 1.349 (1.324–1.401) | 9.605 (9.575–9.714) | 1.412 (1.363–1.443) |
| 16385 / 0 | 95.990 (94.994–100.438) | 76.003 (67.227–80.968) | 91.348 (90.366–97.757) | 53.110 (49.795–66.721) |
| 16385 / 1 | 100.076 (98.776–106.909) | 162.483 (158.459–167.753) | 95.223 (93.922–97.668) | 73.681 (70.446–75.464) |
| 16385 / 2 | 31.910 (31.437–35.810) | 10.435 (9.727–10.984) | 37.727 (37.586–37.858) | 4.797 (4.707–4.818) |

## D28

[DFS events](dfs_events.md) compare Boost.Graph
[depth_first_search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/depth_first_search.hpp)
on D25 CSR at D26 sizes. After constructing CSR time a complete
walk including event writes. Reserve 12n+8 integers. Emit kind,
vertex, target and outgoing index per event, encoding discovery,
finish, tree, back, forward and cross as 0 through 5 in that order.

The Boost visitor maintains per-vertex row counters and records
the output position at discovery. Split forward_or_cross_edge
by discovery order. In addition to this mapping, Boost has a
color map and its own explicit stack. The native walk uses only
signed discovery numbers and frames beyond the caller's output
buffer. Cancellation and the four-class distinction are checked
independently by native tests.

Both engines matched all 5,412,748 trace lines and 108 timing
keys per host. For n = 16385 the native median was lower on
the long path and higher on the random and hub-heavy inputs
on both machines. Buffering each event for comparison incurs
costs a counting visitor can avoid.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.033 (0.032–0.035) | 0.011 (0.011–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.033 (0.032–0.035) | 0.011 (0.010–0.011) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.033 (0.032–0.034) | 0.011 (0.011–0.012) | 0.020 (0.020–0.021) | 0.020 (0.020–0.020) |
| 16 / 0 | 0.465 (0.457–0.518) | 0.097 (0.085–0.112) | 0.220 (0.200–0.250) | 0.131 (0.130–0.170) |
| 16 / 1 | 0.722 (0.701–0.850) | 0.189 (0.187–0.202) | 0.291 (0.290–0.311) | 0.301 (0.300–0.320) |
| 16 / 2 | 0.469 (0.459–0.572) | 0.085 (0.080–0.097) | 0.240 (0.210–0.250) | 0.121 (0.120–0.140) |
| 4099 / 0 | 64.939 (62.366–76.587) | 47.899 (46.635–50.349) | 55.354 (54.472–56.746) | 33.360 (32.930–34.352) |
| 4099 / 1 | 90.895 (90.165–93.136) | 214.695 (212.265–217.543) | 61.062 (60.942–61.703) | 153.091 (152.741–154.172) |
| 4099 / 2 | 57.103 (56.655–57.583) | 27.436 (27.258–27.625) | 43.406 (42.995–43.596) | 21.172 (20.821–21.332) |
| 16385 / 0 | 258.356 (252.085–263.484) | 220.160 (219.112–222.313) | 242.636 (241.314–245.531) | 174.844 (173.231–177.007) |
| 16385 / 1 | 369.149 (365.036–375.582) | 972.079 (961.306–1031.552) | 245.330 (244.289–247.433) | 656.952 (654.157–658.284) |
| 16385 / 2 | 229.312 (228.228–241.738) | 112.875 (112.421–114.755) | 176.927 (175.345–178.420) | 86.701 (85.790–88.063) |

### Wave 7 verification

The D25–D28 build input digest was
`8824a8dc718f6af727960b1e497e9b3e1af7e106e7665d5260a835d1e7204e06`.
Each clean offline build passed 123 tasks with 538 passes,
zero failures and zero skips in 120 TestSuite runners. The
four additions contributed 15 cases. All four examples
matched their separate package consumers on both hosts.
The two maintained drivers agreed over 5,600 and 108 data
rows excluding timings.

## D29

[Edge batches](incremental_connectivity.md) compare Boost.Graph
[incremental_components and same_component](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/incremental_components.hpp)
using [edge_list](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/edge_list.hpp)
and [disjoint_sets_with_storage](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/pending/disjoint_sets.hpp).
Take D25 pairs as undirected, and start with V singletons. Prepare
the edge records and sets outside timing. Cases 0–2 take consecutive
batches of 1, 64 or all edges, including any last short batch. Time
each entire log, applying every batch and emitting the connectivity
bit for (u,(v+1) mod V) using that batch's first endpoints u,v.

Outside timing emit the final component count, then the least vertex
and size in each vertex's component. Reserve 3n+3 integers. Native
sets store negative sizes and parents in one array and validate each
batch. Boost uses separate ranks and parents. Scan the reference
parents for the final count and tally sizes from representatives.
The external replay covers valid inputs only.

Both engines matched 3,077,140 trace lines and 108 timing keys on
each host. For n = 65537 the checked native path had a higher
median in all three cases on both CPUs. The workloads vary both
topology and batch width, so they cannot isolate the cost of
prevalidation.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.031 (0.030–0.032) | 0.023 (0.022–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.031 (0.030–0.033) | 0.024 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.031 (0.030–0.033) | 0.024 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.326 (0.235–0.438) | 0.214 (0.165–0.306) | 0.160 (0.141–0.201) | 0.090 (0.070–0.130) |
| 16 / 1 | 0.166 (0.159–0.187) | 0.089 (0.078–0.093) | 0.080 (0.070–0.110) | 0.040 (0.030–0.041) |
| 16 / 2 | 0.163 (0.117–0.202) | 0.099 (0.084–0.130) | 0.070 (0.060–0.090) | 0.041 (0.040–0.060) |
| 4099 / 0 | 94.071 (89.164–375.915) | 67.267 (60.227–71.020) | 32.249 (31.697–34.211) | 18.508 (17.567–19.349) |
| 4099 / 1 | 36.186 (35.899–44.055) | 13.450 (13.145–13.607) | 18.888 (17.657–20.591) | 5.999 (5.999–6.020) |
| 4099 / 2 | 34.814 (33.788–35.856) | 20.688 (17.471–22.385) | 12.479 (12.259–13.090) | 7.261 (7.191–7.581) |
| 65537 / 0 | 1598.759 (1578.495–1611.223) | 1259.613 (1200.579–1312.030) | 702.019 (700.057–705.906) | 522.959 (519.214–525.263) |
| 65537 / 1 | 578.793 (575.788–588.292) | 251.055 (226.008–252.824) | 296.387 (291.731–303.588) | 98.839 (98.268–106.350) |
| 65537 / 2 | 552.545 (525.457–557.866) | 343.885 (323.735–348.266) | 215.946 (214.143–217.198) | 154.523 (148.664–161.093) |

## D30

[Connectivity over time](offline_connectivity.md) compares repeated
Boost.Graph [connected_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/connected_components.hpp)
on an undirected vecS adjacency_list. Use n events for n in
0, 16, 513, 4099. Use 41 vertices for nonempty logs and zero
otherwise. Cases 0, 1, 2 use windows W of 0, 32, 128 and endpoint
domains D of 41, 41, 6 respectively. At position i divisible by 4
add (x mod D,(x >> 8) mod D). At positions congruent to 2 with
floor(i/4) ≥ W, remove one copy of the edge added at i−2−4W in
reverse order. Else query (x mod 41,(x >> 12) mod 41).

Time the entire prepared log. The native call builds intervals,
a tree over queries and a rollback forest. The reference keeps
live edges, removes a single descriptor at a time and recomputes
labels per query. Count the occurrences of each requested label
for sizes. Outside timing emit time, connectivity, sizes in argument
order and component count per query. Reserve 5n integers. The
reference reserves n answer records and one label array. The native
code reserves exactly the query count for answers and up to four
tree rows per query. This measures a snapshot baseline, with no
direct reference for rollback or interval scheduling.

Both engines matched 399,817 trace lines and 108 timing keys on
each host. At 4,099 events the native offline algorithm took
less median time in all three windows on both machines. The
reference rebuilds connectivity on each query. Native execution
requires the complete log and stores interval references.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.016 (0.015–0.017) | 0.019 (0.018–0.020) | 0.020 (0.020–0.030) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.016 (0.015–0.016) | 0.019 (0.019–0.025) | 0.020 (0.020–0.020) | 0.020 (0.020–0.021) |
| 0 / 2 | 0.015 (0.015–0.016) | 0.019 (0.019–0.020) | 0.020 (0.020–0.021) | 0.020 (0.020–0.021) |
| 16 / 0 | 0.530 (0.481–0.647) | 3.434 (3.426–3.539) | 0.470 (0.420–0.481) | 4.336 (4.316–4.467) |
| 16 / 1 | 0.725 (0.694–0.889) | 4.998 (4.970–5.067) | 0.701 (0.681–0.751) | 6.620 (6.560–6.781) |
| 16 / 2 | 0.705 (0.617–0.753) | 5.027 (4.987–5.088) | 0.711 (0.621–0.781) | 6.420 (6.330–6.470) |
| 513 / 0 | 11.045 (10.942–11.338) | 107.931 (107.658–119.534) | 10.997 (10.896–11.237) | 136.756 (134.674–137.828) |
| 513 / 1 | 47.076 (46.050–56.835) | 130.783 (127.375–132.541) | 32.960 (32.369–37.587) | 169.636 (168.364–174.183) |
| 513 / 2 | 19.110 (17.693–19.986) | 192.530 (188.943–194.459) | 16.314 (15.734–16.435) | 235.356 (232.541–237.048) |
| 4099 / 0 | 118.316 (117.611–349.277) | 875.427 (871.515–884.767) | 118.479 (118.128–135.655) | 1136.445 (1112.790–1146.030) |
| 4099 / 1 | 412.071 (407.416–431.743) | 1016.595 (1011.967–1027.992) | 363.128 (358.972–368.776) | 1300.564 (1290.689–1315.005) |
| 4099 / 2 | 152.021 (142.544–161.543) | 1255.570 (1249.026–1289.917) | 119.891 (117.968–123.356) | 1570.060 (1563.471–1578.673) |

## D31

[Condensation DAG](condensation.md) compares Boost.Graph
[strong_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/strong_components.hpp)
followed by [create_condensation_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/create_condensation_graph.hpp).
Use prebuilt D25 CSR at D26 sizes. Time formation of the full
partition with member lists and the deduplicated directed DAG.
Use a directed vecS adjacency_list for the Boost output. Native
construction uses an explicit transpose and destination stamps.
Boost sorts component targets. These have different scratch costs.

Outside timing rename each component to its least vertex. Emit
the component count, the renamed component of every vertex, then
the complete sorted list of DAG arcs encoded as renamed source
times V plus renamed target. Retain every duplicate if present,
so a failure to deduplicate is visible. Reserve 2n+2 integers.
The order of the assigned IDs is verified in native tests.

All 580,749 trace lines and 108 timing keys matched across engines
per host. At 16,385 arcs native medians were higher on both
machines on all three graph families. The existing linear bound
does not determine the cost of the different traversal and
allocation strategies.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.023 (0.021–0.034) | 0.069 (0.067–0.076) | 0.040 (0.030–0.050) | 0.060 (0.050–0.061) |
| 0 / 1 | 0.022 (0.021–0.050) | 0.069 (0.067–0.070) | 0.030 (0.030–0.040) | 0.060 (0.050–0.060) |
| 0 / 2 | 0.022 (0.021–0.030) | 0.068 (0.067–0.082) | 0.030 (0.020–0.031) | 0.050 (0.050–0.060) |
| 16 / 0 | 0.758 (0.712–1.046) | 0.295 (0.220–0.845) | 0.772 (0.761–1.032) | 0.340 (0.231–0.871) |
| 16 / 1 | 1.164 (1.127–1.228) | 0.740 (0.693–0.885) | 1.182 (1.171–1.252) | 0.781 (0.781–0.821) |
| 16 / 2 | 0.785 (0.759–0.834) | 0.311 (0.259–0.334) | 0.812 (0.771–0.851) | 0.370 (0.340–0.431) |
| 4099 / 0 | 147.293 (145.551–156.581) | 51.430 (48.534–55.237) | 148.524 (145.891–368.656) | 36.225 (31.277–37.707) |
| 4099 / 1 | 243.026 (238.879–271.646) | 155.835 (155.076–158.075) | 252.180 (248.875–257.800) | 219.572 (202.335–260.343) |
| 4099 / 2 | 104.465 (102.286–108.409) | 96.935 (95.871–99.892) | 98.849 (97.056–101.744) | 83.696 (79.250–85.599) |
| 16385 / 0 | 618.775 (609.476–630.010) | 239.926 (226.069–283.480) | 632.344 (629.109–637.853) | 197.258 (192.100–199.902) |
| 16385 / 1 | 1102.845 (1085.566–1120.250) | 646.217 (637.727–659.792) | 1122.214 (1117.918–1134.863) | 814.780 (811.425–817.184) |
| 16385 / 2 | 409.195 (400.908–417.435) | 385.814 (380.490–391.740) | 391.551 (388.667–407.255) | 365.952 (359.703–379.082) |

## D32

[Single-vertex failures](block_cut_forest.md) compare Boost.Graph
[biconnected_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/biconnected_components.hpp)
for the initial partition and D30 connected_components on a
[filtered_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/filtered_graph.hpp)
for each surviving query. Use n vertices in 0, 16, 257, 2049,
undirected vecS adjacency and input-order edge IDs. For cases
0–5 put mode = case mod 3. At each i from 1 to n−1 use x from
input i. Mode 0 joins i−1 to i, also i−2 to i when i≥2 and x
mod 4 is zero. Mode 1 joins 0 to i. Mode 2 joins x mod i to i
if x mod 5 is nonzero.

Cases 0–2 time constructing the native forest or computing just
reference blocks and cut vertices. Cases 3–5 time the first
min(n,32) inputs as queries, including writes to a reserved
64-integer buffer. Use endpoints x mod n and (x >> 8) mod n.
Remove (x >> 16) mod n, except remove 0 on odd query indices in
mode 1. The reference precomputes original component labels,
reuses n scratch labels and filters one vertex per query with
surviving endpoints. The native index stores rooted forest data
and sorted child positions for repeated queries.

Always emit block count, n articulation flags, each input edge's
block renamed to its least edge ID, then the two flags for each
query, connectivity after removal followed by separation. Reserve
3n+65 output integers. Block-cut tree construction has no matched
counterpart here. The timing comparison for queries is against
repeated graph traversals. Native tests check loops, parallel edges
and the actual forest.

The 319,905 trace lines and 216 timing keys agreed for both engines
on each machine. At n = 2049 native construction took longer than
block labeling alone in all cases. With the index already available,
32 native queries took less time than repeated filtering and
connectivity traversals on both hosts. Include preparation when
deciding whether to build the index for a small number of queries.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.033 (0.030–0.042) | 0.072 (0.071–0.087) | 0.030 (0.030–0.040) | 0.050 (0.050–0.060) |
| 0 / 1 | 0.032 (0.031–0.036) | 0.072 (0.071–0.073) | 0.030 (0.030–0.040) | 0.051 (0.050–0.060) |
| 0 / 2 | 0.033 (0.031–0.033) | 0.072 (0.071–0.073) | 0.040 (0.030–0.041) | 0.050 (0.050–0.060) |
| 0 / 3 | 0.015 (0.014–0.015) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 4 | 0.015 (0.014–0.015) | 0.011 (0.010–0.011) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 5 | 0.014 (0.014–0.015) | 0.011 (0.010–0.011) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 3.360 (3.241–3.703) | 0.472 (0.386–0.564) | 3.496 (3.415–3.805) | 0.511 (0.450–0.561) |
| 16 / 1 | 2.514 (2.494–2.622) | 0.352 (0.331–0.379) | 2.644 (2.553–2.694) | 0.320 (0.290–0.331) |
| 16 / 2 | 2.775 (2.213–3.324) | 0.375 (0.349–0.445) | 2.934 (2.343–3.465) | 0.390 (0.370–0.430) |
| 16 / 3 | 0.365 (0.303–0.433) | 8.162 (7.521–9.246) | 0.380 (0.340–0.421) | 4.537 (4.106–5.018) |
| 16 / 4 | 0.402 (0.339–0.480) | 7.494 (6.925–7.972) | 0.401 (0.370–0.481) | 3.896 (3.535–4.166) |
| 16 / 5 | 0.219 (0.162–0.273) | 7.567 (6.515–8.307) | 0.220 (0.201–0.290) | 4.066 (3.525–4.537) |
| 257 / 0 | 49.801 (48.120–220.203) | 6.744 (6.496–7.084) | 48.964 (48.573–55.944) | 6.069 (5.849–6.139) |
| 257 / 1 | 29.181 (28.816–31.955) | 3.930 (3.890–4.278) | 30.276 (30.125–33.811) | 3.526 (3.465–4.146) |
| 257 / 2 | 43.832 (42.071–45.549) | 5.045 (4.662–5.949) | 42.775 (40.541–45.048) | 4.607 (4.396–4.837) |
| 257 / 3 | 0.946 (0.744–1.009) | 320.218 (307.401–363.396) | 0.961 (0.731–1.072) | 156.226 (151.479–160.803) |
| 257 / 4 | 1.151 (1.038–1.176) | 280.541 (269.522–309.757) | 1.232 (1.102–1.282) | 126.011 (122.075–126.631) |
| 257 / 5 | 0.505 (0.388–0.592) | 281.215 (273.111–295.589) | 0.521 (0.451–0.581) | 136.145 (133.842–138.730) |
| 2049 / 0 | 411.022 (407.098–455.383) | 58.427 (50.531–84.148) | 415.798 (404.961–430.260) | 45.869 (45.488–51.157) |
| 2049 / 1 | 241.098 (234.999–259.857) | 34.593 (32.035–46.335) | 243.357 (239.281–245.550) | 26.570 (26.531–27.472) |
| 2049 / 2 | 385.127 (380.402–411.850) | 42.689 (38.732–43.823) | 374.165 (368.286–377.129) | 40.220 (39.940–41.173) |
| 2049 / 3 | 1.084 (0.999–1.212) | 4679.367 (2621.023–5249.213) | 1.021 (0.922–1.142) | 1222.795 (1176.306–2374.264) |
| 2049 / 4 | 1.625 (1.390–1.945) | 5103.608 (5064.340–5193.240) | 1.462 (1.362–1.523) | 1000.240 (994.081–1003.695) |
| 2049 / 5 | 0.585 (0.521–0.714) | 5225.303 (4968.968–5278.121) | 0.581 (0.521–0.631) | 1093.260 (1036.254–1110.366) |

### Network replay across waves 5–8

Build `experiments/D32/network_replay.mojo` against the clean
D32 package with the flags above and `-I build`. Start with 31
edge insertions forming a path 0 through 31. Use seed 3201 for
257 ten-event rounds. Select u = x mod 31. Add a reversed copy
of (u,u+1), remove one copy, then remove the other copy. Query
(0,31) after each step. Add and remove a loop at u, restore the
path edge, then query once more.

Read the 2,601 events at widths 1, 2, 3, 7, 10, 16, 31, 32, 33,
63, 128, 1024, 2601 and 4096. At each exclusive end t, rebuild
the D29 partition and D32 index from the live multiset. Remove
(7t+5) mod 32. Compare both removal predicates from (11t+9)
mod 32 to every vertex against D25 CSR and D27 reachability,
accounting for removed endpoints. Both hosts agreed on 5,878
boundaries, 188,096 removal checks and 40,368 positive separations.

Check each reassembled D30 log against the split sizes and times
by construction. Reject an appended removal of (0,31), then
restore and verify the query count. Across all widths there were
14,392 answers before the recovery runs. Bin the first endpoint's
component size and total component count with D21–D24. Dense
and sparse results agreed and grouping sizes 1 through 32 by
eights yielded 72, 68, 69 and 819 per replay. This checks chunk
handling in the caller and full-log processing in D30. It measures
no latency. Both packaged runs used driver digest
`6294f39ab2a6b0b22ab60cbca095fc3ff4606b8cc881e11e3cce74114330bd18`.

### Wave 8 verification

The D29–D32 build input digest was
`a36ea959bfcba11ae462de8743b045764e8796339897dc180c912437a61682fe`.
Each clean offline build passed 127 tasks with 552 passes,
zero failures and zero skips in 124 TestSuite runners. The
four additions contributed 14 cases. All four examples
matched their separate package consumers on both hosts.
The two maintained drivers agreed over 5,600 and 108 data
rows excluding timings.

## D33

[Core numbers](core_numbers.md) compare Boost.Graph
[core_numbers](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/core_numbers.hpp)
with a 64-bit iterator property map. For D33–35 prepare native
simple adjacency and undirected vecS adjacency outside timing on
n = 0, 16, 513, 8193 vertices. For i in 1 through n−1 use x
from input i. Insert each edge with i as second endpoint.

* Case 0 joins i−1 and also i−2 if i≥2 and x mod 4 is zero.
* Case 1 joins 0, giving a star.
* Case 2 skips i if x mod 7 is zero. Otherwise join
  (x mod i + j) mod i for j = 0 through min(i,6)−1.

Time output allocation and peeling. Emit all n core numbers
in vertex order. The reference uses its own degree and order
arrays. Native scratch uses four Int arrays. The panel omits
duplicate removal and invalid input handling.

All 287,958 trace lines and 108 timing keys agreed for both engines
on each machine. At n = 8193 the native median was higher for
all three graph families on both hosts. Reusing the exact-degree
buckets for D34 avoids maintaining two pruning implementations.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.016 (0.015–0.016) | 0.015 (0.013–0.025) | 0.020 (0.020–0.030) | 0.030 (0.020–0.030) |
| 0 / 1 | 0.016 (0.015–0.017) | 0.014 (0.013–0.014) | 0.020 (0.020–0.021) | 0.030 (0.020–0.030) |
| 0 / 2 | 0.016 (0.015–0.016) | 0.013 (0.012–0.014) | 0.020 (0.020–0.020) | 0.030 (0.020–0.030) |
| 16 / 0 | 0.438 (0.402–0.489) | 0.183 (0.156–0.264) | 0.411 (0.390–0.470) | 0.171 (0.130–0.211) |
| 16 / 1 | 0.381 (0.372–0.417) | 0.226 (0.156–0.237) | 0.370 (0.360–0.381) | 0.171 (0.150–0.191) |
| 16 / 2 | 0.942 (0.793–0.981) | 0.339 (0.239–0.469) | 0.821 (0.701–0.891) | 0.280 (0.221–0.381) |
| 513 / 0 | 11.726 (11.540–11.893) | 4.410 (4.174–4.936) | 10.786 (10.506–11.167) | 3.265 (3.145–3.595) |
| 513 / 1 | 10.541 (10.497–11.210) | 3.404 (3.338–3.451) | 8.963 (8.884–9.274) | 2.214 (2.204–2.243) |
| 513 / 2 | 41.401 (38.691–43.860) | 14.120 (13.758–18.244) | 31.378 (30.346–32.930) | 10.125 (9.935–11.337) |
| 8193 / 0 | 203.727 (201.717–230.956) | 148.503 (94.138–159.439) | 181.394 (178.970–201.073) | 86.600 (76.145–88.835) |
| 8193 / 1 | 186.281 (185.053–187.352) | 134.535 (134.008–137.505) | 147.613 (147.182–149.236) | 61.493 (60.702–61.713) |
| 8193 / 2 | 717.639 (712.761–730.668) | 311.229 (306.369–320.332) | 680.558 (673.506–687.248) | 316.338 (311.320–319.583) |

## D34

[Smallest-last order](smallest_last.md) compares Boost.Graph
[smallest_last_vertex_ordering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/smallest_last_ordering.hpp)
on [D33](#d33) inputs with seed 3401. Use explicit order,
degree and marker iterator property maps over size_t vectors.
The zero-vertex adapter returns empty vectors because the
reference starts its index at n−1. Its degree map retains
deletion degrees. Scan the returned order left to right, keeping
the largest prefix with the maximum deletion degree at its end.
Time allocations, ordering and certificate extraction together.
Check permutation and degrees from earlier neighbors outside
reference timing. Emit degeneracy and witness size, then the
interleaved order and degree arrays. Reserve 2n+2 integers.

Exact comparison here relies on matching adjacency iteration
and bucket tie rules. Other valid tie choices may yield different
permutations. The native tests independently replay each deletion.

The first AMD comparison included a later source in the build
directory. Its digest mismatch invalidated that run. Replaying
the isolated D34 snapshot produced identical inputs and all
576,048 trace lines and 108 timing keys agreed across engines
and hosts. At 8,193 vertices the native medians were higher on
AMD. On Intel the native medians were lower for cases 0 and 1
with overlapping ranges, and higher for case 2.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.016 (0.015–0.025) | 0.011 (0.010–0.012) | 0.020 (0.020–0.031) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.016 (0.015–0.017) | 0.011 (0.010–0.012) | 0.020 (0.020–0.021) | 0.010 (0.010–0.020) |
| 0 / 2 | 0.016 (0.015–0.017) | 0.011 (0.010–0.012) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.439 (0.423–0.517) | 0.223 (0.207–0.279) | 0.401 (0.391–0.441) | 0.230 (0.220–0.291) |
| 16 / 1 | 0.396 (0.388–0.422) | 0.197 (0.183–0.210) | 0.370 (0.360–0.391) | 0.170 (0.170–0.171) |
| 16 / 2 | 0.958 (0.830–1.061) | 0.496 (0.428–0.514) | 0.861 (0.781–0.941) | 0.581 (0.401–1.462) |
| 513 / 0 | 12.133 (11.709–12.605) | 6.631 (6.509–6.837) | 11.047 (10.756–11.137) | 4.947 (4.747–5.999) |
| 513 / 1 | 10.816 (10.773–11.071) | 3.120 (3.063–5.085) | 9.374 (9.324–253.763) | 4.006 (3.956–4.027) |
| 513 / 2 | 43.059 (41.988–44.683) | 25.815 (23.506–28.505) | 33.330 (32.439–33.971) | 15.644 (14.862–16.445) |
| 8193 / 0 | 210.785 (203.486–213.682) | 253.406 (165.212–271.783) | 179.190 (176.055–183.527) | 107.563 (93.802–109.255) |
| 8193 / 1 | 191.462 (188.604–197.129) | 192.356 (184.891–214.783) | 148.083 (147.453–148.765) | 90.036 (86.300–96.636) |
| 8193 / 2 | 727.627 (710.532–798.020) | 545.131 (441.356–566.926) | 697.753 (686.677–701.048) | 429.618 (412.663–461.397) |

## D35

[Greedy coloring](greedy_coloring.md) compares Boost.Graph
[sequential_vertex_coloring](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/sequential_vertex_coloring.hpp)
on [D33](#d33) inputs with seed 3501. For case 0 supply increasing
order, case 1 decreasing, case 2 increasing followed by swaps of
i with x[i] mod (i+1) for i descending from n−1 through 1.
Prepare orders outside timing. Time result allocation and coloring
including native permutation checks. Use size_t iterator maps for
the reference order and colors. Emit count then every vertex color.
The panel omits invalid permutations and the cost of obtaining
a smallest-last order.

Full outputs agreed on each machine for 288,090 trace lines and
108 timing keys. At 8,193 vertices the native medians were
lower for case 1 and higher for case 2 on both hosts. Case 0
had a lower native median on Intel and a higher one on AMD.
Ordering and validating a permutation affect the total cost.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.015 (0.014–0.015) | 0.011 (0.010–0.012) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.015 (0.014–0.016) | 0.011 (0.010–0.012) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.015 (0.014–0.016) | 0.011 (0.010–0.011) | 0.020 (0.020–0.021) | 0.020 (0.020–0.020) |
| 16 / 0 | 0.088 (0.074–0.127) | 0.058 (0.037–0.080) | 0.080 (0.060–0.231) | 0.070 (0.040–0.090) |
| 16 / 1 | 0.062 (0.057–0.098) | 0.029 (0.027–0.052) | 0.060 (0.060–0.091) | 0.040 (0.030–0.050) |
| 16 / 2 | 0.199 (0.155–0.305) | 0.101 (0.076–0.121) | 0.210 (0.180–0.261) | 0.110 (0.080–0.150) |
| 513 / 0 | 2.049 (1.720–2.466) | 1.585 (1.429–1.704) | 1.703 (1.473–1.822) | 1.121 (1.041–1.192) |
| 513 / 1 | 0.840 (0.831–1.708) | 0.668 (0.661–0.763) | 0.992 (0.981–1.072) | 0.721 (0.711–0.732) |
| 513 / 2 | 15.800 (14.437–16.590) | 7.293 (7.173–8.537) | 6.730 (5.989–20.281) | 4.016 (3.886–4.647) |
| 8193 / 0 | 37.161 (36.077–48.705) | 68.763 (33.245–74.229) | 36.885 (34.742–38.518) | 28.252 (25.449–35.994) |
| 8193 / 1 | 14.853 (14.636–17.922) | 50.783 (50.211–77.711) | 13.811 (13.751–15.423) | 19.890 (19.529–20.801) |
| 8193 / 2 | 314.533 (312.794–341.309) | 164.597 (161.389–170.662) | 334.666 (331.751–337.410) | 168.134 (167.353–176.546) |

## D36

[Maximal cliques](maximal_cliques.md) compare Boost.Graph
[bron_kerbosch_all_cliques](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bron_kerbosch_all_cliques.hpp)
with minimum size **one**. For n = 0, 6, 12, 21, consider each
j < i in increasing i then j. Write y = x[i] >> j. Join j to i
if y mod 8 is zero (case 0), y is odd (case 1), or floor(j/3)
is below floor(i/3) (case 2). The first two cases share bits
across a row. The third has joined independent triples.

Prepare undirected graphs as in D33. Time enumeration including
a visitor that accumulates the vertices as a bit mask in a
reserved 2,187-element output buffer. Require completion within
2^n states on the native side. Sort all emitted masks outside
timing and keep duplicates. The mask width only limits this
fixture. The reference visitor runs to completion. The native
tests alone cover cancellation, budget and large vertex IDs.

Both engines matched all 26,476 trace lines and 108 timing keys on
each host. At n = 21 the native medians were lower on cases 1
and 2. Sparse case 0 changed ranking between hosts and had
overlapping spreads. The exponential workload and the masks make
these small measurements specific to the named families.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.033 (0.031–0.034) | 0.046 (0.039–0.078) | 0.020 (0.020–0.020) | 0.030 (0.030–0.031) |
| 0 / 1 | 0.032 (0.031–0.033) | 0.041 (0.039–0.044) | 0.020 (0.010–0.020) | 0.030 (0.021–0.030) |
| 0 / 2 | 0.033 (0.031–0.034) | 0.040 (0.039–0.044) | 0.020 (0.020–0.020) | 0.030 (0.020–0.030) |
| 6 / 0 | 0.784 (0.509–1.072) | 0.427 (0.237–0.600) | 0.380 (0.180–2.173) | 0.240 (0.101–0.380) |
| 6 / 1 | 1.047 (0.818–1.173) | 0.809 (0.483–1.431) | 0.481 (0.340–0.541) | 0.390 (0.250–0.702) |
| 6 / 2 | 1.041 (1.005–1.210) | 0.795 (0.785–0.854) | 0.510 (0.490–0.521) | 0.411 (0.411–0.440) |
| 12 / 0 | 1.431 (0.965–2.557) | 1.523 (0.608–2.264) | 0.821 (0.571–1.322) | 0.781 (0.460–1.072) |
| 12 / 1 | 4.421 (2.815–5.630) | 8.002 (6.445–16.056) | 2.043 (1.502–2.604) | 3.335 (2.203–6.220) |
| 12 / 2 | 12.124 (11.948–12.593) | 18.880 (15.531–19.117) | 5.969 (5.899–6.059) | 7.301 (7.101–7.341) |
| 21 / 0 | 4.789 (2.359–7.517) | 5.510 (2.586–15.443) | 1.703 (1.042–3.004) | 1.683 (0.972–4.917) |
| 21 / 1 | 28.209 (18.824–36.939) | 83.903 (64.251–111.801) | 9.254 (8.032–12.529) | 29.615 (22.775–40.882) |
| 21 / 2 | 398.462 (393.488–447.612) | 653.474 (648.197–664.962) | 194.013 (187.493–199.481) | 269.547 (268.936–278.790) |

### Wave 9 verification

The D33–D36 build input digest was
`6daf118373724c5cbbfdadec01e23749711e3b09d0a969c42f035e2a10f5d38c`.
Each clean offline build passed 131 tasks with 564 passes,
zero failures and zero skips in 128 TestSuite runners. The
four additions contributed 12 cases. All four examples
matched their separate package consumers on both hosts.
The two maintained drivers agreed over 5,600 and 108 data
rows excluding timings.

## D37

[Labelled Dijkstra](multi_source_dijkstra.md) compares Boost.Graph
[dijkstra_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp).
For n = 0, 16, 513, 8193, take (x >> 5) mod n from the first up
to 16 inputs as sources, including repeats. For each vertex i,
use x = input i and mode = case mod 3.

* Mode 0 joins i to (i+1) mod n with cost x mod 2 and adds a
  zero-cost reverse arc.
* Mode 1 adds arcs to (x >> (5j)) mod n with cost
  (x >> (3j)) mod 32 for j = 0 through 4.
* Mode 2 starts each block at b = 32 floor(i/32). Join i to
  b + x mod min(32,n−b) for cost x mod 23. If i > b also
  join i−1 to i for cost x mod 7.

Cases 0–2 time workspace construction from these input edges.
Cases 3–5 time one complete search on an existing workspace
after a warm search with the same sources. Use directed vecS
adjacency with a synthetic source n on the reference side.
Multiply graph weights by 16 and give synthetic arcs their
zero-based source positions as weights. Integer quotient and
remainder decode distance and owner rank. Even (n−1)·31·16+15
fits Int64 on these fixtures. Retain the distance and predecessor
maps between searches. Boost still constructs its internal heap.
The native workspace also supports changing source lists.

Validate every predecessor chain outside timing for acyclicity,
source, edge endpoints and tightness. The reference gives vertex
predecessors. Check that at least one such arc exists. Native
predecessors must also give the correct original edge ID. Emit
distance and owner ID for every vertex into 2n integers. Allow
different valid predecessors. The comparison excludes overflow.

Both engines matched all 1,151,568 trace lines and 216 timing
keys on each host. At 8193 vertices native setup medians were
lower for all families and search medians were higher in all six
host and family combinations. On the Intel five-arc workload
the search time spreads overlapped. Reuse avoids the native setup
and retains both the heap and two result buffers.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.052 (0.051–0.066) | 0.018 (0.017–0.020) | 0.050 (0.040–0.050) | 0.020 (0.020–0.030) |
| 0 / 1 | 0.050 (0.049–0.051) | 0.017 (0.017–0.027) | 0.050 (0.040–0.050) | 0.030 (0.020–0.031) |
| 0 / 2 | 0.050 (0.048–0.058) | 0.019 (0.017–0.034) | 0.050 (0.041–0.050) | 0.020 (0.020–0.030) |
| 0 / 3 | 0.016 (0.015–0.016) | 0.045 (0.044–0.062) | 0.020 (0.020–0.020) | 0.051 (0.050–0.131) |
| 0 / 4 | 0.016 (0.014–0.017) | 0.046 (0.044–0.047) | 0.020 (0.020–0.020) | 0.050 (0.050–0.090) |
| 0 / 5 | 0.016 (0.015–0.016) | 0.046 (0.044–0.062) | 0.020 (0.020–0.021) | 0.060 (0.050–0.070) |
| 16 / 0 | 0.339 (0.307–0.411) | 0.853 (0.778–0.897) | 0.240 (0.230–0.260) | 0.511 (0.500–0.551) |
| 16 / 1 | 0.381 (0.312–0.467) | 1.807 (1.690–2.182) | 0.301 (0.290–0.451) | 1.853 (1.752–2.213) |
| 16 / 2 | 0.247 (0.240–0.295) | 0.625 (0.549–0.705) | 0.210 (0.201–0.221) | 0.491 (0.471–0.511) |
| 16 / 3 | 0.744 (0.684–0.821) | 0.226 (0.198–0.334) | 0.781 (0.741–0.881) | 0.270 (0.201–0.300) |
| 16 / 4 | 0.647 (0.595–0.699) | 0.271 (0.231–0.302) | 0.711 (0.621–0.791) | 0.260 (0.240–0.291) |
| 16 / 5 | 0.536 (0.467–0.664) | 0.200 (0.165–0.228) | 0.591 (0.541–0.731) | 0.210 (0.170–0.251) |
| 513 / 0 | 4.004 (2.837–4.137) | 13.925 (13.431–14.734) | 2.674 (2.554–2.804) | 15.313 (15.062–15.593) |
| 513 / 1 | 9.099 (6.660–9.691) | 31.084 (30.731–31.603) | 5.128 (4.998–11.768) | 35.223 (34.772–36.014) |
| 513 / 2 | 3.296 (3.101–3.971) | 14.066 (13.870–14.418) | 2.484 (2.403–2.563) | 15.463 (15.373–21.212) |
| 513 / 3 | 24.495 (23.183–28.341) | 4.725 (4.458–5.048) | 24.377 (23.005–26.019) | 3.876 (3.716–3.926) |
| 513 / 4 | 62.153 (57.697–66.092) | 23.719 (17.480–26.865) | 41.342 (39.600–41.743) | 8.182 (7.872–8.833) |
| 513 / 5 | 23.140 (16.650–26.841) | 5.332 (4.174–5.897) | 18.308 (14.602–20.842) | 3.826 (3.155–4.747) |
| 8193 / 0 | 67.450 (65.014–73.461) | 217.772 (195.326–230.115) | 43.796 (42.654–54.482) | 237.108 (234.714–240.123) |
| 8193 / 1 | 154.462 (152.290–162.869) | 477.333 (460.029–488.921) | 85.129 (84.367–88.413) | 551.142 (542.399–557.261) |
| 8193 / 2 | 60.879 (57.835–64.803) | 216.760 (208.848–223.251) | 40.572 (39.099–45.869) | 238.520 (237.168–240.142) |
| 8193 / 3 | 431.708 (394.113–461.110) | 77.580 (74.490–184.335) | 405.993 (367.444–429.679) | 57.607 (54.222–59.450) |
| 8193 / 4 | 1479.692 (1453.905–1636.301) | 1447.952 (1436.335–1464.930) | 1450.239 (1441.296–1451.752) | 718.354 (711.183–721.760) |
| 8193 / 5 | 58.986 (54.065–66.238) | 43.837 (37.714–49.346) | 36.625 (34.392–38.628) | 10.976 (10.246–11.267) |

## D38

[Budgeted paths](budgeted_shortest_path.md) compare Boost.Graph
[r_c_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/r_c_shortest_paths.hpp).
Use its single-solution overload on directed vecS adjacency with
input edge IDs, lexicographic (cost,usage) resource pairs, additive
extension within budget and weak componentwise dominance. Use
n = 1, 16, 129, 513, from vertex 0 to n−1. For i from 1 through
n−1 and x = input i, start arcs at i−1.

* Case 0 goes to i by either (8+x mod 8, 0) or
  (x mod 7, 1+(x >> 12) mod 4). Budget 16.
* Case 1 goes to (x >> (6j)) mod n by
  (1+(x >> (3j)) mod 13, (x >> (8j)) mod 8) for j from 0
  through 2. Budget 8.
* Case 2 goes to i by (1+x mod 7, 0) and by each
  (8+x mod 7+j, j+1) for j from 0 through 2. At i = n−1
  every alternative consumes 17. Budget 16.

Time graph preparation and search together from raw edges. Check
the complete path separately, reversing the reference edge list,
recomputing cost and usage and checking each endpoint. Emit the
reachability flag, optimum cost and minimum usage. Use zero totals
for unreachable. Other optimal edge choices are allowed. The
reference uses per-label shared allocations. Native counts of
settled and peak pending labels are tested separately with known
frontier sizes. No comparison at extreme costs or budgets.

All 528 trace lines and 108 timing keys agreed for both engines
on both hosts. At n = 513 native medians were lower on each
family. The nondominated frontier and the small integer budget
limit the scope of that observation. Dense frontiers can still
make a budgeted solve much larger than an unconstrained one.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 1 / 0 | 0.086 (0.082–0.113) | 0.083 (0.065–0.103) | 0.090 (0.080–0.110) | 0.100 (0.090–0.110) |
| 1 / 1 | 0.084 (0.081–0.088) | 0.066 (0.065–0.079) | 0.090 (0.080–0.100) | 0.101 (0.090–0.110) |
| 1 / 2 | 0.084 (0.081–0.112) | 0.067 (0.065–0.089) | 0.090 (0.080–0.090) | 0.100 (0.090–0.111) |
| 16 / 0 | 4.892 (3.676–6.314) | 25.569 (20.472–30.003) | 4.086 (3.275–4.797) | 16.696 (12.028–20.641) |
| 16 / 1 | 0.547 (0.388–0.916) | 2.305 (1.020–4.688) | 0.571 (0.271–0.791) | 2.944 (1.342–4.947) |
| 16 / 2 | 1.372 (1.274–1.543) | 3.470 (3.229–3.957) | 1.202 (1.132–1.302) | 4.046 (3.805–4.357) |
| 129 / 0 | 91.252 (76.639–102.127) | 443.679 (438.770–460.331) | 62.665 (54.453–70.406) | 391.902 (382.327–401.716) |
| 129 / 1 | 1.532 (1.276–1.839) | 9.406 (8.521–12.083) | 1.422 (1.151–1.823) | 9.744 (8.242–10.967) |
| 129 / 2 | 10.812 (10.223–11.033) | 33.401 (31.901–36.941) | 9.754 (9.705–9.865) | 29.535 (29.295–30.406) |
| 513 / 0 | 302.971 (287.826–552.740) | 1984.052 (1959.617–2009.332) | 275.767 (264.059–311.490) | 1816.012 (1786.337–1828.320) |
| 513 / 1 | 4.316 (3.726–6.528) | 26.137 (23.050–37.314) | 4.116 (3.465–5.909) | 27.391 (25.098–33.521) |
| 513 / 2 | 46.913 (44.047–47.653) | 124.961 (122.406–129.862) | 39.780 (39.299–40.140) | 114.333 (112.220–117.578) |

## D39

[Edge betweenness](edge_betweenness.md) compares Boost.Graph
[brandes_betweenness_centrality](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/betweenness_centrality.hpp)
on n = 0, 16, 65, 161. Use undirected vecS adjacency with an
input-order edge index and a double edge centrality map. Time
graph preparation and scoring together. Emit the raw binary64
bits per original edge into a buffer of 2n integers. Use these
inputs also for D40 with its own seed.

* Cases 0 and 1 visit i in 1 through n−1, x = input i. In case
  0 join i−1 to i. In case 1 join 0 to i unless x mod 7 is zero,
  in which case add only a loop at i. For a nonloop duplicate
  in reverse orientation whenever i mod 3 is zero and x is odd.
* Case 2 visits i = 0, 3, 6, … with i+3 < n. Join i to both
  i+1 and i+2, then i+1 to i+3. Join i+2 to i+3 exactly when
  x[i] mod 4 is nonzero.

These graphs give dyadic splits with at most 53 binary choices
along a shortest path. Check unscaled values, leaving general
fractions, normalization, count rejection and the exact boundary
to native tests. Boost materializes predecessor edges. The native
implementation rescans adjacency in reverse dependency order.

Both engines matched all 9,463 trace lines and 108 timing keys
per host. At n = 161 the native median was higher for the path
on both hosts. For the other two families it was lower on AMD
and higher on Intel. The distributions overlap in several cases.
No general speed advantage follows.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.017 (0.016–0.017) | 0.021 (0.020–0.038) | 0.020 (0.020–0.030) | 0.030 (0.020–0.030) |
| 0 / 1 | 0.017 (0.016–0.017) | 0.020 (0.019–0.022) | 0.020 (0.020–0.030) | 0.030 (0.020–0.030) |
| 0 / 2 | 0.017 (0.016–0.017) | 0.019 (0.019–0.020) | 0.020 (0.020–0.030) | 0.030 (0.020–0.031) |
| 16 / 0 | 3.059 (2.863–3.227) | 2.543 (2.334–2.696) | 2.975 (2.815–3.125) | 2.994 (2.874–3.465) |
| 16 / 1 | 1.951 (1.621–2.365) | 1.844 (1.697–2.246) | 1.913 (1.582–2.253) | 2.183 (1.983–2.764) |
| 16 / 2 | 2.561 (2.424–2.813) | 2.307 (2.222–2.752) | 2.814 (2.614–2.924) | 2.904 (2.834–3.054) |
| 65 / 0 | 43.512 (42.391–44.027) | 38.763 (37.045–43.298) | 43.395 (42.224–43.977) | 43.716 (42.704–44.587) |
| 65 / 1 | 25.108 (23.035–28.192) | 26.225 (23.438–29.818) | 24.967 (23.776–28.993) | 28.984 (27.512–32.378) |
| 65 / 2 | 35.735 (35.200–36.426) | 34.234 (31.397–37.201) | 37.817 (36.966–38.368) | 39.229 (37.987–40.060) |
| 161 / 0 | 294.178 (288.414–301.819) | 207.567 (204.093–212.346) | 255.295 (251.430–256.567) | 246.472 (241.574–254.064) |
| 161 / 1 | 143.354 (129.356–160.558) | 135.253 (124.651–146.085) | 142.105 (124.668–146.761) | 155.735 (145.169–161.023) |
| 161 / 2 | 244.494 (235.855–251.851) | 182.092 (175.983–186.953) | 227.163 (225.671–233.352) | 228.325 (225.721–232.250) |

## D40

[Closeness](closeness_centrality.md) uses [D39 inputs](#d39)
with seed 4001. Compare Boost.Graph
[closeness_centrality](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/closeness_centrality.hpp)
with one D27 breadth_first_search per vertex. Record tree-edge
distances with zero at the source and the Boost numeric infinity
sentinel for unreachable vertices. Compare its default reciprocal
for n > 1, zero for singletons. The adapter separately scans the
distances to compute r and S and the other three formulas in
the documented operation order. Time adjacency construction,
all traversals and all measures. Emit six integers per vertex,
r and S followed by binary64 bits of reciprocal, normalized,
local and adjusted. Exact bit comparison is confined to these
small sums. Directed cases are covered by native tests.

The engines matched 48,048 trace lines and 108 timing keys on
each host. At n = 161 all three native medians were lower on
both machines. Only the reciprocal measure uses the reference
centrality primitive directly. The additional measures include
adapter costs.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.018 (0.017–0.019) | 0.013 (0.012–0.016) | 0.040 (0.040–0.050) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.018 (0.017–0.018) | 0.013 (0.013–0.014) | 0.050 (0.040–0.050) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.018 (0.017–0.018) | 0.013 (0.013–0.014) | 0.050 (0.040–0.050) | 0.020 (0.020–0.021) |
| 16 / 0 | 1.531 (1.434–1.949) | 2.157 (2.069–2.257) | 3.215 (2.844–3.526) | 2.043 (1.962–2.143) |
| 16 / 1 | 1.132 (0.970–1.566) | 1.475 (1.349–1.895) | 1.041 (0.932–1.222) | 1.682 (1.362–1.963) |
| 16 / 2 | 1.462 (1.372–1.639) | 1.864 (1.711–2.034) | 1.342 (1.222–1.533) | 1.883 (1.803–2.003) |
| 65 / 0 | 19.618 (18.992–265.310) | 27.391 (26.251–28.757) | 16.825 (16.274–17.436) | 24.718 (23.826–25.228) |
| 65 / 1 | 10.452 (9.471–11.344) | 17.266 (16.576–19.001) | 8.392 (7.691–9.074) | 16.895 (15.414–39.369) |
| 65 / 2 | 15.570 (14.909–16.188) | 21.976 (21.359–24.451) | 14.032 (13.711–14.472) | 23.115 (22.915–23.335) |
| 161 / 0 | 94.157 (92.088–104.946) | 130.915 (127.648–151.129) | 88.944 (86.911–89.325) | 132.880 (130.767–135.765) |
| 161 / 1 | 42.443 (38.558–49.011) | 80.014 (73.126–83.900) | 41.593 (37.056–47.562) | 83.306 (78.048–88.463) |
| 161 / 2 | 76.993 (73.643–81.144) | 110.875 (108.068–126.079) | 78.479 (77.737–79.951) | 125.189 (124.528–127.072) |

### Wave 10 verification

The D37–D40 build input digest was
`7f4f6a871331dafb2b9c733f31ebabaa396d4c895c651573c059731eb012f1df`.
Each clean offline build passed 135 tasks with 579 passes,
zero failures and zero skips in 132 TestSuite runners. The
four additions contributed 15 cases. All four examples
matched their separate package consumers on both hosts.
The two maintained drivers agreed over 5,600 and 108 data
rows excluding timings. The D37 edge snapshot can retain unused List capacity at this revision. A length-bounded copy is under separate verification.

## D41

[FIFO discharge](push_relabel.md) compares Boost.Graph
[push_relabel_max_flow](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/push_relabel_max_flow.hpp).
For n = 2, 16, 129, 513 use terminals 0 and n−1. For i in
1 through n−1 set x to input i.

* Case 0 adds two arcs 0→i of capacities x mod 21 and 5,
  then i→n−1 with capacity (x >> 8) mod 14 when i < n−1.
* Case 1 joins i−1 to i with capacity 32+x mod 11 except
  the final link has capacity one. Add a reverse original of
  capacity x mod 7.
* Case 2 joins i−1 to i with capacity 1+x mod 9. Also add
  arcs from i−1 to (x >> (6j)) mod n with capacities
  (x >> (4j)) mod 31 for j in 0 through 2, omitting loops.

Use directed vecS adjacency with Int64 capacities and a distinct
zero-capacity reverse for each original on the reference side.
Time construction from capacity records, solution, residual
reachability, edge flows and cut extraction. The adapter exposes
residuals in the graph. The native result owns residual pairs.
Check every flow for capacity, balance and equality to its cut.
Emit value, all source flags and all crossing IDs in input order,
reserving 5n+1 integers. Residual reachability is the intersection
of source sides of minimum cuts. This allows different edge flows.
Native tests handle extreme sums and loops.

Each host matched all 30,610 trace lines and 108 timing
keys. Both machines show a pronounced split in case 2 at
n = 513. Samples 0, 1, 5 and 7 left 510–512 vertices on
the source side and took 12.7–14.3 ms in the native solver.
The other five left one or two and took under 30 µs.
The median alone therefore hides a severe cost on some
sink bottlenecks. The initial reverse BFS can become stale
as discharge cuts off a large region. The scalar implementation
retains a worst-case O(V²E) term. A separately validated
gap heuristic is a potential improvement.

AddressSanitizer also passed 58 cases in 13 runners per
host on D41, including both flow solvers, indexed priority
queue, weighted graph algorithms, A*, Johnson, minimum-cost
flow, Prim, D37–40 and vertex betweenness. Use the
[audit flags](audit.md#native-verification).

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 2 / 0 | 0.172 (0.162–0.203) | 0.178 (0.150–0.220) | 0.180 (0.170–0.181) | 0.171 (0.171–0.181) |
| 2 / 1 | 0.160 (0.159–0.178) | 0.157 (0.139–0.172) | 0.170 (0.170–0.181) | 0.171 (0.160–0.191) |
| 2 / 2 | 0.187 (0.170–0.236) | 0.180 (0.162–0.218) | 0.190 (0.180–0.221) | 0.220 (0.170–0.280) |
| 16 / 0 | 0.820 (0.668–0.979) | 2.205 (2.018–2.545) | 0.751 (0.681–0.822) | 2.724 (2.654–7.531) |
| 16 / 1 | 1.247 (0.989–1.347) | 1.866 (1.782–2.211) | 1.172 (0.951–1.292) | 1.733 (1.552–1.833) |
| 16 / 2 | 5.583 (0.725–8.119) | 5.212 (3.618–6.190) | 3.966 (0.701–7.592) | 4.927 (4.197–5.929) |
| 129 / 0 | 5.479 (5.011–206.592) | 16.980 (16.350–18.608) | 5.007 (4.788–5.138) | 18.508 (17.917–19.129) |
| 129 / 1 | 12.107 (8.272–16.571) | 15.137 (14.905–27.367) | 11.608 (8.122–15.183) | 17.236 (16.735–17.977) |
| 129 / 2 | 7.608 (4.731–954.239) | 46.041 (39.446–60.484) | 5.008 (3.626–841.971) | 41.402 (35.754–49.675) |
| 513 / 0 | 28.177 (27.527–28.599) | 69.808 (66.211–70.335) | 19.860 (19.660–20.100) | 67.572 (66.600–68.413) |
| 513 / 1 | 46.489 (31.198–61.997) | 61.281 (60.887–63.272) | 40.641 (25.508–55.174) | 62.344 (61.032–65.519) |
| 513 / 2 | 29.326 (24.683–14248.092) | 167.023 (153.500–229.171) | 18.027 (15.984–13335.700) | 143.287 (140.802–219.071) |

## D42

[Bounded circulation](feasible_circulation.md) compares the
transformed network with Boost.Graph
[edmonds_karp_max_flow](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/edmonds_karp_max_flow.hpp).
Use D41 reference storage. For n = 0, 16, 65, 161 take x from
each vertex i and generate arcs for j=0 and 1. Join i to
(i+1) mod n for j=0 or case 2, otherwise to x mod n. Set
lower a = (x >> (4j)) mod 4 and slack b = (x >> (12+j)) mod 7.
Derive demands from a feasible shipment of a+floor(b/2) for
j=0 and a+b for j=1. In case 1 with n positive subtract 32 at
vertex 0 and add 32 at the last vertex, exceeding available
outgoing capacity.

Time reduction, max flow and certificate recovery. The adapter
uses the same balance equations with one auxiliary arc per
nonzero imbalance on these small inputs. Check every recovered
flow against original bounds and demands or verify the subset
violates its original crossing bounds. Emit feasibility and,
on failure, all flags of the projected minimum source side.
No external claim for unbalanced totals or wide auxiliary arcs.

Both hosts matched 2,926 trace lines and 108 timing keys.
The native medians at n = 161 were lower in all three
panels. At the same size, case 1 produced runs of 678 µs
on AMD and 851 µs on Intel, above every corresponding
reference time. Different maximum-flow algorithms and
nonunique shipment choices limit interpretation.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.152 (0.147–0.192) | 0.032 (0.031–0.033) | 0.150 (0.140–0.160) | 0.040 (0.040–0.050) |
| 0 / 1 | 0.160 (0.147–0.188) | 0.031 (0.030–0.061) | 0.150 (0.150–0.160) | 0.040 (0.040–0.050) |
| 0 / 2 | 0.153 (0.151–0.173) | 0.032 (0.031–0.050) | 0.150 (0.140–0.151) | 0.040 (0.040–0.051) |
| 16 / 0 | 1.228 (0.972–1.441) | 4.280 (3.596–6.100) | 1.032 (0.892–1.232) | 4.337 (3.335–7.441) |
| 16 / 1 | 2.212 (1.157–4.471) | 3.869 (3.501–4.824) | 1.863 (0.861–3.164) | 4.046 (3.416–5.448) |
| 16 / 2 | 1.788 (1.057–2.136) | 3.262 (2.492–3.772) | 1.403 (0.941–1.702) | 3.205 (2.554–4.657) |
| 65 / 0 | 6.065 (4.332–8.340) | 54.293 (45.158–58.267) | 3.946 (3.055–4.516) | 42.884 (37.246–46.350) |
| 65 / 1 | 120.590 (5.246–157.693) | 52.944 (50.031–57.572) | 4.217 (3.716–96.195) | 41.533 (40.271–47.972) |
| 65 / 2 | 7.897 (4.922–12.396) | 36.709 (30.905–38.078) | 6.289 (4.167–9.484) | 27.672 (23.505–29.404) |
| 161 / 0 | 25.223 (19.541–36.902) | 295.476 (282.113–343.105) | 11.728 (10.967–14.632) | 248.335 (232.561–258.300) |
| 161 / 1 | 22.656 (17.843–850.651) | 303.696 (293.112–366.585) | 11.437 (9.284–678.334) | 258.160 (236.387–264.689) |
| 161 / 2 | 20.200 (14.829–30.444) | 172.002 (162.453–183.052) | 12.389 (9.534–16.655) | 150.617 (143.407–156.236) |

## D43

[Global edge cuts](edge_connectivity.md) compare Boost.Graph
[edge_connectivity](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/edge_connectivity.hpp)
on connected simple undirected vecS graphs. For n = 2, 8, 33,
65 and each j < i in increasing i then j order, put g = i−j,
x = input i. Join the pair under these rules.

* Case 0 takes g=1 or g=2 with x mod 3 nonzero.
* Case 1 takes g=1 or both endpoints in the same half, split
  at floor(n/2).
* Case 2 takes min(g,n−g) ≤ 2 or g=5 with odd x.

Time graph preparation and minimum cut from the prepared pairs.
The reference returns edge descriptors. Independently delete
them, scan reachability and check that all and only crossing
edges were removed. Check the native partition against every
original pair. Compare cardinality only, since cuts can differ.
The native tests cover duplicates, loops, disconnection and
graphs with fewer than two vertices.

Both engines matched 264 trace lines and 108 timing keys per
host. At 65 vertices the first two families had lower native
medians on both CPUs. The third, with no bridges and a larger
minimum degree, needed repeated flows and had much higher
medians. Check the spread on AMD for the second family. The
linear-space guarantee does not bound the number of flows by
a constant. These timings predate the replacement of repeated
flows by contraction.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 2 / 0 | 0.250 (0.223–0.285) | 0.106 (0.103–0.131) | 0.131 (0.130–0.160) | 0.140 (0.140–0.161) |
| 2 / 1 | 0.241 (0.218–0.302) | 0.101 (0.100–0.128) | 0.130 (0.130–0.140) | 0.140 (0.130–0.160) |
| 2 / 2 | 0.230 (0.218–0.293) | 0.103 (0.100–0.113) | 0.131 (0.130–0.140) | 0.140 (0.130–0.141) |
| 8 / 0 | 0.990 (0.836–2.242) | 1.273 (1.083–1.660) | 0.621 (0.481–1.443) | 1.122 (1.041–1.472) |
| 8 / 1 | 2.401 (2.323–2.576) | 1.335 (1.225–2.037) | 1.312 (1.302–1.442) | 0.991 (0.981–1.052) |
| 8 / 2 | 1.239 (1.103–1.552) | 1.761 (1.435–2.160) | 0.701 (0.681–0.842) | 1.473 (1.302–2.173) |
| 33 / 0 | 3.630 (3.437–9.032) | 9.990 (9.567–11.388) | 2.013 (1.953–5.368) | 10.756 (10.176–12.008) |
| 33 / 1 | 17.269 (17.126–17.800) | 16.509 (15.728–16.797) | 9.645 (9.615–9.784) | 15.924 (15.033–18.568) |
| 33 / 2 | 101.551 (86.529–115.231) | 22.860 (21.520–27.385) | 54.492 (51.808–56.715) | 16.325 (15.934–16.856) |
| 65 / 0 | 10.920 (4.985–11.703) | 24.787 (23.618–26.407) | 7.931 (3.676–8.182) | 22.283 (21.132–24.327) |
| 65 / 1 | 37.568 (37.121–42.966) | 49.449 (47.587–53.559) | 29.044 (28.974–251.309) | 52.680 (51.878–54.782) |
| 65 / 2 | 242.979 (226.079–308.453) | 67.332 (63.950–75.073) | 214.634 (204.569–234.785) | 45.579 (43.996–48.293) |

## D44

[Minimum-cost circulation](min_cost_circulation.md) compares
Boost.Graph [cycle_canceling](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/cycle_canceling.hpp).
For n = 2, 8, 24, 64 use x from each vertex i. Write triples
as (lower, upper, unit cost).

* Case 0 adds i→(i+1) mod n with (1, 2+x mod 6, (x >> 12) mod 5 − 4).
* Case 1 for i > 0 adds 0→i with (0, 1+x mod 6, (x >> 9) mod 5)
  and i→0 with (0, 1+(x >> 12) mod 6, −1−(x >> 17) mod 7).
* Case 2 for i > 0 adds i−1→i with (1,6,x mod 9), then i→v for
  v=(x >> 9) mod n if v differs from i, with
  (0,4,(x >> 16) mod 21 − 10). Set demands to −1 at vertex
  0 and 1 at n−1. All other demands in all cases are zero.

The lower-bound vector is feasible in every fixture. The adapter
initializes directed vecS residual pairs to (upper−lower,0)
with opposite signed weights. Time preparation, cancellation,
reconstruction and totals. Native time includes D42 feasibility
and certificate generation. The reference starts directly from
the known flow. Check every capacity and balance. Verify native
price inequalities and scan the final reference residual graph
for any remaining negative cycle. Emit exact cost only, allowing
different optimal flows. Extreme arithmetic and infeasible cases
are outside this reference panel.

Both engines matched 264 trace lines and 108 timing keys per
host. Native medians were lower at n = 64 across these three
families, with wide ranges including an Intel ring outlier.
The star at that size was especially costly for both solvers.
The AMD timing ranges overlap substantially there. These small
instances cannot establish a bound on cancellation count.
The timings describe cycle cancellation, since replaced by
capacity scaling.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 2 / 0 | 0.317 (0.260–0.350) | 0.311 (0.169–0.362) | 0.331 (0.281–0.381) | 0.280 (0.170–0.481) |
| 2 / 1 | 0.290 (0.245–0.307) | 0.291 (0.185–0.329) | 0.321 (0.270–0.340) | 0.280 (0.190–0.310) |
| 2 / 2 | 0.255 (0.242–0.275) | 0.134 (0.125–0.196) | 0.260 (0.250–0.291) | 0.140 (0.120–0.181) |
| 8 / 0 | 0.656 (0.613–0.728) | 0.883 (0.784–0.971) | 0.650 (0.611–0.691) | 0.831 (0.741–0.902) |
| 8 / 1 | 1.887 (1.431–2.694) | 4.187 (2.568–5.531) | 1.822 (1.442–2.684) | 3.015 (2.043–4.156) |
| 8 / 2 | 0.483 (0.383–1.181) | 0.792 (0.416–2.346) | 0.481 (0.410–1.041) | 0.671 (0.431–1.823) |
| 24 / 0 | 2.185 (2.100–2.257) | 5.558 (5.090–5.945) | 2.033 (1.973–2.063) | 3.335 (3.114–3.526) |
| 24 / 1 | 33.978 (26.553–41.355) | 65.733 (53.797–76.921) | 35.043 (28.573–45.608) | 43.396 (35.904–52.499) |
| 24 / 2 | 4.836 (3.106–8.146) | 9.982 (6.565–15.143) | 4.347 (2.563–7.141) | 8.423 (5.729–12.809) |
| 64 / 0 | 9.946 (9.760–192.063) | 17.793 (16.191–18.541) | 8.523 (8.353–8.623) | 13.611 (13.129–13.871) |
| 64 / 1 | 627.566 (574.914–766.260) | 1089.753 (1003.546–1273.521) | 679.696 (634.708–780.318) | 702.951 (620.928–793.027) |
| 64 / 2 | 70.707 (40.900–130.186) | 130.655 (81.947–259.000) | 71.708 (39.260–117.277) | 92.099 (56.815–188.535) |

### Wave 11 verification

The D41–D44 build input digest was
`d5c4e3d0784737f235dba81a36d0d0a4fd2d4d464480d830671dccf0bdb00636`.
Each clean offline build passed 139 tasks with 596 passes,
zero failures and zero skips in 136 TestSuite runners. The
four additions contributed 17 cases. All four examples
matched their separate package consumers on both hosts.
The two maintained drivers agreed over 5,600 and 108 data
rows excluding timings. Five test-only unused-variable warnings remain for a follow-up review.

## D45

[Immediate dominators](immediate_dominators.md) against Boost.Graph
[`lengauer_tarjan_dominator_tree`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dominator_tree.hpp).
Rechecked HEAD and the graph gitlink for D45–D48. Use the D25
arc generator with n = 1, 16, 4099, 16385 and entry zero. Construct
Kiln CSR or Boost bidirectional vecS adjacency outside timing. Time a
fresh solve, including the D26 transpose on the native side. Boost
already has incoming rows. Include allocation of explicit time,
parent, DFS order and result maps, marking undiscovered times with
the maximum unsigned size to exclude unreachable predecessors. Use
the seven-argument overload. Set the entry to itself. After timing
emit the V parents, translating null vertices to −1, with n+1
reserved integers. Auxiliary storage is linear on both sides.

Both engines and hosts matched all 338,503 trace lines and
108 timing keys per engine and host. At 16,385 arcs both
native medians were higher in every family. The third family
is particularly sensitive to building a full transpose before
visiting a small reachable region. These measurements include
different initial graph representations.

For this table use the retained-lifetime replay in
`experiments/D45held`, `sources/D45held` and
`profiling/D45held`. Keep the CSR graph alive through the end
timestamp. The first run allowed early destruction. Both
replays matched the original complete traces. The same
`Dnnheld` convention applies to later tables identified as
retained-lifetime replays.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 1 / 0 | 0.216 (0.197–0.247) | 0.052 (0.050–0.082) | 0.210 (0.200–0.250) | 0.070 (0.070–0.080) |
| 1 / 1 | 0.241 (0.226–0.294) | 0.069 (0.066–0.122) | 0.240 (0.230–0.251) | 0.100 (0.090–0.121) |
| 1 / 2 | 0.198 (0.196–0.203) | 0.050 (0.049–0.057) | 0.210 (0.210–0.211) | 0.070 (0.070–0.090) |
| 16 / 0 | 0.612 (0.452–0.843) | 0.237 (0.189–0.326) | 0.611 (0.461–0.771) | 0.220 (0.150–0.300) |
| 16 / 1 | 0.851 (0.812–0.877) | 0.470 (0.465–0.606) | 0.861 (0.841–0.881) | 0.671 (0.571–0.711) |
| 16 / 2 | 0.618 (0.589–0.690) | 0.210 (0.141–0.245) | 0.591 (0.561–0.610) | 0.170 (0.160–0.191) |
| 4099 / 0 | 165.791 (37.407–173.377) | 103.359 (2.694–118.479) | 140.492 (32.659–359.042) | 88.023 (5.638–94.523) |
| 4099 / 1 | 166.457 (163.958–190.554) | 137.235 (129.608–153.520) | 151.008 (146.622–152.130) | 135.865 (135.555–226.382) |
| 4099 / 2 | 76.656 (75.058–79.494) | 8.321 (7.976–8.673) | 70.476 (69.815–72.539) | 8.162 (7.922–8.303) |
| 16385 / 0 | 768.372 (741.672–808.238) | 448.987 (428.039–540.091) | 655.730 (649.250–673.697) | 476.629 (471.682–513.935) |
| 16385 / 1 | 645.768 (633.592–684.575) | 523.424 (504.168–564.830) | 589.750 (588.338–592.234) | 546.545 (544.442–547.387) |
| 16385 / 2 | 309.506 (298.864–324.893) | 30.761 (29.419–31.285) | 279.973 (279.402–281.515) | 30.646 (28.843–32.188) |

## D46

[Trial-limited graph isomorphism](graph_isomorphism.md) against
Boost.Graph [`isomorphism`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/isomorphism.hpp)
with a writable permutation map. Construct CSR or directed vecS
adjacency before timing. Use n = 6, 12, 32, 96 vertices and a
permutation built by appending i then swapping with position
xᵢ mod (i+1). Apply it to the second graph. Case 0 uses a path
with chords i → i+2+(xᵢ mod (n−i−2)) where i+2 < n. Case 1 uses
a directed cycle. In case 2 keep the first cycle and split the
second into two equal cycles before relabeling.

Time the full search including mapping allocation. Kiln has
a million trials available and must finish. Validate each verdict
against construction and every positive witness by checking the
bijection and sorted mapped edge codes n·u+v against all target
arcs after timing. Emit the verdict followed on success by those
sorted codes with 2n+1 slots. Nonunique labelings are immaterial.
This panel covers simple digraphs. Native tests cover loops,
parallel arcs and exhaustion. The scratch bounds are for Kiln,
and the reference provides no matching search budget.

The retained-lifetime replay matched all 4,950 trace lines
and 108 timing keys on each host. At 96 vertices both positive
cases had higher native medians on both CPUs. The negative
case took much longer than a positive cycle on both engines.
The ordering of the negative-case medians changed between CPUs
and the Intel ranges overlap. The trial budget remains important
even for small graphs with repeated degree signatures.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 6 / 0 | 2.461 (2.282–2.562) | 0.795 (0.738–0.932) | 1.542 (1.492–1.623) | 0.822 (0.811–0.842) |
| 6 / 1 | 1.952 (1.860–2.121) | 0.644 (0.599–0.671) | 1.182 (1.162–1.242) | 0.631 (0.621–0.641) |
| 6 / 2 | 2.727 (2.643–2.916) | 0.860 (0.847–0.904) | 1.652 (1.633–1.673) | 0.711 (0.711–0.732) |
| 12 / 0 | 4.362 (4.304–4.564) | 1.716 (1.609–1.891) | 2.935 (2.915–3.014) | 1.412 (1.352–1.442) |
| 12 / 1 | 3.141 (3.062–3.283) | 1.026 (0.991–1.087) | 1.983 (1.953–2.033) | 0.991 (0.981–1.001) |
| 12 / 2 | 6.293 (6.135–6.425) | 2.205 (2.199–2.236) | 4.166 (4.146–4.216) | 1.432 (1.422–1.443) |
| 32 / 0 | 11.352 (11.081–11.707) | 5.041 (4.508–5.365) | 7.602 (7.501–7.722) | 4.036 (3.736–4.356) |
| 32 / 1 | 7.121 (7.039–7.514) | 2.603 (2.566–2.720) | 4.737 (4.697–7.451) | 2.553 (2.483–2.814) |
| 32 / 2 | 32.975 (30.744–33.208) | 14.065 (13.979–14.402) | 21.533 (21.502–21.553) | 7.831 (7.772–7.882) |
| 96 / 0 | 31.646 (31.274–263.701) | 21.053 (20.252–22.715) | 24.247 (23.505–40.882) | 15.834 (15.684–17.296) |
| 96 / 1 | 17.070 (16.993–17.404) | 11.029 (10.812–11.170) | 13.861 (13.821–15.644) | 11.057 (10.786–12.179) |
| 96 / 2 | 180.433 (165.290–212.944) | 187.583 (185.474–213.195) | 180.393 (179.741–184.919) | 151.118 (144.739–151.989) |

## D47

[Certified planarity](planarity.md) against Boost.Graph
[`boyer_myrvold_planarity_test`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/boyer_myrvold_planar_test.hpp)
with embedding and Kuratowski outputs on an undirected vecS graph
with consecutive edge indices. Use n = 6, 16, 65, 257. Construct
the edge records and Boost adjacency outside timing. Shuffle by
swapping i with x at index i mod n reduced modulo i+1, counting
down from the last edge to one.

* Case 0 starts with edge 0–1. Link i ≥ 2 to 0 and 1 and
  i ≥ 3 also to i−1. Case 1 joins each vertex to its predecessor
  unless i mod 4 is zero, and to i−4 where present.
* Case 2 subdivides K₃,₃. Visit edges (j div 3, 3+j mod 3) in
  order j=0…8. Distribute vertices 6 through n−1 consecutively
  across those paths in equal groups with remainder assigned
  to earlier paths first.
* Case 3 joins i to every earlier vertex within four positions.
  Case 4 adds the path edges plus i to xᵢ mod (i−1) for i≥2.

Time one fresh decision with certificate allocation. Native time
includes internal checking and any repeated minimization probes.
After timing check both results, independently count reference
darts and face cycles, and verify any Boost obstruction by
[`is_kuratowski_subgraph`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/is_kuratowski_subgraph.hpp).
The latter permits contractions beyond degree-two suppression.
Emit the verdict and on success total darts and sphere face count,
reserving three integers. Embeddings and selected edge sets need
not coincide. These five families are connected simple graphs.

An additional untimed decision replay (`D47all`) uses the same
build settings and the Boolean Boost overload. For each mask
0 through 2²¹−1 on seven vertices, enumerate pairs (u,v) in
ascending v then u with u<v, assigning bits from least significant.
Then use seed 4703 for k=0…4095. Use n=8+(k mod 248) and
n+(k mod (n+1)) edges per graph. After each stream step use the
64-bit state shifted right by 32 and 12 respectively, each reduced
modulo n, for the two endpoints. Emit one decision per line.
Kiln constructs and validates the certificate on every call.

All 638 normalized trace lines and 180 timing keys matched
on both hosts. The additional 2,101,248 decisions also agreed.
Among the 2,097,152 simple graphs, 1,823,707 were planar.
Among the 4,096 multigraphs, 273 were planar. Check witnesses
against their own graph, including both endpoints of every dart
or every selected original edge.

At n = 257 native medians were lower in cases 0–2 on both
machines. Cases 3 and 4 had substantially higher native medians.
Repeated obstruction minimization can dominate a negative
decision when many vertices remain after path suppression.
The native witness requirement is stricter than the reference
checker on contractions.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 6 / 0 | 4.948 (4.776–5.103) | 6.058 (5.776–6.348) | 7.762 (7.551–7.892) | 3.936 (3.766–8.593) |
| 6 / 1 | 2.939 (2.882–3.368) | 3.191 (3.018–3.489) | 4.868 (4.767–5.127) | 2.324 (2.283–2.414) |
| 6 / 2 | 13.983 (13.764–16.864) | 3.992 (3.688–4.090) | 11.167 (11.076–11.297) | 3.956 (3.746–4.266) |
| 6 / 3 | 24.054 (23.129–26.506) | 4.429 (4.180–4.667) | 18.288 (18.088–18.779) | 4.416 (4.306–4.607) |
| 6 / 4 | 3.774 (3.274–4.224) | 4.664 (4.474–4.767) | 3.075 (3.015–3.165) | 3.305 (3.095–3.406) |
| 16 / 0 | 10.618 (10.279–10.954) | 17.241 (16.470–18.400) | 9.374 (9.254–9.454) | 18.117 (17.146–19.579) |
| 16 / 1 | 7.716 (7.419–7.950) | 12.855 (12.582–13.005) | 6.961 (6.820–7.080) | 13.000 (12.950–13.470) |
| 16 / 2 | 13.337 (13.073–14.942) | 9.807 (9.645–10.188) | 13.400 (13.290–13.460) | 9.033 (8.833–9.294) |
| 16 / 3 | 47.142 (46.467–283.384) | 10.398 (9.395–11.531) | 46.951 (46.350–49.925) | 9.555 (8.793–10.476) |
| 16 / 4 | 59.266 (45.181–80.711) | 11.594 (9.970–14.185) | 61.363 (47.782–85.209) | 10.416 (9.023–12.680) |
| 65 / 0 | 33.639 (33.430–36.075) | 67.871 (66.884–71.177) | 37.657 (37.086–42.214) | 59.720 (58.879–65.128) |
| 65 / 1 | 27.538 (26.846–29.120) | 57.873 (55.032–58.529) | 29.495 (29.094–29.795) | 47.251 (45.890–48.413) |
| 65 / 2 | 22.509 (22.356–23.233) | 34.281 (33.630–35.280) | 24.437 (24.276–24.657) | 28.943 (28.443–33.961) |
| 65 / 3 | 111.195 (109.716–114.438) | 30.135 (28.291–32.714) | 116.636 (115.104–119.941) | 26.851 (24.868–31.006) |
| 65 / 4 | 221.814 (205.589–292.119) | 34.941 (29.220–37.594) | 212.872 (199.982–293.112) | 27.732 (24.587–29.524) |
| 257 / 0 | 136.968 (135.553–146.451) | 276.996 (265.609–318.217) | 141.744 (140.663–142.094) | 230.408 (224.629–241.354) |
| 257 / 1 | 113.273 (111.438–114.593) | 220.239 (218.840–231.439) | 114.633 (114.423–117.428) | 185.039 (183.647–189.186) |
| 257 / 2 | 59.157 (58.711–60.236) | 119.556 (118.419–121.007) | 62.664 (62.143–63.506) | 100.912 (100.432–104.899) |
| 257 / 3 | 447.273 (442.196–452.855) | 101.838 (97.366–107.120) | 474.407 (470.209–475.688) | 107.783 (92.891–110.787) |
| 257 / 4 | 606.411 (504.777–793.744) | 99.989 (96.221–104.039) | 602.559 (512.855–750.032) | 85.579 (81.152–89.044) |

## D48

[Face walks](planar_faces.md) against Boost.Graph
[`graph::planar_face_traversal`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/planar_face_traversal.hpp)
on undirected vecS adjacency with edge indices. Use n = 4, 16,
513, 4099 vertices. Supply identical rotations directly. Cases
0 and 1 attach each i ≥ 1 to 0 or xᵢ mod i respectively, with
the parent endpoint first and rows in input order. Case 2 starts
with spokes from 0 to vertices 1 through n−1 in order. Connect
successive rim vertices into a cycle, ending at 1. Put each rim
vertex's spoke first, then its edge from the preceding vertex,
then the one to the next vertex. Case 3 joins i−1 to i with
1+(xᵢ mod 4) edges for each i≥1. Reverse the order of each
bundle at i, keeping the previous bundle before the next.

Prepare the graph and rotation before timing. Include traversal
and face list allocation. Native timing includes validation.
The reference visitor appends a row per face, reconstructing
each dart from the current vertex and edge index. Boost uses
per-edge sets and maps and caches the edges. Validate each
reference step against the supplied rotation, verify Euler
and complete coverage, rotate walks to their least dart and
sort them by first dart outside timing. Emit each length and
all darts, reserving 12n integers. These graphs exclude loops
and the isolated singleton, which have explicit native tests.

The retained-lifetime replay matched 788,637 trace lines and
144 timing keys on each host. At 4,099 vertices the native
median was lower on each CPU in every family. The reference
maintains sets and maps and reconstructs darts in a visitor.
The native code starts from explicit dart identifiers. These
are end-to-end costs with the supplied representations.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 4 / 0 | 0.300 (0.291–0.343) | 0.419 (0.372–0.451) | 0.271 (0.260–0.300) | 0.490 (0.481–0.510) |
| 4 / 1 | 0.285 (0.279–0.327) | 0.390 (0.364–0.479) | 0.280 (0.261–0.300) | 0.511 (0.481–0.561) |
| 4 / 2 | 0.496 (0.486–0.524) | 0.930 (0.868–2.366) | 0.491 (0.480–0.501) | 0.941 (0.931–0.971) |
| 4 / 3 | 0.588 (0.464–0.690) | 1.632 (0.830–2.183) | 0.581 (0.430–0.661) | 1.503 (0.972–1.943) |
| 16 / 0 | 0.776 (0.760–0.810) | 2.621 (2.500–3.193) | 0.671 (0.671–0.691) | 2.624 (2.524–2.874) |
| 16 / 1 | 0.882 (0.860–0.946) | 2.956 (2.721–3.101) | 0.842 (0.821–0.892) | 3.045 (2.945–3.465) |
| 16 / 2 | 1.934 (1.907–2.016) | 5.887 (5.589–6.423) | 1.682 (1.672–1.722) | 5.639 (5.518–5.838) |
| 16 / 3 | 2.314 (2.126–2.744) | 7.562 (6.625–8.749) | 1.993 (1.813–2.274) | 7.291 (6.570–8.162) |
| 513 / 0 | 15.354 (14.732–15.433) | 66.816 (65.985–74.500) | 14.602 (14.492–14.792) | 71.988 (71.878–73.170) |
| 513 / 1 | 23.637 (22.918–25.108) | 87.529 (86.461–94.313) | 21.322 (21.162–23.195) | 82.715 (81.764–84.087) |
| 513 / 2 | 51.840 (49.807–54.560) | 150.549 (145.178–160.769) | 48.193 (47.823–48.834) | 156.436 (155.455–158.840) |
| 513 / 3 | 72.232 (68.458–74.044) | 214.514 (204.094–236.339) | 65.399 (63.145–68.233) | 209.386 (201.885–219.571) |
| 4099 / 0 | 120.601 (112.709–133.128) | 550.320 (528.497–707.812) | 118.138 (113.231–123.797) | 705.755 (699.977–744.844) |
| 4099 / 1 | 221.738 (210.630–231.570) | 766.464 (751.276–790.433) | 193.392 (192.411–194.874) | 907.871 (900.059–938.987) |
| 4099 / 2 | 379.606 (370.285–419.668) | 1332.555 (1274.666–1436.292) | 404.291 (394.546–411.542) | 1486.393 (1483.069–1495.668) |
| 4099 / 3 | 534.082 (530.028–560.988) | 1742.843 (1706.399–1822.613) | 524.872 (519.575–530.120) | 1976.884 (1958.746–2078.267) |

### Wave 12 verification

The D45–D48 build input digest was
`94f3deb8e3532f22f5538e6380211b8e695e0cd73143b85baef565242d0dcc3c`.
Both hosts passed 143 clean offline tasks with 614 passes, zero
failures and zero skips in 140 TestSuite runners. The four
additions contributed 18 cases. All four examples matched
separate package consumers. The maintained drivers agreed
on 5,600 and 108 data rows excluding timings.

## D49

[Signed area](signed_area.md) against Boost.Geometry
[`area`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/area.hpp)
with the [Cartesian strategy](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/strategy/cartesian/area.hpp).
Verified HEAD and the geometry gitlink again for wave 13.
Use n = 3, 16, 4099, 65537 to prepare monotone simple rings.

* Cases 0 and 1 start at (0,0), then (n−1,0), then
  (i,1+(xᵢ mod 1024)) in decreasing i from n−1 to zero. Case 1
  translates by (+999000000,−999000000) and reverses the order.
* Case 2 starts along the bottom of the full B25 box from left
  to right. Walk the top in decreasing i with horizontal position
  −10⁹+floor(2·10⁹i/(n−1)) and height 10⁹−(xᵢ mod 1024).
  Append the first vertex to close explicitly.

For Boost use a counterclockwise ring type with the corresponding
closure flag, point_xy of long long, and signed __int128 strategy
arithmetic. Double the horizontal coordinate before timing so
halving the result inside the strategy loses no half units.
Time a single area call over a prepared ring with O(1) scratch,
including native domain checks. Emit the full signed doubled area
as one checked Int. For these simple rings it fits. Native tests
cover larger winding sums and invalid inputs.

Both hosts matched all 264 trace lines and 108 timing keys on
the retained-lifetime replay. At n = 65,537 the native medians
were lower for cases 0 and 1 and higher for case 2 on both
CPUs. The explicit-closure fixture also changes coordinates.
These comparisons cannot isolate the cost of the closure
policy.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 3 / 0 | 0.039 (0.039–0.042) | 0.030 (0.027–0.032) | 0.020 (0.020–0.030) | 0.030 (0.020–0.030) |
| 3 / 1 | 0.040 (0.039–0.049) | 0.029 (0.028–0.030) | 0.020 (0.020–0.030) | 0.020 (0.020–0.030) |
| 3 / 2 | 0.041 (0.041–0.043) | 0.016 (0.015–0.018) | 0.030 (0.020–0.030) | 0.020 (0.020–0.030) |
| 16 / 0 | 0.071 (0.070–0.073) | 0.048 (0.047–0.050) | 0.031 (0.030–0.040) | 0.040 (0.040–0.041) |
| 16 / 1 | 0.072 (0.070–0.111) | 0.048 (0.044–0.050) | 0.040 (0.030–0.040) | 0.040 (0.040–0.041) |
| 16 / 2 | 0.089 (0.087–0.094) | 0.028 (0.027–0.029) | 0.040 (0.030–0.040) | 0.030 (0.020–0.030) |
| 4099 / 0 | 10.652 (10.429–10.686) | 5.886 (5.834–6.187) | 5.338 (5.318–5.348) | 5.488 (5.478–5.508) |
| 4099 / 1 | 4.780 (4.760–10.582) | 5.872 (5.769–6.119) | 5.368 (5.358–5.388) | 5.478 (5.468–5.498) |
| 4099 / 2 | 4.816 (4.662–4.901) | 4.069 (3.782–5.164) | 5.358 (5.328–5.368) | 3.495 (3.485–3.515) |
| 65537 / 0 | 77.259 (76.381–81.473) | 93.708 (92.042–102.419) | 85.068 (84.968–87.191) | 87.682 (87.622–89.295) |
| 65537 / 1 | 77.206 (75.880–77.335) | 92.195 (91.582–97.892) | 85.038 (84.938–85.138) | 87.712 (87.642–89.986) |
| 65537 / 2 | 75.947 (73.968–77.382) | 66.890 (66.648–75.625) | 85.079 (85.049–89.245) | 55.954 (55.824–57.346) |

## D50

[Exact centroid](polygon_centroid.md) against Boost.Geometry
[`centroid`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/centroid.hpp)
with [Bashein–Detmer strategy](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/strategies/cartesian/centroid_bashein_detmer.hpp).
Use D49 rings at n = 3, 16, 513, 4099 without doubling coordinates.
Represent every Boost coordinate and strategy accumulator with
`boost::rational<boost::multiprecision::cpp_int>`. The original
Multiprecision rational backend cannot compile the strategy's
floating classification check on this revision.

The [Multiprecision gitlink](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp)
is `a585504efa59a27ab9c1a2d4f1daca6b152f6588` (BSL 1.0).
The [Rational gitlink](https://github.com/boostorg/rational/blob/421b19c3eaa3fc8019b435faeb02666ad929493b/include/boost/rational.hpp)
is `421b19c3eaa3fc8019b435faeb02666ad929493b`. This particular
header has Paul Moore's 1999 permissive notice requiring retention
of its copyright notice, distinct from the project-level Boost
license. Keep it with the ignored checkout. No upstream code ships.

Time one fresh solve per prepared ring. Boost reduces arbitrary
precision rationals throughout. Native accumulators are fixed width
and only the final triple is reduced. After timing convert the two
reference denominators to their least common multiple. Encode x,
y and the common denominator, each as a negative flag followed by
two base-10¹⁵ magnitude digits, most significant first. Reserve
nine integers. The simple-polygon bound puts all values below
10³⁰. Zero-area behavior is checked independently in Mojo.

All 1,320 lines and 108 timing keys matched on both machines
after extending lifetimes. Native medians were lower at 4,099
vertices for all three workloads. The adapters have very
different arithmetic costs and supported ranges. These results
apply to the stated bounded inputs only.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 3 / 0 | 0.084 (0.055–0.131) | 7.381 (7.300–7.487) | 0.070 (0.050–0.090) | 6.489 (6.419–6.610) |
| 3 / 1 | 0.077 (0.062–0.092) | 7.633 (7.544–7.830) | 0.070 (0.060–0.081) | 6.910 (6.831–6.980) |
| 3 / 2 | 0.122 (0.074–0.158) | 8.815 (8.706–9.049) | 0.101 (0.070–0.130) | 7.311 (7.130–7.341) |
| 16 / 0 | 0.117 (0.102–0.144) | 26.100 (25.625–26.402) | 0.100 (0.090–0.111) | 22.294 (22.224–22.413) |
| 16 / 1 | 0.129 (0.107–0.141) | 26.876 (26.182–28.222) | 0.120 (0.100–0.130) | 23.195 (23.045–23.345) |
| 16 / 2 | 0.302 (0.269–0.366) | 31.081 (30.647–32.925) | 0.221 (0.201–0.270) | 24.327 (24.287–24.567) |
| 513 / 0 | 1.480 (1.464–1.565) | 731.694 (710.342–784.620) | 1.332 (1.322–1.352) | 637.872 (629.270–663.601) |
| 513 / 1 | 1.524 (1.458–1.595) | 738.190 (705.725–789.618) | 1.332 (1.312–1.362) | 650.001 (638.294–656.571) |
| 513 / 2 | 1.562 (1.478–1.588) | 814.540 (801.342–835.571) | 1.392 (1.372–1.403) | 672.305 (670.502–675.159) |
| 4099 / 0 | 11.020 (10.466–11.460) | 5683.294 (5673.716–5752.403) | 10.015 (9.976–10.035) | 5236.965 (5070.684–5281.162) |
| 4099 / 1 | 11.042 (10.906–11.202) | 5768.967 (5692.847–5903.174) | 10.076 (10.025–10.106) | 5235.893 (5162.793–5400.372) |
| 4099 / 2 | 11.303 (11.224–11.403) | 6475.036 (6387.132–14311.312) | 10.115 (10.095–10.135) | 5371.708 (5365.188–5392.670) |

## D51

[Segment projection](segment_projection.md) compares Boost.Geometry
[`comparable_distance`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/comparable_distance.hpp)
and [`closest_points`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/closest_points.hpp)
using [Cartesian projection](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/strategies/cartesian/distance_projected_point.hpp)
and the [D50 Multiprecision pin](#d50) with
[`cpp_rational_backend`](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/rational_adaptor.hpp)
and expression templates off. Squared distance requires no root.
Set n = 1, 16, 257, 1025.

* Cases 0 and 1 use p = (x mod 257−128,(x >> 8) mod 257−128)
  and a = (−19,13). End at (47,−32) or a respectively.
* Case 2 takes p coordinates from x and 31x, each reduced
  modulo 2000000001 then decreased by 10⁹. Start at
  (−10⁹,10⁹−(x >> 9)) and end at (10⁹−(x >> 11),−999999999).

Time n projections including writes to a reserved answer list.
The reference calculates closest point and squared distance
in separate calls on prepared arbitrary-precision inputs. Native
code shares the dot product and squared length. Emit the reduced
squared numerator and denominator followed by the D50 point
triple. Use the sign flag and **three** base-10¹⁵ magnitude digits
per field, reserving 20n integers. An initial two-digit adapter
narrowed the leading quotient beyond signed 64 bits. Discard that
run. The three-digit form covers even the full signed 128-bit
magnitude and preserves every result.

The three-digit replay agreed over 857,472 trace lines and
108 timing keys on each host. At 1,025 queries, both CPUs had
the lowest native median for the zero-length segments and
highest for case 2. Native medians were below the two-call
reference in each case at that size. The measurements combine
representation, number of calls and arithmetic differences.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 1 / 0 | 0.021 (0.016–0.142) | 2.207 (1.885–2.809) | 0.020 (0.020–0.090) | 2.003 (1.783–2.744) |
| 1 / 1 | 0.017 (0.016–0.017) | 1.913 (1.882–1.954) | 0.020 (0.020–0.020) | 1.803 (1.772–1.853) |
| 1 / 2 | 0.335 (0.304–0.392) | 3.596 (3.480–3.897) | 0.200 (0.190–0.231) | 3.265 (3.134–3.565) |
| 16 / 0 | 0.414 (0.263–0.484) | 37.596 (34.883–38.699) | 0.311 (0.220–0.371) | 36.295 (33.791–38.699) |
| 16 / 1 | 0.058 (0.058–0.063) | 30.711 (30.562–30.830) | 0.060 (0.060–0.061) | 29.825 (29.724–29.995) |
| 16 / 2 | 5.285 (5.147–5.417) | 61.013 (60.181–63.733) | 3.064 (3.015–3.185) | 52.699 (52.449–55.474) |
| 257 / 0 | 7.176 (6.244–7.770) | 593.645 (578.702–599.765) | 4.406 (3.786–4.757) | 573.436 (558.714–578.353) |
| 257 / 1 | 0.937 (0.928–0.950) | 488.937 (487.879–516.086) | 0.761 (0.761–0.782) | 478.903 (477.360–481.587) |
| 257 / 2 | 84.816 (83.894–85.105) | 1055.088 (1049.357–1088.618) | 50.316 (49.755–51.527) | 911.696 (907.420–915.793) |
| 1025 / 0 | 36.986 (35.050–42.002) | 2382.589 (2350.565–2418.647) | 19.419 (18.088–20.401) | 2288.714 (2270.447–2297.849) |
| 1025 / 1 | 3.943 (3.861–4.079) | 1960.815 (1951.867–1986.264) | 2.974 (2.954–2.984) | 1917.945 (1915.862–1920.408) |
| 1025 / 2 | 337.047 (335.346–351.451) | 9567.874 (9501.131–9637.204) | 199.381 (198.680–200.072) | 3688.458 (3682.959–3690.551) |

## D52

[Arc-length index](polyline_index.md) compared with Boost.Geometry
[`line_interpolate`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/line_interpolate.hpp)
and [`length`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/length.hpp)
on a Cartesian binary64 linestring. Use n = 4, 64, 1025, 8193
vertices. Start at the origin. At i≥1 step by 2 raised to
((xᵢ >> 5) mod 4), negated if bit 0 is set, along the horizontal
axis if bit 1 is set or vertical otherwise. Case 4 replaces
steps at i not divisible by four with zero.

* Case 0 times building the native index or computing only
  the reference length. Emit total length.
* Cases 1 and 3 time a fresh index per query for one and 64
  requests respectively, including disposal. Cases 2 and 4
  prebuild the index outside timing and issue 64 requests.
  Boost traverses the supplied line directly for each query.
  Replay case 2's identical stream for case 3, then continue
  after that segment of the stream.

Query j at (x indexed by j mod n, reduced modulo 2·length+1)
divided by two. Steps are powers of two, so each fraction and
coordinate is exactly binary representable. Store results in
preallocated buffers during timing. Afterwards require exact
half-integer coordinates and emit each pair doubled. Reserve
128 integers. Invalid inputs and distances are native tests.
One retained index has 24n logical payload bytes on these
machines, in addition to the supplied path. Rebuilding repeats
the allocation, copy and prefix passes for every query.

Both hosts agreed on all 17,248 lines and 180 keys after
retaining the inputs. At 8,193 vertices the 64-query native
medians with reuse were 4.983 µs on Intel and 1.412 µs on AMD,
versus 3860.642 and 1717.562 µs with a fresh index each time.
One fresh query lost to direct Boost traversal on both hosts at
that size. Computing just the length was also cheaper than
building an index there.

An independent memory run built paths (i,i mod 3) with exactly
n slots for the four sizes then 1,048,577 in one process. With
16n bytes of input, the last index kept 25,165,848 buffer bytes
plus a 48-byte handle on either CPU. Linux process VmHWM rose
from 15,012 to 66,312 KiB on Intel and from 10,496 to 51,968
KiB on AMD. These single high-water marks include the runtime,
allocator, input and previous runs. They do not predict overhead
for callers with unused input capacity.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 4 / 0 | 0.044 (0.041–0.051) | 0.042 (0.040–0.047) | 0.100 (0.090–0.110) | 0.020 (0.020–0.030) |
| 4 / 1 | 0.066 (0.056–0.088) | 0.045 (0.025–0.072) | 0.130 (0.110–0.140) | 0.030 (0.020–0.040) |
| 4 / 2 | 0.317 (0.290–0.383) | 0.445 (0.334–0.615) | 0.681 (0.631–1.252) | 0.280 (0.210–0.340) |
| 4 / 3 | 2.703 (2.566–2.878) | 0.448 (0.321–0.600) | 2.845 (2.714–6.280) | 0.291 (0.181–0.330) |
| 4 / 4 | 0.247 (0.243–0.250) | 0.081 (0.078–0.084) | 0.270 (0.261–0.280) | 0.060 (0.050–0.060) |
| 64 / 0 | 0.245 (0.230–0.261) | 0.238 (0.218–0.251) | 0.240 (0.230–0.241) | 0.110 (0.100–0.111) |
| 64 / 1 | 0.277 (0.260–0.292) | 0.158 (0.038–0.217) | 0.260 (0.250–0.291) | 0.070 (0.020–0.120) |
| 64 / 2 | 0.831 (0.668–0.847) | 7.807 (6.620–8.797) | 0.621 (0.571–0.711) | 3.836 (2.954–4.547) |
| 64 / 3 | 17.249 (16.974–18.313) | 7.697 (6.435–8.542) | 16.625 (16.475–79.590) | 3.545 (2.694–4.076) |
| 64 / 4 | 0.668 (0.618–0.738) | 7.746 (5.885–8.994) | 0.561 (0.551–0.601) | 3.845 (2.654–4.677) |
| 1025 / 0 | 3.318 (3.304–3.327) | 2.821 (2.756–2.950) | 3.365 (3.365–3.375) | 1.442 (1.432–1.443) |
| 1025 / 1 | 3.358 (3.347–3.387) | 1.169 (0.205–2.584) | 3.405 (3.395–3.435) | 0.611 (0.110–1.372) |
| 1025 / 2 | 1.446 (1.355–1.560) | 91.362 (83.154–118.029) | 1.051 (1.002–1.102) | 50.446 (46.781–56.084) |
| 1025 / 3 | 227.906 (212.172–255.802) | 90.998 (82.826–117.839) | 218.580 (218.219–222.005) | 50.456 (46.019–55.944) |
| 1025 / 4 | 1.326 (1.184–1.363) | 88.853 (84.784–109.592) | 0.982 (0.901–1.062) | 49.024 (47.231–57.466) |
| 8193 / 0 | 29.145 (28.883–61.077) | 22.116 (21.958–22.287) | 26.641 (26.620–27.041) | 11.387 (11.367–11.388) |
| 8193 / 1 | 60.898 (60.557–135.048) | 13.258 (1.748–26.775) | 26.690 (26.640–29.515) | 6.730 (0.751–13.541) |
| 8193 / 2 | 4.983 (4.159–5.548) | 708.694 (626.741–803.667) | 1.412 (1.292–1.543) | 388.217 (343.088–451.461) |
| 8193 / 3 | 3860.642 (3847.461–3908.267) | 702.944 (627.111–796.277) | 1717.562 (1714.428–1720.477) | 391.702 (341.155–445.373) |
| 8193 / 4 | 4.119 (4.057–11.394) | 711.350 (674.361–760.085) | 1.442 (1.292–1.552) | 397.770 (360.824–408.256) |

### Wave 13 verification

The D49–D52 build input digest was
`3fe070eccec2518fa224818e750ff4807aa340e85fac4e3c12f9d5db57a72c72`.
Each clean offline build passed 147 tasks with 631 passes,
zero failures and zero skips in 144 TestSuite runners. The
four additions contributed 17 cases. All four examples
matched their separate package consumers on both hosts.
The two maintained drivers agreed over 5,600 and 108 data
rows excluding timings. Both AddressSanitizer runs also passed
48 cases covering D42–D52. The storage review following D60
tracks input capacity separately.

## D53

[Ring simplicity](ring_simplicity.md) compares Boost.Geometry
[`is_simple`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/is_simple.hpp).
Use a closed integer Cartesian **linestring**. The
[ring dispatch](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/detail/is_simple/areal.hpp)
assumes polygon validity and checks duplicates. The
[linear dispatch](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/detail/is_simple/linear.hpp)
tests spikes and self-intersections.

The native timings below predate the O(n log n) sweep and describe the
all-pairs scan it replaced.

Use seed 5301. Start with (0,0), (n−1,0) followed by
(i,1+xᵢ mod 128) for i descending from n−1 to zero. Repeat
the first point at the end. Case 0 keeps this simple ring.
Case 1 exchanges the bottom vertices before closure to force
a crossing. Case 2 returns to the preceding upper vertex just
after i = floor(n/2). Time one decision on prepared storage.
Consume the native witness but emit only the shared Boolean.
Short rings, closure variants, coordinate rejection and witness
selection have native tests.

### Reference discrepancy

The closed-linestring predicate disagreed on all 22 generated
simple inputs at n = 129 and 1025, counting the two warmups
and nine measured fixtures once each. Removing upper vertices
while preserving the disagreement on the first n = 129 input
on AMD left this 17-edge example with implicit closure.

```text
(0,0) (128,0) (128,93) (24,16) (23,122) (21,80) (20,104)
(17,79) (14,89) (13,43) (10,47) (8,15) (6,102) (4,64)
(3,115) (1,94) (0,103)
```

The upper chain decreases strictly in x and stays above the
base. Only its endpoints touch the two vertical sides. The
closed linestring returned false while the corresponding ring
passed validity. Changing the linestring coordinate type to
binary64 also failed to match the full panel. Keep that gap open.
The timed reference below uses
[`is_valid`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/is_valid.hpp)
on a closed integer counterclockwise ring. This includes
orientation and size checks. Every simple input here has the
declared orientation. A crossing or spike invalidates the other
cases regardless of their winding. Record the separate
linestring decision outside timing for each replay.

The ring-validity replay matched 264 trace lines and 108 timing
keys per host. The counterexample above also reproduced on both.
At n = 1,025 native medians exceeded the reference on cases 0
and 2 by large margins. Searching all nonadjacent pairs has a
quadratic worst case. The deliberately early crossing in case 1
made rejection cheaper on these fixtures.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 4 / 0 | 0.107 (0.097–0.121) | 0.129 (0.115–0.150) | 0.110 (0.090–0.120) | 0.150 (0.130–0.160) |
| 4 / 1 | 0.064 (0.062–0.081) | 0.195 (0.166–0.247) | 0.060 (0.060–0.080) | 0.230 (0.190–0.360) |
| 4 / 2 | 0.070 (0.063–0.075) | 0.020 (0.019–0.022) | 0.070 (0.060–0.080) | 0.020 (0.020–0.030) |
| 17 / 0 | 0.851 (0.802–0.915) | 0.322 (0.290–0.396) | 0.752 (0.731–0.781) | 0.331 (0.271–0.360) |
| 17 / 1 | 0.170 (0.148–0.225) | 0.276 (0.258–0.895) | 0.160 (0.150–0.211) | 0.280 (0.251–0.802) |
| 17 / 2 | 0.623 (0.600–0.672) | 0.027 (0.026–0.030) | 0.561 (0.551–0.581) | 0.030 (0.030–0.030) |
| 129 / 0 | 36.608 (35.968–36.805) | 5.277 (4.388–6.559) | 32.549 (32.268–32.819) | 4.677 (3.976–5.969) |
| 129 / 1 | 1.085 (0.988–1.262) | 1.852 (1.746–2.030) | 0.961 (0.931–1.062) | 1.492 (1.442–1.593) |
| 129 / 2 | 28.481 (26.416–33.995) | 0.099 (0.091–0.125) | 24.327 (23.996–24.557) | 0.081 (0.080–0.091) |
| 1025 / 0 | 2119.221 (2112.079–2131.641) | 98.765 (91.155–103.292) | 1897.064 (1891.185–1905.817) | 70.967 (67.562–103.226) |
| 1025 / 1 | 8.821 (8.509–9.364) | 31.675 (29.011–33.038) | 7.271 (7.211–7.471) | 18.568 (18.067–24.587) |
| 1025 / 2 | 1591.122 (1584.171–1642.843) | 0.621 (0.577–0.703) | 1422.327 (1416.599–1425.572) | 0.531 (0.521–0.631) |

## D54

[Ring convexity](ring_convexity.md) compares Boost.Geometry
[`is_convex`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/is_convex.hpp)
on open simple integer rings. Declare reference winding to match
the fixture. Time one query on prepared input. Consume the full
native answer, emit just the shared weak convexity decision.
Strictness, winding and invalid cases have native checks.

Seed 5401. Translate all y by x₀ mod 100000. Case 0 consists of
(i,i²) for 0 ≤ i < n. Case 1 takes (i,0) followed by (n−1,1)
and (0,1), then reverses the ring. Case 2 modifies case 0 at
i = floor(n/2) by raising that point by 2 + xᵢ mod 7. The
displacement exceeds the second difference threshold for a
reflex angle and remains strictly below the closing chord for
n ≥ 9. Native timing includes the area, bounds and local checks.

Both engines matched 264 trace lines and 108 timing keys on
each host. At 8,193 vertices the native medians were higher in
all three cases on both CPUs. The extra winding and degeneracy
work is included throughout. The open-ring comparison does
not validate the simple-ring precondition.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 9 / 0 | 0.106 (0.103–0.137) | 0.064 (0.060–0.081) | 0.040 (0.040–0.051) | 0.060 (0.060–0.061) |
| 9 / 1 | 0.128 (0.125–0.130) | 0.046 (0.044–0.048) | 0.060 (0.050–0.060) | 0.050 (0.041–0.051) |
| 9 / 2 | 0.106 (0.105–0.111) | 0.040 (0.039–0.044) | 0.050 (0.040–0.050) | 0.050 (0.040–0.050) |
| 64 / 0 | 0.606 (0.596–0.644) | 0.216 (0.212–0.244) | 0.261 (0.250–0.271) | 0.210 (0.200–0.211) |
| 64 / 1 | 0.651 (0.640–0.661) | 0.181 (0.179–0.202) | 0.261 (0.260–0.271) | 0.160 (0.150–0.161) |
| 64 / 2 | 0.627 (0.590–0.638) | 0.118 (0.115–0.122) | 0.261 (0.251–0.271) | 0.120 (0.111–0.120) |
| 1025 / 0 | 9.361 (8.278–9.650) | 2.738 (2.729–2.743) | 3.966 (3.956–3.986) | 2.885 (2.884–2.895) |
| 1025 / 1 | 8.628 (8.590–8.738) | 2.482 (2.476–2.491) | 3.966 (3.966–3.976) | 1.803 (1.803–1.803) |
| 1025 / 2 | 8.305 (8.265–8.399) | 1.379 (1.375–1.381) | 3.966 (3.946–3.976) | 1.462 (1.452–1.463) |
| 8193 / 0 | 58.621 (56.928–64.323) | 20.490 (18.495–21.572) | 31.598 (31.548–31.608) | 21.393 (21.392–21.432) |
| 8193 / 1 | 51.929 (47.565–61.741) | 17.367 (16.795–19.870) | 31.488 (31.447–255.255) | 14.242 (14.222–14.261) |
| 8193 / 2 | 45.869 (39.311–54.731) | 8.993 (8.885–9.146) | 31.618 (31.567–35.033) | 10.726 (10.706–10.756) |

## D55

[Closed segment clipping](clip_segment.md) compares Boost.Geometry
[`intersection`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/intersection.hpp)
on a two-vertex linestring and box using the
[Liang–Barsky implementation](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/detail/overlay/clip_linestring.hpp)
and [D51](#d51) exact rational backend. Time the batch, including
reference allocation of output linestrings. Prepare inputs and
reserve the n outer slots first. An empty output denotes a miss.
Require a single one- or two-point linestring for a hit and take
its first and last points. Emit a hit flag and, on each hit, each
axis of each endpoint reduced separately as numerator followed
by positive denominator. The D55 bounds limit these integers to
2·10¹⁸ in magnitude. Reserve 9n+1 words.

Use seed 5501. Let x be the stream word. The regular box has
corners (−53,−31) and (41,29). Cases 0 and 1 map (x >> k)
mod 255 minus 127 for k = 0, 8, 16, 24 to the four segment
coordinates in order. Case 1 sets both box x bounds to zero.
Case 2 clips near the maximum scale on the regular box, from
(−10⁹,10⁹−x mod 128) to (10⁹−1,−10⁹+(x >> 13) mod 128).
The reference uses arbitrary-precision fractions and the native
implementation uses bounded intermediates throughout.

The retained-lifetime replay matched on 206,630 lines and
108 timing keys on each host. At 1,025 segments, native
medians were lower in every case on both CPUs. The most
expensive native case at that size was clipping very long
segments against the small regular box. Exact arithmetic and
output representation differ between implementations.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.015 (0.014–0.015) | 0.011 (0.010–0.012) | 0.020 (0.020–0.020) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.015 (0.014–0.016) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.015 (0.014–0.016) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 8 / 0 | 0.368 (0.116–0.544) | 7.425 (4.708–8.951) | 0.310 (0.100–0.441) | 7.812 (4.727–11.176) |
| 8 / 1 | 0.127 (0.052–0.200) | 4.677 (3.726–6.070) | 0.110 (0.050–0.161) | 4.808 (3.686–6.099) |
| 8 / 2 | 1.190 (1.143–1.366) | 11.106 (10.997–11.382) | 0.821 (0.781–0.901) | 10.456 (10.346–10.636) |
| 129 / 0 | 5.414 (4.589–6.780) | 115.092 (106.063–123.840) | 3.605 (3.135–4.326) | 112.400 (106.972–119.431) |
| 129 / 1 | 2.461 (1.825–3.199) | 82.801 (76.346–89.587) | 1.883 (1.482–2.424) | 81.393 (75.564–88.134) |
| 129 / 2 | 18.752 (18.279–18.974) | 184.424 (182.882–184.608) | 13.470 (13.140–13.621) | 168.415 (166.852–171.128) |
| 1025 / 0 | 54.766 (51.625–283.002) | 923.062 (906.357–956.515) | 37.727 (35.614–39.930) | 886.118 (860.850–906.488) |
| 1025 / 1 | 26.019 (23.256–27.497) | 657.106 (638.849–681.707) | 16.134 (14.762–16.625) | 641.058 (622.510–652.605) |
| 1025 / 2 | 149.941 (148.454–151.862) | 1516.860 (1511.705–1533.167) | 108.974 (107.913–110.587) | 1387.946 (1386.203–1391.341) |

## D56

[Convex polygon intersection](convex_intersection.md) compares
Boost.Geometry [polygon overlay](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/intersection.hpp)
on open counterclockwise polygons with the [D51](#d51) rational
backend. Preparation copies the input and checks
[`is_valid`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/is_valid.hpp)
and [convexity](#d54) in the reference. Time creation of all
answers. Rotate the single output exterior to its least vertex
after reference timing. Require no holes. Emit vertex count
then reduced x and y as in [D55](#d55), reserving 8(4n+17)
words. This domain has only empty or positive-area intersections.
The reference polygon output omits lower-dimensional contacts,
which have independent native tests.

Seed 5601. Translate all x by x₀ mod 512. Intersect the convex
ring (2i,i²) for 0 ≤ i < n with boxes from y = −2 to n²+2.
For query j use left bound 2(floor(n/4) + j mod floor(n/4)) + 1
and right bound 2 floor(3n/4) + 1. Sizes 5, 17, 65 and 257
give exact half-integral intersections. The repeated group
includes identical windows when the modulus is small.

* Cases 0 and 1 solve one query, fresh and prepared respectively.
* Cases 2 and 3 use a single prepared disjoint [2n+1, 2n+5]
  or enclosing [−1, 2n+1] x interval.
* Cases 4 and 5 solve eight queries, prepared and fresh
  respectively. Fresh includes preparing **both** operands for
  every query and releasing them. Prepared excludes all operand
  construction. Replay the same input stream for cases 0 and 1
  and again for 4 and 5, advancing once per pair.

Native output normalization is inside timing. The reference
pays for exact general polygon overlay on arbitrary-precision
fractions. Both choices affect the measured differences.

The native timings here predate the linear preparation and overlay.
They describe the quadratic simplicity test and all-pairs clipping.

The retained-lifetime replay matched on 157,608 lines and
216 timing keys per host. For eight queries at n = 257 native
medians with prepared operands were 158.938 µs on Intel and
135.505 µs on AMD. Rebuilding cost 1164.057 and 1108.854 µs
respectively. Reuse excludes the quadratic simplicity test.
The external overlay is more general. These inputs establish
neither general polygon support nor equivalence on degeneracies.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 5 / 0 | 2.211 (2.139–2.420) | 68.845 (68.468–71.643) | 0.891 (0.881–0.931) | 64.548 (64.287–66.831) |
| 5 / 1 | 1.674 (1.617–1.801) | 45.022 (44.909–45.227) | 0.691 (0.671–0.701) | 42.514 (42.364–42.714) |
| 5 / 2 | 0.256 (0.246–0.258) | 10.690 (10.642–10.712) | 0.120 (0.110–0.121) | 9.985 (9.965–10.035) |
| 5 / 3 | 0.533 (0.519–0.560) | 14.179 (14.100–14.235) | 0.510 (0.491–0.541) | 13.240 (13.210–13.300) |
| 5 / 4 | 5.929 (5.817–6.026) | 356.849 (355.921–360.242) | 5.138 (5.108–5.188) | 342.598 (341.676–345.161) |
| 5 / 5 | 7.509 (7.450–7.572) | 543.599 (541.408–591.297) | 6.900 (6.861–6.971) | 519.464 (518.303–521.377) |
| 17 / 0 | 2.550 (2.502–2.621) | 118.663 (116.752–129.315) | 2.253 (2.233–2.254) | 111.939 (109.826–113.531) |
| 17 / 1 | 1.658 (1.612–1.705) | 57.867 (57.316–58.103) | 1.432 (1.402–1.443) | 54.522 (53.851–55.745) |
| 17 / 2 | 0.332 (0.322–0.356) | 18.240 (18.167–18.405) | 0.301 (0.291–0.321) | 17.226 (17.116–17.287) |
| 17 / 3 | 1.997 (1.966–2.075) | 24.975 (24.941–25.062) | 1.733 (1.723–2.614) | 23.375 (23.266–23.396) |
| 17 / 4 | 11.671 (11.413–11.735) | 450.447 (448.968–457.398) | 10.156 (10.105–10.195) | 429.789 (428.597–431.071) |
| 17 / 5 | 18.504 (18.384–18.545) | 939.489 (937.054–965.553) | 16.785 (16.706–16.846) | 887.670 (886.418–891.085) |
| 65 / 0 | 14.009 (13.929–14.178) | 320.186 (319.743–334.958) | 12.980 (12.949–14.942) | 297.659 (296.888–298.952) |
| 65 / 1 | 5.130 (5.063–5.606) | 108.989 (108.577–117.869) | 4.447 (4.427–4.928) | 101.093 (100.441–111.969) |
| 65 / 2 | 1.232 (1.127–1.249) | 48.357 (47.472–48.634) | 1.052 (1.041–1.052) | 45.909 (45.038–46.931) |
| 65 / 3 | 8.842 (8.820–8.942) | 68.052 (67.567–73.463) | 7.552 (7.541–227.653) | 63.296 (62.775–64.047) |
| 65 / 4 | 37.294 (36.960–40.604) | 844.283 (839.059–874.341) | 32.609 (32.520–33.070) | 782.101 (779.417–785.446) |
| 65 / 5 | 107.682 (107.348–113.980) | 2544.658 (2530.098–2583.630) | 100.852 (100.782–107.773) | 2358.350 (2341.976–2359.893) |
| 257 / 0 | 145.343 (144.544–151.918) | 1176.386 (1156.069–1188.161) | 139.400 (139.290–141.473) | 1062.554 (1048.723–1067.141) |
| 257 / 1 | 21.400 (21.117–22.793) | 321.472 (318.229–326.556) | 18.097 (18.027–18.127) | 287.174 (284.630–290.629) |
| 257 / 2 | 4.398 (4.374–6.624) | 170.811 (169.667–173.416) | 4.116 (4.096–4.136) | 160.853 (158.529–164.408) |
| 257 / 3 | 39.781 (39.618–45.273) | 562.608 (556.088–633.285) | 33.711 (33.570–37.256) | 228.955 (224.669–231.600) |
| 257 / 4 | 158.938 (157.067–164.188) | 5606.479 (5559.226–5772.926) | 135.505 (135.275–136.436) | 2251.849 (2244.698–2254.814) |
| 257 / 5 | 1164.057 (1144.293–1245.953) | 20721.124 (20430.860–21051.829) | 1108.854 (1107.321–1190.448) | 8451.899 (8361.994–8476.586) |

### Wave 14 verification

The D53–D56 build input digest was
`867a15df202336048660a1d65662527562b0653bfa7c3905c56e2ca4a21e8154`.
Both hosts passed 151 clean offline tasks with 645 passes, zero
failures and zero skips in 148 TestSuite runners. The four
additions contributed 14 cases. All four examples matched
separate package consumers. The maintained drivers agreed
on 5,600 and 108 data rows excluding timings.

## D57

[Spatial join](spatial_join.md) compares Boost.Geometry
[`rtree`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp)
at gitlink `f39de8c30322067d0ed2c99b52ab9a140ea53c66` (BSL 1.0).
For this wave use 2D Cartesian double boxes paired with integer
IDs, quadratic<8,4> range construction on the reference side
and [first-axis packing](packed_r_tree.md) at capacity 8 unless
specified. Prepare trees outside query timings. Boost supplies
closed intersection queries. Its adapter runs one query per left
record with `qbegin(intersects(box))`. The two traversal strategies
can visit different numbers of nodes.

Seed 5701. Use 2×2 closed boxes. For x = xᵢ start at
(x mod m, (x >> 10) mod m) on the left. Shift the right boxes
by two along the first axis. Cases 0 and 3 use m = 512, with
case 3 increasing the shift to 1024. Case 1 self-joins the
left side at m = 16, filtering reference hits by i < j.
Case 2 places every left box at (x₀ mod 512, x₀ >> 24)
and applies the same two-unit shift to all right boxes.
The full product then touches at the boundary. Both adapters
collect i·n+j in a buffer of n²+1 words inside timing. Sort
afterwards and compare every pair. Zero-sized trees emit nothing.
The panel omits cancellation.

Both engines matched 809,844 lines and 144 timing keys on
both hosts. At 257 records the native median was lower in
the sparse and disjoint cases on both CPUs. For the self join
and boundary product it was higher on Intel and lower on AMD.
The fully touching case emits all 66,049 ordered pairs. The
quadratic collection buffer belongs to this comparison only.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.014 (0.014–0.015) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.014 (0.014–0.015) | 0.011 (0.010–0.011) | 0.020 (0.010–0.020) | 0.010 (0.010–0.020) |
| 0 / 2 | 0.014 (0.014–0.015) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 3 | 0.014 (0.014–0.015) | 0.011 (0.011–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 8 / 0 | 0.109 (0.107–0.168) | 0.157 (0.130–0.185) | 0.110 (0.090–0.180) | 0.140 (0.140–0.201) |
| 8 / 1 | 0.118 (0.078–0.161) | 0.190 (0.151–0.240) | 0.090 (0.080–0.110) | 0.160 (0.140–0.351) |
| 8 / 2 | 0.429 (0.422–0.451) | 0.217 (0.215–0.231) | 0.180 (0.180–0.190) | 0.210 (0.210–0.211) |
| 8 / 3 | 0.075 (0.074–0.076) | 0.090 (0.089–0.135) | 0.070 (0.070–0.071) | 0.110 (0.110–0.121) |
| 65 / 0 | 1.429 (1.147–1.662) | 4.483 (3.985–4.948) | 1.012 (0.751–1.262) | 3.616 (3.305–3.806) |
| 65 / 1 | 5.693 (4.921–6.113) | 7.737 (6.827–8.921) | 2.023 (1.773–2.243) | 5.799 (5.448–6.720) |
| 65 / 2 | 28.066 (26.933–32.490) | 11.722 (11.593–12.025) | 11.057 (10.967–11.187) | 11.498 (11.407–13.240) |
| 65 / 3 | 0.029 (0.028–0.053) | 1.200 (1.183–1.218) | 0.030 (0.030–0.041) | 1.122 (1.051–1.142) |
| 257 / 0 | 13.064 (11.837–16.155) | 27.238 (25.890–30.155) | 6.530 (6.030–6.931) | 19.269 (18.157–20.721) |
| 257 / 1 | 93.844 (90.036–96.245) | 78.247 (73.926–84.255) | 47.301 (44.838–54.422) | 70.346 (65.989–73.531) |
| 257 / 2 | 445.387 (435.051–467.920) | 210.854 (207.418–220.308) | 167.363 (167.193–168.414) | 205.670 (203.187–208.095) |
| 257 / 3 | 0.051 (0.046–0.057) | 5.621 (5.457–5.670) | 0.050 (0.040–0.070) | 4.747 (4.717–4.777) |

## D58

[Filtered nearest](filtered_nearest.md) compares [D57's Boost
R-tree](#d57) with nearest and intersection predicates together.
Request n neighbors on a nonempty reference tree and advance
the [incremental distance iterator](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/detail/rtree/visitors/distance_query.hpp)
until the distance exceeds the eighth or no hit remains.
Check nondecreasing comparable distances and sort collected
(distance, ID) pairs, returning at most eight. Integer squared
distances are exact in binary64 here. The tie adapter's
iteration, storage and sorting are timed. Boost's default
eight-neighbor query alone need not select the lowest IDs
at the cutoff. The native query copies complete hits and
uses the full binary64 exact key on these small integers too.

Seed 5801. Start 2×2 boxes at (xᵢ mod 512, (xᵢ >> 10) mod 512).
For j = 0 through 31 let v be x indexed by j mod n, or j when
n = 0. Query (a,b) = ((v >> 6) mod 512, (v >> 18) mod 512).
Use the following four closed windows.

* Case 0 centers a 192×192 window at the query.
* Case 1 starts a 16×16 window at (b,a).
* Case 2 uses case 0's window but replaces all records with
  [0,512]², forcing every distance to tie.
* Case 3 uses a disjoint 4×4 window at (600,600).

Time all 32 queries and emit counts followed by IDs in order.
Reserve 288 integers. Replay with a separate native driver
to total the visited nodes and examined entries, and to retain
the largest single-query entry count in each batch.

Both engines matched 22,119 lines and 144 timing keys on each
host. At 4,096 records, native medians exceeded the reference
in all four cases on both CPUs. A separate AMD replay over
288 queries per case (excluding warmups) visited an average
of 27.31, 21.30, 585 and 1 nodes per query respectively.
Mean entries examined were 218.50, 170.42, 4,680 and 8.
The maxima were 376, 232, 4,680 and 8. Tied overlapping boxes
forced a full traversal including branches. The Intel counter
replay matched all 176 AMD records and both input digests.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.248 (0.241–0.251) | 0.031 (0.031–0.071) | 0.110 (0.090–0.121) | 0.040 (0.030–0.060) |
| 0 / 1 | 0.243 (0.240–0.246) | 0.052 (0.028–0.071) | 0.110 (0.110–0.120) | 0.040 (0.030–0.040) |
| 0 / 2 | 0.242 (0.239–0.247) | 0.030 (0.027–0.032) | 0.111 (0.110–0.120) | 0.030 (0.030–0.041) |
| 0 / 3 | 0.243 (0.241–0.245) | 0.031 (0.027–0.032) | 0.111 (0.110–0.120) | 0.040 (0.030–0.060) |
| 8 / 0 | 6.495 (4.173–9.521) | 0.890 (0.661–1.315) | 5.848 (3.375–9.114) | 1.102 (0.701–1.433) |
| 8 / 1 | 2.517 (2.431–2.598) | 0.507 (0.485–0.531) | 2.013 (1.983–2.163) | 0.481 (0.441–0.511) |
| 8 / 2 | 39.911 (39.852–42.099) | 3.754 (3.695–3.777) | 37.706 (37.466–39.029) | 4.697 (4.667–4.747) |
| 8 / 3 | 2.333 (2.327–2.342) | 0.459 (0.455–0.469) | 1.893 (1.873–1.903) | 0.401 (0.400–0.421) |
| 257 / 0 | 147.059 (139.299–369.494) | 29.741 (27.952–32.572) | 134.774 (129.225–141.724) | 21.732 (20.421–24.247) |
| 257 / 1 | 15.548 (14.092–18.006) | 3.498 (3.023–3.868) | 13.651 (11.908–15.723) | 2.284 (2.013–2.704) |
| 257 / 2 | 519.729 (519.051–525.598) | 116.459 (114.188–117.478) | 427.866 (425.753–429.678) | 138.910 (138.840–141.384) |
| 257 / 3 | 2.322 (2.311–2.357) | 0.469 (0.450–0.500) | 1.823 (1.793–1.843) | 0.411 (0.390–0.411) |
| 4096 / 0 | 413.683 (402.432–431.420) | 51.918 (44.742–57.572) | 387.595 (376.058–403.479) | 52.309 (48.644–62.044) |
| 4096 / 1 | 163.303 (160.288–187.721) | 18.079 (16.962–21.298) | 140.312 (134.924–163.958) | 18.438 (16.905–22.594) |
| 4096 / 2 | 7433.367 (7421.760–7539.874) | 5078.519 (2700.007–5927.315) | 5786.586 (5776.140–5981.450) | 2481.717 (2469.117–2500.725) |
| 4096 / 3 | 2.419 (2.390–2.436) | 1.171 (1.115–1.405) | 2.043 (1.993–2.093) | 0.441 (0.431–0.461) |

## D59

[Batch relocation](box_relocation.md) compares [D57's Boost
R-tree](#d57). The adapter retains the old box by ID for exact
removal, then reinserts the new box with the same ID. Check
that each removal succeeded. The measured native version had no
ID index and located moved boxes by a full scan. The tree now keeps
an ID map and refits single paths for small batches. Reference rollback, arena
reuse and payload stability are outside the comparison.

Seed 5901. For stream word x place the original 2×2 box at
(x mod 1024, (x >> 10) mod 1024), its replacement at
((x >> 20) mod 1024, ((31x) >> 4) mod 1024). Prepare all
changes and the old packed trees before timing. Use the same
input sequence for cases 2 through 5, advancing it once.

* Cases 0, 1 and 2 move the last one, max(1,floor(n/8)) or
  all records in descending ID order. Time one whole batch.
* Case 3 times replacing the old tree with a freshly packed
  tree of all new records including disposal of the old one.
  For cases 0–3 emit every ID in ascending order followed
  by low and high x then low and high y outside timing.
* Cases 4 and 5 perform case 2 or case 3 before timing. Time
  32 intersection queries with 31×31 windows at (x mod 1024,
  (x >> 13) mod 1024), taking x from position j mod n for
  query j. Include temporary hit Lists and collecting j·n+ID.
  Sort outside timing. Reserve 32n+1 integers in each case.

Both engines matched 964,928 lines and 216 timing keys per
host. At 4,096 records, a single native relocation cost more
than the corresponding reference change. A full batch was
faster than individual reference updates. Repacking the native
tree instead of moving all records had similar median cost on
Intel and a lower median on AMD. The next 32 native queries
cost 606.010 versus 45.931 µs on Intel and 482.448 versus
25.268 µs on AMD for refit versus repack. Preserving topology
can leave poorly grouped boxes even when covers are exact.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 1 / 0 | 0.033 (0.032–0.070) | 0.016 (0.014–0.016) | 0.040 (0.030–0.060) | 0.020 (0.020–0.021) |
| 1 / 1 | 0.032 (0.031–0.053) | 0.015 (0.013–0.015) | 0.040 (0.030–0.040) | 0.020 (0.020–0.030) |
| 1 / 2 | 0.032 (0.032–0.060) | 0.014 (0.013–0.016) | 0.031 (0.030–0.050) | 0.020 (0.020–0.031) |
| 1 / 3 | 0.045 (0.043–0.052) | 0.028 (0.026–0.047) | 0.050 (0.040–0.051) | 0.030 (0.030–0.030) |
| 1 / 4 | 0.568 (0.558–0.581) | 0.064 (0.057–0.076) | 0.511 (0.510–0.521) | 0.070 (0.050–0.090) |
| 1 / 5 | 0.577 (0.558–0.618) | 0.060 (0.055–0.087) | 0.511 (0.500–0.521) | 0.060 (0.060–0.070) |
| 16 / 0 | 0.267 (0.245–0.301) | 0.045 (0.042–0.247) | 0.160 (0.150–0.190) | 0.040 (0.040–0.310) |
| 16 / 1 | 0.284 (0.264–0.311) | 0.215 (0.066–0.416) | 0.200 (0.170–0.251) | 0.261 (0.080–1.052) |
| 16 / 2 | 0.531 (0.516–0.583) | 1.213 (1.032–2.029) | 0.330 (0.310–0.331) | 1.112 (0.921–1.752) |
| 16 / 3 | 0.629 (0.604–0.656) | 0.168 (0.151–0.236) | 0.390 (0.371–0.411) | 0.120 (0.101–0.161) |
| 16 / 4 | 1.614 (1.546–1.962) | 0.289 (0.235–0.361) | 1.221 (1.042–1.522) | 0.211 (0.190–0.251) |
| 16 / 5 | 1.050 (0.895–1.185) | 0.272 (0.208–0.389) | 0.841 (0.751–0.951) | 0.221 (0.190–0.251) |
| 257 / 0 | 3.866 (3.813–3.986) | 0.977 (0.186–1.083) | 2.233 (2.214–2.254) | 0.551 (0.140–0.651) |
| 257 / 1 | 5.799 (5.666–6.061) | 12.781 (11.001–14.266) | 3.936 (3.886–4.006) | 8.734 (7.221–9.094) |
| 257 / 2 | 11.430 (11.400–11.530) | 69.722 (61.126–72.917) | 8.303 (8.262–8.372) | 59.840 (51.398–64.868) |
| 257 / 3 | 12.120 (11.825–12.585) | 13.029 (12.420–14.009) | 8.293 (8.093–9.054) | 6.450 (6.169–7.041) |
| 257 / 4 | 26.635 (24.734–31.857) | 3.470 (3.138–3.667) | 12.249 (11.347–13.580) | 2.093 (1.832–2.434) |
| 257 / 5 | 3.880 (3.405–4.920) | 2.894 (2.398–3.764) | 2.143 (1.923–2.223) | 1.252 (1.141–1.603) |
| 4096 / 0 | 59.291 (59.118–61.469) | 2.295 (2.118–2.536) | 35.463 (35.394–35.594) | 2.354 (2.263–2.493) |
| 4096 / 1 | 121.493 (121.222–124.919) | 284.607 (269.357–290.362) | 95.193 (95.003–96.516) | 267.174 (252.872–277.759) |
| 4096 / 2 | 249.749 (248.493–260.484) | 1702.496 (1639.390–1838.048) | 202.666 (202.165–204.458) | 1597.843 (1547.286–1638.985) |
| 4096 / 3 | 251.675 (250.312–269.425) | 339.034 (320.077–1430.920) | 189.285 (188.805–190.687) | 304.250 (295.956–309.236) |
| 4096 / 4 | 606.010 (550.634–648.168) | 10.839 (10.082–11.546) | 482.448 (442.377–517.351) | 11.037 (10.215–11.517) |
| 4096 / 5 | 45.931 (42.644–50.289) | 10.250 (9.463–11.588) | 25.268 (23.926–27.481) | 8.833 (8.633–9.445) |

## D60

[Two-axis packing](tiled_r_tree.md) compares D57's range
constructor, implemented by Boost.Geometry
[`pack_create`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/detail/rtree/pack_create.hpp)
at the same gitlink. Boost partitions by the largest dimension.
Compare stored records and intersection results. Occupancy,
sorting and visit counts are native checks.

Seed 6001, n = 0, 64, 1025, 8193. Reuse a single stream segment
per four consecutive cases. In each group time B32 and D60
construction then B32 and D60 queries on a prebuilt tree.
Use the same Boost operation for either layout. Outside build
timing inspect all boxes against input positions and emit sorted
IDs. For queries time all 16 closed intersections including
result collection, then sort encoded hits jn+ID. Query j uses
v = x at j mod n, or j when empty.

* Cases 0–3 use 12×0 stripes at (x mod 1024,16(i mod 64)).
  Query 1040×0 at (0,16(v mod 64)).
* Cases 4–7 use 4×4 boxes at (256(i mod 4)+x mod 64,
  256(floor(i/4) mod 4)+(x >> 10) mod 64). Query 12×12
  with j,v in place of i,x and a right shift of 12.
* Cases 8–11 use identical [0,1024]² boxes and the same
  query formula as cases 4–7.

A separate native traversal in `tiling_study` replays the
nine retained samples per distribution and size. Count a
leaf candidate for every entry examined, including misses,
and verify each hit count with the public query. Measure
allocated arena, free-list and entry capacities using pinned
type sizes. Then continue the stream with one 262145-record
clustered sample. Read Linux VmHWM on startup, after the
panel, after the large first-axis build and queries and after
the large tiled run. This cumulative peak includes inputs,
allocator retention and scratch.

Both hosts matched all 3,943,832 lines and 432 timing keys.
The native traversal counts also agreed. At n = 8,193, tiling
increased median build time on each CPU for all distributions.
It reduced the mean number of leaf candidates per query on
stripes from 6711.94 to 354.44 and the maximum from 8153 to
416. Clustered means changed from 428.21 to 62.42, maxima
from 576 to 96. Both layouts examined every identical record.
Queries in those identical trees showed little difference.
Both layouts held 967,552 buffer bytes at this size.

The 262,145-record probes returned 17,310 hits each across
16 queries, with 30,862,400 bytes of retained buffers. The
first-axis and tiled runs examined 227,048 and 19,632 leaf
entries respectively. The four cumulative process peaks in
KiB were 15,092, 23,748, 76,996 and 87,236 on Intel and
10,496, 14,592, 65,792 and 77,036 on AMD. The fixed run order
precludes isolating each layout's peak from the other.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.033 (0.032–0.034) | 0.025 (0.024–0.027) | 0.020 (0.010–0.021) | 0.020 (0.020–0.021) |
| 0 / 1 | 0.033 (0.032–0.035) | 0.024 (0.023–0.027) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.260 (0.255–0.262) | 0.053 (0.050–0.055) | 0.040 (0.040–0.050) | 0.020 (0.020–0.030) |
| 0 / 3 | 0.261 (0.259–0.262) | 0.053 (0.051–0.056) | 0.050 (0.040–0.050) | 0.020 (0.020–0.030) |
| 0 / 4 | 0.033 (0.031–0.033) | 0.025 (0.023–0.043) | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 0 / 5 | 0.033 (0.032–0.034) | 0.025 (0.024–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 6 | 0.258 (0.255–0.261) | 0.052 (0.051–0.056) | 0.040 (0.040–0.050) | 0.030 (0.020–0.031) |
| 0 / 7 | 0.261 (0.257–0.262) | 0.054 (0.051–0.057) | 0.040 (0.040–0.050) | 0.020 (0.020–0.031) |
| 0 / 8 | 0.033 (0.032–0.034) | 0.024 (0.023–0.025) | 0.020 (0.020–0.020) | 0.010 (0.010–0.020) |
| 0 / 9 | 0.033 (0.032–0.034) | 0.024 (0.023–0.026) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 10 | 0.260 (0.258–0.262) | 0.054 (0.052–0.055) | 0.050 (0.040–0.050) | 0.020 (0.020–0.030) |
| 0 / 11 | 0.261 (0.258–0.262) | 0.054 (0.051–0.056) | 0.050 (0.040–0.050) | 0.020 (0.020–0.030) |
| 64 / 0 | 6.229 (5.159–6.610) | 2.538 (2.056–3.154) | 1.632 (1.602–1.663) | 0.961 (0.711–1.282) |
| 64 / 1 | 8.739 (8.547–9.063) | 2.068 (1.547–2.549) | 2.544 (2.494–3.526) | 0.651 (0.621–0.711) |
| 64 / 2 | 15.406 (13.645–16.276) | 2.027 (1.317–2.281) | 2.714 (2.494–2.844) | 0.741 (0.541–0.841) |
| 64 / 3 | 8.348 (7.689–8.770) | 1.542 (0.950–1.724) | 1.792 (1.712–1.873) | 0.621 (0.440–0.691) |
| 64 / 4 | 5.111 (4.954–5.202) | 2.392 (2.167–2.631) | 1.602 (1.582–1.632) | 0.791 (0.741–1.012) |
| 64 / 5 | 8.632 (8.422–9.749) | 2.001 (1.850–2.169) | 2.514 (2.484–2.564) | 0.641 (0.550–0.721) |
| 64 / 6 | 2.543 (2.313–2.814) | 1.332 (1.263–1.593) | 0.791 (0.651–0.921) | 0.411 (0.320–0.541) |
| 64 / 7 | 2.605 (2.296–3.018) | 0.933 (0.870–1.185) | 0.912 (0.781–1.062) | 0.261 (0.240–0.321) |
| 64 / 8 | 4.300 (4.220–4.357) | 1.101 (1.077–1.108) | 1.302 (1.292–1.322) | 0.491 (0.470–0.511) |
| 64 / 9 | 7.760 (7.565–7.841) | 1.097 (1.081–1.118) | 2.113 (2.103–2.134) | 0.491 (0.481–0.521) |
| 64 / 10 | 22.141 (22.089–22.425) | 7.386 (6.881–8.761) | 5.037 (5.007–5.078) | 6.159 (6.069–6.259) |
| 64 / 11 | 22.131 (22.060–22.768) | 6.993 (6.587–7.683) | 5.038 (5.037–5.589) | 6.190 (6.089–6.309) |
| 1025 / 0 | 128.141 (124.068–156.172) | 145.566 (136.751–154.007) | 39.810 (38.598–42.244) | 52.429 (48.894–55.844) |
| 1025 / 1 | 226.164 (222.688–277.460) | 144.102 (134.939–176.108) | 66.630 (65.559–68.223) | 52.089 (48.493–65.158) |
| 1025 / 2 | 267.652 (245.043–292.937) | 26.377 (21.536–29.167) | 43.155 (37.898–51.858) | 10.296 (9.164–10.976) |
| 1025 / 3 | 47.570 (43.591–56.439) | 25.623 (20.244–28.504) | 7.942 (6.980–8.313) | 9.925 (8.924–10.385) |
| 1025 / 4 | 120.090 (118.622–121.009) | 142.227 (136.570–158.300) | 38.438 (37.767–39.270) | 51.969 (47.922–53.961) |
| 1025 / 5 | 219.291 (217.868–222.291) | 143.108 (134.309–146.797) | 65.068 (64.367–65.819) | 50.666 (48.964–52.880) |
| 1025 / 6 | 23.661 (22.229–26.315) | 7.612 (7.357–8.262) | 4.526 (4.036–5.048) | 2.493 (2.204–3.125) |
| 1025 / 7 | 13.001 (11.105–17.197) | 7.315 (6.673–7.895) | 2.975 (2.694–3.294) | 2.403 (1.873–2.644) |
| 1025 / 8 | 93.975 (93.524–97.970) | 24.120 (23.879–24.851) | 29.985 (29.915–31.298) | 11.126 (11.027–11.297) |
| 1025 / 9 | 164.324 (163.706–198.900) | 24.094 (23.950–24.875) | 48.754 (48.693–50.656) | 11.147 (11.087–11.247) |
| 1025 / 10 | 351.479 (350.345–402.663) | 288.098 (282.981–314.357) | 58.538 (57.847–66.420) | 128.344 (126.852–129.966) |
| 1025 / 11 | 351.603 (349.329–361.292) | 281.127 (278.000–287.388) | 59.280 (58.278–60.271) | 127.392 (126.812–153.993) |
| 8193 / 0 | 1244.874 (1236.900–1267.428) | 1457.506 (1407.692–1541.516) | 429.498 (419.513–436.570) | 618.614 (595.960–627.627) |
| 8193 / 1 | 2133.997 (2091.699–2163.459) | 1457.475 (1406.661–1514.859) | 733.558 (722.311–737.062) | 617.182 (597.372–625.114) |
| 8193 / 2 | 2471.937 (2089.983–2689.522) | 85.359 (76.189–97.706) | 623.711 (539.194–694.538) | 34.502 (33.040–37.396) |
| 8193 / 3 | 165.229 (152.482–170.898) | 84.551 (75.132–87.261) | 39.620 (38.117–43.796) | 33.581 (32.319–36.786) |
| 8193 / 4 | 1152.745 (1147.820–1211.453) | 1443.749 (692.555–1535.275) | 397.350 (393.665–406.804) | 624.573 (604.743–646.906) |
| 8193 / 5 | 2128.983 (2055.068–4059.428) | 683.581 (646.320–724.316) | 710.332 (707.858–712.937) | 622.740 (604.713–647.808) |
| 8193 / 6 | 177.908 (159.441–195.486) | 10.629 (9.554–12.018) | 45.589 (40.411–51.417) | 9.875 (8.693–10.766) |
| 8193 / 7 | 40.257 (37.765–41.357) | 10.279 (9.376–10.965) | 14.642 (13.671–15.494) | 9.895 (8.422–10.926) |
| 8193 / 8 | 869.576 (863.006–876.246) | 116.165 (115.237–117.434) | 282.627 (282.056–293.343) | 108.374 (108.143–109.606) |
| 8193 / 9 | 1495.171 (1487.803–1529.027) | 115.212 (114.976–122.152) | 455.417 (454.326–469.359) | 108.434 (108.013–110.066) |
| 8193 / 10 | 2888.711 (2874.703–3079.991) | 1005.233 (998.276–1052.567) | 550.481 (549.089–551.502) | 592.906 (590.992–596.261) |
| 8193 / 11 | 2876.292 (2872.575–2988.156) | 1004.824 (992.963–1045.609) | 551.623 (550.070–552.804) | 592.274 (588.679–595.229) |

### Wave 15 verification

The D57–D60 build input digest was
`5de77e4773a086da981e96944966bda02fb52b4600325a4d0e5fad17d73b1f7b`.
Both hosts passed 155 clean offline tasks with 658 passes, zero
failures and zero skips in 152 TestSuite runners. The four
additions contributed 13 cases. All four examples matched
separate package consumers. The maintained drivers agreed
on 5,600 and 108 data rows excluding timings. All four Intel
component builds, consumers and retained comparisons passed.

### Snapshot capacity review after D60

Three tests reproduced excess retained storage in D20, D37 and
D52. On the pinned compiler, copying a List of three elements
reserved for 65,537 also copies the reservation. Constructing
a fresh List by live length now bounds snapshot storage. Tests
clear the source, verify the result and inspect capacity. The
same 13 affected runners passed 52 cases on both hosts, including
the three new tests. The D20, D37 and D52 timings above describe
the earlier implementation. They do not measure this change.

## D61

[Weighted matching](weighted_matching.md) compares Boost.Graph
[`maximum_weighted_matching`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/maximum_weighted_matching.hpp)
at gitlink `fca983ec9ddb07bfc89c8da391757e09ca95bdfd` (BSL 1.0).
Use undirected vecS adjacency with signed 64-bit edge weights,
no loops or parallel edges and optional exposure. Boost limits
positive weights to one quarter of the type maximum. Leave
extreme weights, perfect matching and tie choice to native tests.

Seed 6101. For n = 0, 6, 13, 18 visit pairs u < v in increasing
(v,u) order. Put z = xᵤ + 131xᵥ + 73u + v.

* Case 0 keeps z mod 5 = 1 with weight 1 + z mod 251.
* Case 1 keeps z mod 4 ≠ 0 with weight (z mod 33) − 16.
* Case 2 keeps v−u ≤ 4 with weight z mod 3.

Time a complete solve on a prepared edge List or Boost graph,
including output allocation and native edge reduction. Check
the full mate relation, each selected edge and the exact sum
outside timing. Compare only the optimum since witnesses can
differ. The exponential table is intended as a bounded oracle.

At 18 vertices all three medians were much higher than Boost
on both machines. The native method deliberately bounds the
vertex count and spends exponential time and storage. Treat
it as a small-instance oracle. Both hosts agreed on the
264-line objective trace and 108 timing keys after validating
witnesses independently. These timings and the vertex bound describe
the subset recurrence that the O(n³) blossom method has replaced.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.027 (0.026–0.038) | 0.027 (0.026–0.062) | 0.030 (0.030–0.030) | 0.040 (0.040–0.070) |
| 0 / 1 | 0.026 (0.025–0.027) | 0.027 (0.027–0.040) | 0.030 (0.030–0.040) | 0.040 (0.030–0.041) |
| 0 / 2 | 0.026 (0.025–0.027) | 0.027 (0.026–0.028) | 0.030 (0.030–0.031) | 0.040 (0.030–0.041) |
| 6 / 0 | 0.346 (0.285–0.370) | 0.445 (0.210–0.802) | 0.310 (0.280–0.340) | 0.551 (0.201–0.861) |
| 6 / 1 | 0.319 (0.252–0.383) | 0.557 (0.224–0.924) | 0.361 (0.301–0.430) | 0.561 (0.251–0.852) |
| 6 / 2 | 0.321 (0.309–0.339) | 0.812 (0.460–1.289) | 0.371 (0.370–0.390) | 0.801 (0.491–1.242) |
| 13 / 0 | 24.848 (21.309–30.046) | 1.574 (1.377–2.395) | 29.024 (24.246–34.693) | 1.462 (1.302–1.883) |
| 13 / 1 | 51.996 (46.766–56.646) | 3.489 (2.993–6.410) | 61.072 (56.014–66.010) | 2.734 (2.123–5.718) |
| 13 / 2 | 32.149 (31.738–33.248) | 2.713 (2.175–4.777) | 38.268 (38.168–38.708) | 2.674 (2.074–3.956) |
| 18 / 0 | 898.604 (795.035–1013.586) | 2.898 (2.066–9.748) | 1025.508 (909.953–1176.686) | 2.524 (1.883–3.125) |
| 18 / 1 | 2269.240 (1993.712–2448.953) | 8.834 (5.903–14.711) | 2549.419 (2271.449–2744.944) | 4.697 (3.275–8.483) |
| 18 / 2 | 1021.419 (1015.309–1025.757) | 4.732 (3.146–7.268) | 1225.831 (1223.076–1233.722) | 3.685 (2.554–6.029) |

## D62

[Directed cycles](directed_cycles.md) compares Boost.Graph
[`tiernan_all_cycles`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/tiernan_all_cycles.hpp)
at D61's gitlink. Specify minimum length 1 explicitly for
loops and maximum n. Use simple directed vecS adjacency and
request complete enumeration. Parallel arcs, cancellation
and inspection limits are native checks.

Seed 6201. For n = 0, 4, 7, 8 visit all ordered pairs u,v
in row order. Use z = xᵤ >> v. Case 0 keeps u < v and
z mod 4 ≠ 0, case 1 keeps odd z, case 2 keeps every pair.
Time each enumeration on a prepared graph, including native
preprocessing and both visitors. Encode the minimum-first
path in decimal with digits u+1, reserving 17,000 outputs
in advance. Sort and compare every label outside timing.

Both engines matched 206,540 lines and 108 timing keys on
each host. At eight vertices the native medians were lower
on the complete and sampled cyclic graphs on both CPUs.
The acyclic ordering differed by host. These small fixtures
cannot bound the cost of exploring long simple paths.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.046 (0.038–0.073) | 0.011 (0.011–0.012) | 0.040 (0.040–0.060) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.059 (0.038–0.084) | 0.011 (0.010–0.012) | 0.040 (0.040–0.050) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.041 (0.035–0.061) | 0.011 (0.011–0.013) | 0.040 (0.040–0.041) | 0.020 (0.010–0.021) |
| 4 / 0 | 0.765 (0.663–1.051) | 0.156 (0.116–0.338) | 0.722 (0.631–0.841) | 0.251 (0.170–0.531) |
| 4 / 1 | 1.044 (0.604–1.714) | 0.239 (0.088–0.924) | 1.002 (0.641–1.653) | 0.371 (0.120–0.841) |
| 4 / 2 | 1.640 (1.573–1.719) | 0.586 (0.571–0.623) | 1.552 (1.512–1.563) | 0.701 (0.691–0.761) |
| 7 / 0 | 1.482 (1.262–1.786) | 0.801 (0.523–1.582) | 1.342 (1.232–1.612) | 1.092 (0.751–2.063) |
| 7 / 1 | 4.832 (2.769–13.413) | 4.948 (1.919–23.882) | 3.795 (2.464–8.974) | 4.437 (1.903–16.696) |
| 7 / 2 | 66.274 (65.376–66.975) | 144.975 (138.401–154.936) | 58.879 (58.719–62.304) | 127.783 (123.487–135.905) |
| 8 / 0 | 1.584 (1.479–1.707) | 1.502 (1.181–1.966) | 1.703 (1.642–1.813) | 2.083 (1.492–2.894) |
| 8 / 1 | 9.721 (4.005–27.476) | 18.447 (4.123–56.093) | 7.421 (3.305–22.444) | 12.960 (3.465–49.916) |
| 8 / 2 | 488.133 (483.481–519.025) | 1217.330 (1211.879–1228.793) | 441.767 (436.199–464.091) | 1108.303 (1103.526–1112.139) |

## D63

[Ordering](cuthill_mckee.md) compares Boost.Graph
[`cuthill_mckee_ordering`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/cuthill_mckee_ordering.hpp)
with the explicit start deque and
[`bandwidth`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bandwidth.hpp)
on undirected vecS adjacency at D61's gitlink. Supply a
degree map keyed by n·degree(v)+v to make ties deterministic.
Time the whole order, inversion and both spans including
the reference key and color buffers, excluding graph and
start construction. Emit order[i] then inverse[i] for each
i followed by the two bandwidths, original first.

Seed 6301, n = 0, 16, 1024, 16385. Cases 0–2 are a path in
ID order, a row-major rectangular grid with a possibly short
final row (width 4 for n < 1024, otherwise 32), and a star
centered at zero. Case 3 uses consecutive paths of up to
13 vertices and the reverse output iterator. For a component
of length m beginning at i take start i + xᵢ mod m. Process
components in increasing i. No pseudo-peripheral search.

Both engines matched 1,533,928 lines and 144 timing keys on
each CPU. At 16,385 vertices the native medians were lower on
the path, grid and separate components but higher on the star.
The center can expose almost the entire graph in a single
sorting batch. These timings assume starts are already supplied.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.034 (0.033–0.036) | 0.026 (0.025–0.037) | 0.020 (0.020–0.020) | 0.040 (0.040–0.051) |
| 0 / 1 | 0.034 (0.033–0.035) | 0.025 (0.024–0.026) | 0.020 (0.020–0.020) | 0.040 (0.040–0.050) |
| 0 / 2 | 0.035 (0.033–0.037) | 0.026 (0.024–0.036) | 0.020 (0.020–0.020) | 0.050 (0.040–0.050) |
| 0 / 3 | 0.035 (0.033–0.035) | 0.027 (0.025–0.028) | 0.020 (0.020–0.020) | 0.050 (0.040–0.050) |
| 16 / 0 | 0.321 (0.239–0.365) | 0.287 (0.279–0.302) | 0.140 (0.120–0.141) | 0.291 (0.270–4.768) |
| 16 / 1 | 0.312 (0.277–0.344) | 0.278 (0.273–0.296) | 0.141 (0.130–0.180) | 0.290 (0.270–0.310) |
| 16 / 2 | 0.256 (0.235–0.353) | 0.177 (0.153–0.210) | 0.120 (0.110–0.131) | 0.151 (0.150–0.180) |
| 16 / 3 | 0.321 (0.258–0.393) | 0.399 (0.389–0.410) | 0.130 (0.120–0.150) | 0.271 (0.260–0.281) |
| 1024 / 0 | 4.812 (4.211–5.512) | 23.287 (19.720–32.508) | 4.426 (4.216–4.476) | 18.868 (18.788–18.958) |
| 1024 / 1 | 6.817 (6.579–7.867) | 24.937 (24.701–25.064) | 7.251 (6.980–8.102) | 21.562 (20.611–23.054) |
| 1024 / 2 | 12.138 (12.056–12.755) | 11.593 (11.435–11.776) | 15.433 (15.263–16.174) | 10.676 (10.596–11.067) |
| 1024 / 3 | 6.210 (6.168–7.156) | 26.843 (26.667–26.939) | 6.189 (5.929–6.560) | 16.615 (16.525–17.216) |
| 16385 / 0 | 84.196 (77.568–94.644) | 471.842 (469.936–484.906) | 70.777 (67.572–75.654) | 303.348 (300.794–305.321) |
| 16385 / 1 | 109.223 (105.079–110.759) | 481.600 (473.810–548.080) | 157.368 (142.775–172.120) | 353.103 (340.775–357.280) |
| 16385 / 2 | 313.666 (312.232–319.780) | 230.722 (228.090–249.874) | 327.144 (324.280–339.873) | 202.756 (202.336–208.235) |
| 16385 / 3 | 116.439 (107.555–118.383) | 1024.361 (462.080–1045.525) | 92.610 (91.989–94.192) | 263.648 (263.328–265.020) |

## D64

[PageRank](page_rank.md) compares Boost.Graph
[`page_rank`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/page_rank.hpp)
at D61's gitlink. Its incidence-graph update initializes each
destination to 1−d. Its initial rank per vertex is 1 divided
by the final size parameter. Pass 1 for that parameter to
initialize all scores to one, then divide outputs by n. This
maintains n times the native scale. Expand each dangling row
into n outgoing arcs to simulate uniform redistribution.
Iteration-limit flags and early convergence remain native
checks. Time four complete steps including initialization,
native validation and final reference rescaling. Prepare the
graphs, including sink expansion, before timing.

Seed 6401, n = 1, 16, 128, 512. Use directed vecS adjacency
and damping 3/4. Case 0 is a ring. Case 1 sends two arcs
from u to (xᵤ >> 6j) mod n for j = 0, 1. Case 2 makes rows
with xᵤ mod 5 = 0 sinks and otherwise sends four arcs with
j = 0 through 3 by the same rule. Case 3 is all sinks.
Compare every rank in vertex order scaled by 2⁵³, requiring
exact integral conversion. The initial denominator divides
2⁹. Each step needs at most 2+9 more binary places for these
inputs. Nonnegative partial probabilities sum to at most
one, so 9+4(2+9) = 53 suffices throughout. Scaling by n on
the reference side is exact. Dense reference rows can make
the two workloads very different for sinks.

All 29,084 lines and 144 timing keys matched on each host.
At 512 vertices native medians were higher on the ring and
two-arc graph but lower in both cases with sinks. The reference
conversion to dense outgoing rows causes much of the added
work on sink-heavy inputs. Results on this exact dyadic subset
give no error bound for arbitrary inputs.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 1 / 0 | 0.125 (0.120–0.162) | 0.034 (0.033–0.038) | 0.140 (0.130–0.141) | 0.040 (0.040–0.060) |
| 1 / 1 | 0.128 (0.126–0.134) | 0.042 (0.041–0.056) | 0.140 (0.140–0.141) | 0.050 (0.050–0.051) |
| 1 / 2 | 0.143 (0.122–0.151) | 0.057 (0.034–0.058) | 0.160 (0.130–0.161) | 0.070 (0.050–0.081) |
| 1 / 3 | 0.122 (0.120–0.123) | 0.033 (0.033–0.042) | 0.140 (0.130–0.141) | 0.050 (0.050–0.051) |
| 16 / 0 | 0.624 (0.600–0.662) | 0.077 (0.074–0.080) | 0.681 (0.681–0.721) | 0.080 (0.080–0.090) |
| 16 / 1 | 0.721 (0.712–0.734) | 0.088 (0.085–0.097) | 0.782 (0.781–0.801) | 0.100 (0.090–0.101) |
| 16 / 2 | 0.878 (0.824–0.935) | 0.239 (0.170–0.356) | 0.981 (0.942–1.032) | 0.151 (0.130–0.190) |
| 16 / 3 | 0.628 (0.618–0.660) | 0.279 (0.276–0.313) | 0.731 (0.731–0.741) | 0.310 (0.310–0.321) |
| 128 / 0 | 4.198 (4.183–4.251) | 0.498 (0.489–0.511) | 4.938 (4.927–4.948) | 0.500 (0.491–0.501) |
| 128 / 1 | 5.041 (5.003–5.081) | 0.555 (0.547–0.566) | 5.778 (5.758–5.799) | 0.621 (0.621–0.631) |
| 128 / 2 | 6.324 (6.145–6.473) | 5.082 (4.245–5.805) | 6.980 (6.930–7.061) | 4.357 (3.705–5.057) |
| 128 / 3 | 4.319 (4.298–4.432) | 19.170 (18.680–20.364) | 5.348 (5.348–5.358) | 18.327 (18.228–27.662) |
| 512 / 0 | 17.319 (17.142–17.431) | 2.076 (2.035–2.165) | 19.480 (19.460–19.519) | 1.942 (1.933–1.953) |
| 512 / 1 | 20.532 (20.409–21.269) | 3.071 (2.613–3.189) | 22.955 (22.895–23.065) | 2.424 (2.384–2.453) |
| 512 / 2 | 26.055 (25.606–28.728) | 66.213 (56.960–73.763) | 27.802 (27.422–27.992) | 59.179 (51.999–64.778) |
| 512 / 3 | 17.171 (17.035–17.736) | 410.789 (404.941–462.611) | 21.332 (21.282–27.331) | 290.949 (289.356–299.532) |

### Wave 16 verification

The D61–D64 build input digest was
`b254930b157bf29fc3203fc7cbdbbe636be195e9978d35b36d054d373e895c99`.
Both hosts passed 159 clean offline tasks with 679 passes, zero
failures and zero skips in 156 TestSuite runners. The four
additions contributed 18 cases. All four examples matched
separate package consumers. The maintained drivers agreed
on 5,600 and 108 data rows excluding timings. All component
checks and comparisons passed. Both full runs include the
three additional snapshot cases.

## D65

[Segment boundary search](segment_max_right.md) uses the existing
tree. No suitable Boost counterpart was identified for D65–D68.
External comparisons are deferred for those four IDs.

### Native panels

For D65 and later tables with only Mojo columns, apply the
common seed, machine, loop and statistics protocol above
unless specified. Run the independent Mojo study against
the clean package with `-O3 --fp-mode contract=off -I build`
on logical CPU 3. Restart the stream at the beginning of each
size for each case, advancing it once per size overall. For
each fixture run the workload twice with fresh state, checking
the model outside the measured interval. Consume the measured
result and match all emitted values to the first replay. Save
the first outputs and nine retained timings per cell in
`profiling/Dnn/{intel,amd}/native_panel/results`. Compare
the full emitted outputs and timing keys across hosts.
For D65–D68, D70 and D71 use the superseding
`native_retained/results` replay, keeping input structures and
outputs alive past the stop clock. Initial timings can include
early destruction and are excluded. Single-host tables denote
pending Intel verification under the shared lock. Original
outputs are kept for replay checks.
Tables report µs per batch, median (minimum–maximum).
These scalar observations make no relative speed claim.

### Segment boundary workload

Seed 6501, default sizes and values xᵢ mod 8. Case 0 times
construction. Check every leaf and emit the sum. Cases 1
and 2 time 128 searches each with a prebuilt tree. For
query j put x = x at j mod n, or zero if empty. Start at
x mod (n+1), accept a sum up to 2((x >> 12) mod (n+1))
or zero, respectively. Emit all endpoints after verifying
against independent linear folds.

AMD reproduced the 132 original outputs and 108 timing keys.
The two batches differ in how quickly their predicates fail.
Intel matched all original outputs, timing keys and package checks.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.056 (0.054–0.059) |  0.030 (0.020–0.030) |
| 0 / 1 | 0.356 (0.338–0.429) |  0.121 (0.120–0.131) |
| 0 / 2 | 0.357 (0.344–0.383) |  0.120 (0.120–0.130) |
| 16 / 0 | 0.081 (0.074–0.097) |  0.030 (0.030–0.040) |
| 16 / 1 | 1.705 (1.327–2.031) |  0.611 (0.460–0.881) |
| 16 / 2 | 1.496 (1.151–1.910) |  0.411 (0.330–0.541) |
| 4099 / 0 | 12.963 (12.902–13.900) |  4.487 (4.476–4.497) |
| 4099 / 1 | 12.176 (11.610–14.465) |  3.194 (3.065–3.455) |
| 4099 / 2 | 1.720 (1.544–1.926) |  0.501 (0.441–0.561) |
| 65537 / 0 | 211.902 (168.221–236.847) |  74.062 (73.812–77.297) |
| 65537 / 1 | 8.265 (6.223–10.399) |  6.580 (6.380–7.060) |
| 65537 / 2 | 0.719 (0.550–0.816) |  0.971 (0.872–1.022) |

## D66

[Frequency selection](frequency_fenwick.md) uses [D65's
native protocol](#native-panels). Seed 6601, default sizes.
Cases 0 and 1 use xᵢ mod 9. Case 2 zeros all bins except
where xᵢ mod 13 = 0. Case 0 times construction, checks all
bin values and emits the total T. The other cases time 128
selections on prebuilt trees. At query j use rank T for j
divisible by 16, otherwise (x >> 5) mod (T+1) for x at j
mod n or zero on empty input. Emit all selected indices and
check by scanning counts. External comparison deferred.

AMD reproduced the 132 original outputs and 108 keys. At
65,537 bins both 128-query batches took under 5 µs at their
medians despite different numbers of empty bins. Intel
matched all original outputs, timing keys and package checks.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.042 (0.040–0.043) |  0.020 (0.020–0.020) |
| 0 / 1 | 0.348 (0.254–0.552) |  0.091 (0.090–0.101) |
| 0 / 2 | 0.360 (0.338–0.566) |  0.090 (0.090–0.100) |
| 16 / 0 | 0.113 (0.110–0.123) |  0.050 (0.050–0.061) |
| 16 / 1 | 2.272 (2.118–2.359) |  0.821 (0.741–0.831) |
| 16 / 2 | 1.851 (0.295–2.325) |  0.651 (0.100–0.842) |
| 4099 / 0 | 10.712 (10.639–13.725) |  3.505 (3.385–3.585) |
| 4099 / 1 | 6.646 (6.591–6.790) |  2.314 (2.313–2.354) |
| 4099 / 2 | 6.354 (5.653–7.985) |  2.313 (2.293–2.323) |
| 65537 / 0 | 63.530 (62.530–103.863) |  66.310 (56.875–68.243) |
| 65537 / 1 | 4.364 (4.288–4.590) |  4.808 (4.747–4.838) |
| 65537 / 2 | 4.340 (4.303–4.369) |  4.767 (4.747–4.817) |

## D67

[Range additions](range_fenwick.md) use the [native protocol](#native-panels)
with seed 6701 and default sizes. Set aᵢ = (xᵢ mod 97)−48.
Generate 128 intervals, taking x from position j mod n or
zero for empty input. Order x mod (n+1) and (x >> 10) mod
(n+1) as the two boundaries. The signed change is
(x mod 71)−35. Case 0 times construction, case 1 the
128 changes on a prebuilt tree. In both cases check every
point against a flat model and emit the total. Case 2 times
the 128 range sums on the initial tree and emits all of
them, checked by direct folds. External comparison deferred.

AMD reproduced all 132 original outputs and 108 timing keys.
The update batch includes preflight of affected coefficients
before committing. Queries leave both trees unchanged. Intel
matched all original outputs, timing keys and package checks.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.043 (0.041–0.046) |  0.020 (0.020–0.021) |
| 0 / 1 | 0.730 (0.649–0.856) |  0.210 (0.210–0.220) |
| 0 / 2 | 2.031 (1.966–2.189) |  0.811 (0.801–0.812) |
| 16 / 0 | 0.232 (0.208–0.304) |  0.100 (0.090–0.110) |
| 16 / 1 | 4.812 (4.287–5.169) |  2.093 (1.852–2.263) |
| 16 / 2 | 2.721 (2.550–2.837) |  1.072 (1.041–1.122) |
| 4099 / 0 | 37.038 (36.923–40.495) |  10.586 (10.566–11.227) |
| 4099 / 1 | 14.491 (12.420–18.729) |  6.169 (5.969–6.270) |
| 4099 / 2 | 4.516 (3.681–4.904) |  1.843 (1.802–1.863) |
| 65537 / 0 | 233.808 (220.466–277.675) |  168.114 (167.613–169.786) |
| 65537 / 1 | 9.166 (8.432–10.397) |  9.094 (8.733–9.314) |
| 65537 / 2 | 3.425 (3.254–3.774) |  3.585 (3.495–3.626) |

## D68

[Static disjoint folds](disjoint_sparse_table.md) use the
[native protocol](#native-panels). Seed 6801, default sizes.
Use IntSum with the same initial values and windows as D67.
Time construction in case 0, checking singletons and emitting
the full sum. Time 128 prebuilt queries in case 1. In case 2
take a = x mod (n+1), b = min(n,a+1+((x >> 13) mod 4))
to emphasize short queries. Emit all answers in both query
cases and check against linear folds. External comparison
deferred.

All 132 original outputs and 108 keys were reproduced on AMD.
The measurements separate construction from lookups. The
initial panel allowed early disposal of the table during
queries and is excluded. Intel matched all original outputs,
timing keys and package checks.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.042 (0.041–0.044) |  0.020 (0.020–0.020) |
| 0 / 1 | 0.956 (0.950–1.053) |  0.311 (0.301–0.321) |
| 0 / 2 | 0.954 (0.948–1.075) |  0.311 (0.310–0.321) |
| 16 / 0 | 0.213 (0.207–0.234) |  0.101 (0.091–0.130) |
| 16 / 1 | 1.035 (0.952–1.284) |  0.381 (0.370–0.391) |
| 16 / 2 | 1.026 (0.967–1.108) |  0.381 (0.361–0.391) |
| 4099 / 0 | 108.150 (107.287–109.243) |  32.088 (31.988–35.744) |
| 4099 / 1 | 1.288 (1.249–1.687) |  0.400 (0.391–0.401) |
| 4099 / 2 | 1.453 (1.328–1.771) |  0.501 (0.490–1.492) |
| 65537 / 0 | 939.331 (936.787–987.934) |  728.750 (726.537–733.157) |
| 65537 / 1 | 0.534 (0.516–0.548) |  0.561 (0.510–0.641) |
| 65537 / 2 | 0.755 (0.708–0.808) |  0.761 (0.681–0.842) |

### Wave 17 verification

The D65–D68 build input digest was
`d99a61f5e1363de45f07db0a656f483a49b518204feafbadc83e9ea92bf92b58`.
Both hosts passed 163 clean offline tasks with 698 passes, zero
failures and zero skips in 160 TestSuite runners. The four
additions contributed 19 cases. All four examples matched
separate package consumers. The maintained drivers agreed
on 5,600 and 108 data rows excluding timings.
AddressSanitizer passed 102 cases across 23 runners on each host.

## D69

[Merge-sort tree](merge_sort_tree.md) compares Boost.Range
[`equal_range`](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/equal_range.hpp)
and [sort](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/sort.hpp)
at gitlink `7481e429b023655a6e77799d5f2cf4788145d494`
(BSL 1.0). Boost provides sorted-window primitives. No
direct indexed counterpart was identified. Count equals by
iterator distance or subtract the two lower iterators for
a range. Report every count.

Seed 6901, n = 0, 16, 1025, 8193. For each of 64 requests
j use x from position j mod n, or j when n is zero. Order
x mod (n+1) and (x >> 10) mod (n+1) as position boundaries.
Case 0 stores (xᵢ mod 7)−3 and counts (x mod 9)−4. The
remaining cases store (xᵢ mod 65)−32 and query a value
interval beginning at ((x >> 8) mod 63)−31 with length
(x >> 18) mod 16. Case 2 always uses all positions.

In cases 0–1 time tree construction and all searches against
64 independent slice copies, sorts and searches on the
reference side. In case 2 compare only repeated queries on
a prebuilt tree and a presorted whole vector. Allocation and
preprocessing choices differ. The timed adapters do not
establish relative performance against another range index.

Both hosts agreed on the retained-input replay of 8,580
trace lines and 108 timing keys. At n = 8,193 the native
medians for 64 arbitrary windows including construction were
lower than repeated sorting on both hosts. For the prebuilt
full-range case both CPUs favored the single sorted vector.
These timings predate the fractional-cascading queries.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.089 (0.079–0.132) | 0.099 (0.089–0.112) | 0.070 (0.070–0.080) | 0.090 (0.090–0.101) |
| 0 / 1 | 0.102 (0.082–0.108) | 0.171 (0.146–0.174) | 0.090 (0.080–0.090) | 0.160 (0.150–0.161) |
| 0 / 2 | 0.082 (0.080–0.085) | 0.134 (0.132–0.135) | 0.080 (0.080–0.090) | 0.150 (0.140–0.151) |
| 16 / 0 | 1.154 (1.045–1.359) | 0.943 (0.836–1.140) | 1.262 (1.101–1.492) | 0.881 (0.761–1.042) |
| 16 / 1 | 1.144 (1.018–1.228) | 1.090 (0.992–1.329) | 1.122 (1.012–1.202) | 1.011 (0.871–1.162) |
| 16 / 2 | 1.616 (1.600–1.627) | 0.433 (0.417–0.519) | 1.442 (1.432–1.452) | 0.361 (0.350–0.381) |
| 1025 / 0 | 56.493 (55.464–61.187) | 278.713 (237.729–304.150) | 43.896 (43.235–52.860) | 231.840 (196.777–248.094) |
| 1025 / 1 | 69.700 (64.991–295.341) | 444.960 (388.935–525.227) | 51.558 (50.436–53.801) | 381.215 (314.996–431.692) |
| 1025 / 2 | 20.547 (19.316–22.557) | 4.259 (3.580–4.821) | 12.449 (11.648–12.849) | 2.424 (1.933–2.774) |
| 8193 / 0 | 400.889 (396.562–418.822) | 2043.003 (1795.931–2357.250) | 386.464 (384.460–410.490) | 1828.780 (1585.083–2074.651) |
| 8193 / 1 | 477.163 (471.788–495.554) | 3763.555 (3279.524–4155.660) | 468.087 (465.232–471.992) | 3166.940 (2698.633–3438.780) |
| 8193 / 2 | 40.019 (36.719–45.368) | 6.874 (5.571–7.418) | 36.775 (33.520–38.448) | 7.301 (6.810–7.562) |

## D70

[Wavelet matrix](wavelet_matrix.md) uses the D65 native protocol
with seed 7001, default sizes and identical fixture streams across
cases. No matching Boost operation identified. Defer comparison.
Index xᵢ mod 65536 at width 16. Case 0 times construction. Check
every singleton selection against the original and emit the sum.
For each of 128 requests j, use x at j mod n, or zero when empty.
Sort the endpoints x mod (n+1) and (x >> 10) mod (n+1). Case 1
counts values in [x >> 16, (x >> 16)+256). Case 2 selects the
upper median or emits −1 when empty. These batches use a prebuilt
index. Verify every count by direct filtering and every median
by linear counts of strictly smaller and equal values.

AMD reproduced the 132 original outputs and 108 keys. At
65,537 elements the median for the 128 count queries exceeded
that for median selection. The count workload can traverse
the levels twice. Intel matched all original outputs,
timing keys and package checks.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.510 (0.498–0.632) |  0.200 (0.190–0.240) |
| 0 / 1 | 3.679 (3.669–3.730) |  1.072 (1.071–1.082) |
| 0 / 2 | 0.240 (0.232–0.581) |  0.100 (0.091–0.101) |
| 16 / 0 | 2.804 (2.413–3.166) |  0.972 (0.941–1.262) |
| 16 / 1 | 13.880 (11.152–16.172) |  5.338 (3.966–6.249) |
| 16 / 2 | 27.300 (22.338–28.931) |  10.245 (8.683–10.556) |
| 4099 / 0 | 391.379 (389.695–540.597) |  406.614 (403.870–411.101) |
| 4099 / 1 | 38.431 (37.384–41.961) |  38.117 (37.096–39.320) |
| 4099 / 2 | 26.577 (24.501–30.800) |  24.687 (23.896–25.358) |
| 65537 / 0 | 6231.446 (6188.716–13809.295) |  6498.529 (6485.710–6516.506) |
| 65537 / 1 | 68.189 (66.930–68.826) |  62.054 (61.092–64.887) |
| 65537 / 2 | 72.966 (32.365–82.722) |  33.241 (32.018–34.302) |

## D71

[Persistent segment tree](persistent_segment_tree.md) uses the D65
native protocol with seed 7101 and default sizes. External comparison
deferred. No matching Boost operation identified. Use IntSum over
xᵢ mod 4096. Case 0 builds the root, checks all leaves and emits the
total. Case 1 builds and retains 128 branches from this root and
its descendants. At step j, x is at j mod n or zero for n = 0.
Use parent (x >> 8) mod (j+1). Replace position x mod n by
(x >> 16)−32768, or alias the empty version if n = 0. Emit every
new total. Case 2 queries those 128 prebuilt versions with bounds
x mod (n+1) and (x >> 10) mod (n+1) in sorted order. Emit all
answers. Verify by walking the parent chain and replaying the
edits in chronological order on a flat copy.

An early AMD pilot at n=65537 included tree reclamation in
case 2. The versions' last use preceded the clock read. Its
roughly 2.6 ms batches were discarded. Keep all versions live
through the final timestamp. As with other tables this excludes
the potentially linear final release.

Both hosts agreed on the 132 retained-input output lists and
108 timing keys. At n = 65,537 the corrected median for 128
queries was 45.900 µs on Intel and 12.709 µs on AMD. These
figures exclude destroying the shared versions.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.051 (0.041–0.054) |  0.020 (0.020–0.020) |
| 0 / 1 | 0.424 (0.338–0.449) |  0.110 (0.110–0.111) |
| 0 / 2 | 0.443 (0.360–0.579) |  0.120 (0.111–0.120) |
| 16 / 0 | 0.718 (0.690–0.944) |  0.271 (0.261–0.311) |
| 16 / 1 | 18.080 (16.559–21.035) |  5.969 (5.859–6.660) |
| 16 / 2 | 1.936 (1.665–2.389) |  0.811 (0.701–0.961) |
| 4099 / 0 | 61.516 (59.179–95.364) |  67.182 (66.340–68.674) |
| 4099 / 1 | 27.544 (27.049–30.506) |  25.839 (24.497–31.328) |
| 4099 / 2 | 12.855 (11.220–14.399) |  6.640 (6.379–7.632) |
| 65537 / 0 | 1520.654 (1480.050–1614.804) |  1519.804 (1513.985–1530.931) |
| 65537 / 1 | 95.599 (45.115–101.247) |  34.952 (34.792–35.253) |
| 65537 / 2 | 45.900 (41.581–57.314) |  12.709 (12.469–13.039) |

## D72

[Offline distinct counts](offline_distinct.md) uses the D65 native
protocol with seed 7201 and default sizes. Defer Boost comparison
because no matching batch operation was identified. Time the entire
call including classification, request ordering and window movement.
These timings describe the earlier Mo traversal, since replaced by a
Fenwick sweep over last occurrences.
Emit 128 counts checked against fresh pinned Sets followed by the
numbers of insertions and removals. For request j use x at j mod n
or zero for n = 0.

* Case 0 uses values xᵢ mod 4096 and endpoints x mod (n+1)
  and (x >> 10) mod (n+1) in sorted order.
* Case 1 uses values xᵢ mod 7 and alternates the whole array
  with its first position, or empty when n = 0.
* Case 2 uses value i at position i. Start at x mod (n+1).
  Take 1+((x >> 16) mod 64) positions, truncating at n.

The native replays on the two CPUs agreed on
132 outputs and 108 keys. At n = 65,537 each alternating batch
used 65,537 insertions and no removals. The wide random
intervals averaged about 920,000 insertions and 916,000
removals. The short intervals averaged about 67,000 of each.
Both medians were highest for the wide random workload.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.229 (0.224–0.295) |  0.120 (0.110–0.121) |
| 0 / 1 | 0.230 (0.225–0.275) |  0.120 (0.111–0.121) |
| 0 / 2 | 0.230 (0.225–0.259) |  0.120 (0.110–0.121) |
| 16 / 0 | 16.245 (13.514–20.231) |  4.507 (3.325–5.088) |
| 16 / 1 | 9.264 (9.203–9.788) |  3.335 (3.315–3.345) |
| 16 / 2 | 15.676 (12.343–17.549) |  3.816 (3.495–4.567) |
| 4099 / 0 | 222.151 (218.822–225.276) |  169.366 (166.211–176.035) |
| 4099 / 1 | 134.810 (131.795–146.171) |  109.365 (107.352–110.376) |
| 4099 / 2 | 64.295 (63.050–65.308) |  65.809 (65.278–66.340) |
| 65537 / 0 | 12138.997 (5419.179–12278.919) |  3995.611 (3826.446–4078.356) |
| 65537 / 1 | 7513.472 (7341.978–7712.304) |  2536.660 (2494.536–2594.506) |
| 65537 / 2 | 3556.109 (3519.265–3585.669) |  1253.633 (1251.308–1255.505) |

### Wave 18 verification

The D69–D72 build input digest was
`77f55f9a6882fdfced9254388e19252a2220852eb99e91ed7e6e859aa3b05111`.
Both hosts passed 167 clean offline tasks with 715 passes, zero
failures and zero skips in 164 TestSuite runners. The four
additions contributed 17 cases. All four examples matched
separate package consumers. The maintained drivers agreed
on 5,600 and 108 data rows excluding timings. All four Intel
component checks passed.

## D41 gap relabeling

Compare both native FIFO configurations with the original D41
inputs at the D72 follow-up. Build the gap trial against the
offline package on CPU 3 with `-O3 --fp-mode contract=off`.
Check capacities, paired residual amounts, conservation, cut
membership, edge IDs and total cut capacity outside timing.
Regenerate the original trace for both modes. Keep both output
lists, data and graph inputs alive past the end timestamps.
Repeat the validated pair with the gap mode first when
(case + sample) is odd. Time each solver call including its
result construction. Store all emitted values and both times
in `profiling/D72gap/{intel,amd}/gap_trial/results`. Report µs
per call as median (minimum–maximum).

Both configurations reproduced the 30,610-line D41 trace on
both hosts, with 108 timing keys. At n = 513 in case 2 the
maximum fell from 15.74 ms to 111.69 µs on Intel and from
14.19 ms to 90.84 µs on AMD. The medians for case 0 at this
size increased on both CPUs. That revision kept the FIFO default.
The solver now uses highest-label selection with the gap test on by
default, so the D41 and D42 timings describe replaced code.

| n / case | Intel FIFO | Intel with gap | AMD FIFO | AMD with gap |
|---|---:|---:|---:|---:|
| 2 / 0 | 0.539 (0.510–0.575) | 0.597 (0.547–0.647) | 0.180 (0.180–0.190) | 0.201 (0.190–0.211) |
| 2 / 1 | 0.548 (0.510–0.616) | 0.549 (0.542–0.620) | 0.190 (0.180–0.231) | 0.200 (0.190–0.220) |
| 2 / 2 | 0.541 (0.518–0.700) | 0.575 (0.531–0.641) | 0.191 (0.190–0.231) | 0.210 (0.190–0.211) |
| 16 / 0 | 2.432 (2.279–2.601) | 2.545 (2.384–2.740) | 0.761 (0.731–0.782) | 0.841 (0.751–0.872) |
| 16 / 1 | 4.397 (3.391–5.109) | 3.075 (2.869–3.786) | 1.352 (1.092–1.533) | 0.981 (0.841–1.152) |
| 16 / 2 | 20.237 (2.706–31.251) | 3.864 (2.620–8.525) | 3.886 (0.811–5.609) | 0.952 (0.881–1.492) |
| 129 / 0 | 16.877 (16.227–18.392) | 18.265 (17.779–18.828) | 5.258 (5.088–5.388) | 5.448 (5.268–5.619) |
| 129 / 1 | 43.800 (29.178–60.268) | 19.255 (18.138–32.422) | 15.994 (10.736–21.392) | 6.259 (5.909–12.299) |
| 129 / 2 | 17.488 (5.504–1423.794) | 19.415 (5.161–33.764) | 5.729 (3.786–892.237) | 6.139 (4.116–23.666) |
| 513 / 0 | 30.362 (29.485–36.939) | 31.821 (31.119–33.605) | 21.983 (21.262–23.665) | 23.456 (22.203–24.297) |
| 513 / 1 | 58.443 (37.879–79.157) | 28.660 (28.086–44.653) | 54.713 (34.462–77.107) | 24.307 (23.987–39.499) |
| 513 / 2 | 36.446 (27.832–15737.719) | 32.282 (29.275–111.692) | 23.415 (17.767–14186.795) | 20.681 (17.526–90.838) |

## D73

[Dense Fenwick grid](fenwick_2d.md) uses the D65 native protocol
with seed 7301 over square grids of side s = 0, 4, 65 and
257 (table size n = s²). No matching Boost operation was
identified. Defer comparison. Use xᵢ mod 257 − 128 in row-major
order. Case 0 builds from these values. Cases 1 and 2 operate
on a prebuilt grid. For operation j of 128, let x,y be successive
inputs at j and j+1 cyclically, or zero when empty.

* Case 1 adds (x >> 16) mod 71 − 35 at (x mod s,y mod s).
  Skip edits on an empty grid. For both cases 0 and 1, check
  every cell and the total against a flat array and emit the total.
* Case 2 sums rectangles. Sort x mod (s+1) and (x >> 16) mod
  (s+1) as row bounds, and do the same for y for the columns.
  Check all outputs by direct scans. Retain all prepared
  inputs and the grid beyond timing.

The two native replays agreed on all 132 output lists and
108 timing keys. At side 257 a batch of 128 sums had a higher
median than a batch of 128 additions on both CPUs. A rectangle
answer can require four independent prefix traversals.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.055 (0.042–0.058) |  0.020 (0.020–0.020) |
| 0 / 1 | 0.052 (0.052–0.053) |  0.020 (0.010–0.021) |
| 0 / 2 | 0.608 (0.589–0.641) |  0.150 (0.150–0.160) |
| 16 / 0 | 0.168 (0.146–0.201) |  0.080 (0.070–0.081) |
| 16 / 1 | 1.894 (1.734–256.283) |  0.400 (0.381–0.500) |
| 16 / 2 | 1.388 (0.737–1.833) |  0.430 (0.250–0.461) |
| 4225 / 0 | 21.004 (20.385–22.720) |  6.330 (6.149–6.460) |
| 4225 / 1 | 3.778 (3.282–4.114) |  1.051 (0.982–1.102) |
| 4225 / 2 | 7.065 (6.102–7.628) |  2.404 (2.234–2.514) |
| 66049 / 0 | 125.223 (113.295–195.090) |  106.892 (106.410–110.377) |
| 66049 / 1 | 2.331 (2.143–2.593) |  1.893 (1.793–2.043) |
| 66049 / 2 | 5.388 (4.836–6.105) |  4.697 (4.497–5.138) |

## D74

[Weighted rectangles](rectangle_weights.md) compare part of
Boost.Geometry [rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp).
Bulk construct a quadratic<8,4> tree of signed 64-bit point and
weight pairs. Skip empty regions, iterate closed intersections
and filter out both high boundaries before adding weights.
The reference adapter supplies the half-open policy and reduction.
Time building the index and computing all 128 results together
on both sides. Exclude fixture preparation, final result copying
and destruction of the returned values. The native sweep's own
internal workspace ends during the call. The reference tree is
still live at the clock read. The fixture totals fit signed
64 bits. Checked overflow is outside this comparison.

Use n = 0, 16, 1025, 16385. Let s = 8 for case 1 and 4096
otherwise. Define a(x) = x mod s − s/2 and b(x) =
(x >> 9) mod s − s/2. Point i at (a(xᵢ),b(xᵢ)) has weight
(xᵢ >> 16) mod 101 − 50. For request j take x at j mod n
or j when empty. Cases 0 and 1 start at (a(x),b(x)) with
width and height given by shifting x by 21 and 15 bits
respectively and taking residues modulo s/8+2. Case 2 starts
at (−2048,−2048) and ends at (a(x),b(x)).

AMD agreed on 17,028 lines and 108 timing keys. At n = 16,385
native medians exceeded the reference for cases 0 and 1 and
were lower for case 2. Wider regions can increase the number
of candidates returned by the tree. Intel components passed.
Intel also matched all outputs and timing keys.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.157 (0.154–0.169) | 0.047 (0.046–0.051) | 0.140 (0.130–0.140) | 0.070 (0.060–0.070) |
| 0 / 1 | 0.156 (0.152–0.167) | 0.048 (0.047–0.050) | 0.130 (0.130–0.140) | 0.070 (0.060–0.070) |
| 0 / 2 | 0.157 (0.154–0.168) | 0.062 (0.061–0.065) | 0.140 (0.130–0.141) | 0.080 (0.070–0.081) |
| 16 / 0 | 5.518 (5.330–5.674) | 2.984 (2.789–3.322) | 5.369 (5.217–5.658) | 3.606 (3.545–3.786) |
| 16 / 1 | 2.526 (1.417–3.719) | 1.735 (0.964–2.365) | 2.474 (1.392–3.815) | 2.003 (1.252–2.704) |
| 16 / 2 | 5.160 (5.105–5.222) | 4.112 (3.788–4.495) | 5.148 (4.928–5.368) | 5.148 (4.677–5.679) |
| 1025 / 0 | 132.412 (125.153–135.394) | 85.445 (84.470–88.507) | 100.401 (96.195–104.388) | 66.530 (64.237–70.046) |
| 1025 / 1 | 61.794 (59.641–296.260) | 73.025 (68.238–81.808) | 46.370 (44.987–48.002) | 51.477 (46.950–57.537) |
| 1025 / 2 | 124.281 (118.752–125.934) | 177.772 (164.513–190.093) | 93.691 (89.264–96.686) | 145.409 (136.376–155.014) |
| 16385 / 0 | 2525.295 (2433.727–2564.549) | 1543.378 (1520.665–1569.905) | 1987.721 (1931.706–2018.567) | 1308.155 (1274.474–1331.430) |
| 16385 / 1 | 1420.017 (1389.531–1480.694) | 982.397 (923.828–1075.311) | 1245.781 (1221.043–1273.944) | 828.360 (789.051–885.396) |
| 16385 / 2 | 2493.579 (2438.899–2519.783) | 3012.380 (2702.940–6760.283) | 1970.205 (1939.428–2024.116) | 2407.465 (2223.356–2507.776) |

## D75

[Sparse Fenwick grid](sparse_fenwick_2d.md) uses the D65 native
protocol with seed 7501, n = 0, 16, 1025, 16385 and side
s = 10⁹. No equivalent Boost component identified. Defer
comparison. Site i is (50000i+7,xᵢ mod s). Append a second
declaration for every third site starting at zero. Case 0
builds the empty index. Cases 1 and 2 start from an existing
index. For request j of 128, use consecutive inputs x,y at j
and j+1 cyclically, or zero when empty.

* Case 1 adds (y >> 17) mod 71 − 35 at site x mod n if n
  is nonzero. Validate every stored cell and emit the total
  in cases 0 and 1.
* For case 2 set every site i to xᵢ mod 257 − 128 before
  timing. Query [0,x mod s) × [0,y mod s) and verify each
  answer by a direct scan. Keep the grid and prepared data
  live through both clock reads.

Both hosts passed the 132 output checks and 108 timing keys.
The largest case indexes 16,385 distinct declared sites on
a billion-by-billion grid without materializing the grid.
Separate package consumers also agreed.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.045 (0.044–0.048) |  0.020 (0.020–0.030) |
| 0 / 1 | 0.041 (0.039–0.042) |  0.020 (0.010–0.020) |
| 0 / 2 | 0.373 (0.348–0.545) |  0.120 (0.120–0.141) |
| 16 / 0 | 2.622 (2.422–2.983) |  1.041 (0.981–1.092) |
| 16 / 1 | 9.449 (8.963–10.473) |  3.575 (3.455–3.746) |
| 16 / 2 | 10.684 (10.251–11.789) |  3.896 (3.885–3.926) |
| 1025 / 0 | 405.858 (276.238–502.223) |  149.676 (148.845–154.073) |
| 1025 / 1 | 40.399 (36.685–50.294) |  32.640 (31.447–34.401) |
| 1025 / 2 | 16.755 (16.266–17.731) |  15.373 (14.963–16.676) |
| 16385 / 0 | 3895.237 (3770.287–3934.626) |  3332.741 (3306.542–3436.568) |
| 16385 / 1 | 176.137 (79.605–180.907) |  78.278 (75.885–80.762) |
| 16385 / 2 | 147.198 (137.150–156.217) |  64.968 (63.355–71.147) |

## D76

[Dynamic interval length](interval_coverage.md) compares Boost.ICL
[interval_map](https://github.com/boostorg/icl/blob/7de3f55655984e22f843238f7bd795fea3a5e08d/include/boost/icl/interval_map.hpp)
and [interval_set](https://github.com/boostorg/icl/blob/7de3f55655984e22f843238f7bd795fea3a5e08d/include/boost/icl/interval_set.hpp)
with right-open intervals and signed 64-bit coordinates.
Boost.Container [map](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/map.hpp)
tracks the exact multiplicity of each endpoint pair. Increment
or decrement a signed 64-bit overlap count in interval_map and
measure the [length](https://github.com/boostorg/icl/blob/7de3f55655984e22f843238f7bd795fea3a5e08d/include/boost/icl/concept/interval_associator.hpp)
of all retained segments after each edit. Outside timing rebuild
an interval_set of the remaining intervals at the first, middle
and last steps of each nonempty phase and verify those totals.

Use n = 0, 16, 257, 4099. Declare endpoints 0 through 512 and
prepare both empty containers before timing. Insert n intervals,
then remove the same n in insertion order. After every edit
emit length, count of distinct intervals and remaining copies
of the just-edited pair. With a = x mod 512, b = (x >> 9) mod
512 and c = x mod 64, use [a,a+1), [min(a,b),max(a,b)+1)
and [c,512−c) respectively. No removals fail in this panel.
The reference has no fixed endpoint grid, measures length by
traversal and does not check the full UInt64 multiplicity or
coordinate ranges.

On AMD all three n = 4099 medians were lower for the
fixed-grid implementation. The reference traverses retained
segments for each length and maintains a second map for exact
removal. Neither the cost of choosing the grid nor unbounded
online endpoint insertion is represented. Intel component checks
passed and the Intel Boost comparison matched every output
and timing key.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.090 (0.084–0.105) | 0.024 (0.023–0.027) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.114 (0.079–0.164) | 0.024 (0.023–0.025) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.092 (0.059–0.102) | 0.023 (0.023–0.025) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 11.563 (10.102–12.367) | 4.693 (4.149–4.974) | 3.495 (3.355–4.066) | 1.822 (1.482–2.113) |
| 16 / 1 | 14.510 (13.639–15.291) | 13.991 (12.941–14.838) | 4.968 (4.757–5.258) | 4.717 (4.497–4.908) |
| 16 / 2 | 13.454 (12.779–16.368) | 12.437 (10.700–14.543) | 5.298 (5.077–5.468) | 4.497 (3.997–4.978) |
| 257 / 0 | 349.408 (338.360–360.708) | 477.530 (474.432–497.798) | 133.221 (129.065–137.117) | 168.725 (164.849–181.484) |
| 257 / 1 | 486.319 (480.388–523.112) | 1425.297 (1301.688–1445.976) | 196.657 (193.432–198.239) | 522.689 (491.392–540.195) |
| 257 / 2 | 262.375 (251.005–273.731) | 818.778 (774.818–859.065) | 98.959 (95.133–115.705) | 314.755 (301.515–321.065) |
| 4099 / 0 | 5580.789 (5526.622–5730.499) | 21307.674 (21080.317–21435.796) | 2106.070 (2090.446–2121.673) | 8269.594 (8031.305–8340.341) |
| 4099 / 1 | 9188.224 (9093.211–9267.756) | 42872.867 (42459.395–43226.357) | 3765.885 (3745.845–3778.915) | 19072.693 (18837.508–19471.415) |
| 4099 / 2 | 3243.651 (3127.889–3372.333) | 13878.265 (13639.646–14072.611) | 1371.150 (1359.082–1374.745) | 5600.305 (5584.671–5655.067) |

### Wave 19 verification

The D73–D76 build input digest was
`e5df80a7ed6da35e8c2d1f80d7cbf490b6c0ee51a186c5aad8b0b435e39b53f2`.
Both hosts passed 171 clean offline tasks with 736 passes, zero
failures and zero skips in 168 TestSuite runners. The four
additions contributed 20 cases. All four examples matched
separate package consumers. The maintained drivers agreed
on 5,600 and 108 data rows excluding timings.

## D77

[Byte gap buffer](gap_buffer.md) has partial overlap with the
[Boost.Container vector](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/vector.hpp)
of unsigned bytes. Match insertion, single-byte erasure and
cursor accounting in an adapter. No external gap or run views.

Load the low bytes of the n inputs. Reserve at least 256 spare
bytes, move the cursor to floor(n/2) and exclude this setup.
For i = 0 through 255 take x from input i mod n, or i if empty.
Edit at the current cursor, alternately at either end starting
at the front, or at x modulo (current length + 1), respectively.
Move there, insert bits 8–15 of x, advance past them and on
every fourth iteration delete that byte and back up. Time the
256 edits including writing each resulting cursor. Also compare
all final bytes outside the clock. An untimed native replay
in `movements` checks each reported relocation count against
cursor distance, compares the full result with stdlib List and
counts the suffix length at each insertion and again on each
erasure. The latter is a logical shift count for a contiguous
array, independent of how vector copies overlapping memory.

At n = 65,537 local editing shifted zero old bytes in the gap
and 10,486,080 logically in the contiguous sequence. Alternating
ends shifted 16,769,151 versus 8,400,960. Random edits averaged
about 5.65 versus 10.44 million bytes. AMD medians favored the gap
only for the local trace at that size. The scalar loops move one
byte at a time. The logical count cannot predict the cost of the
reference's bulk shifts. Intel movement counts agreed. The Intel
Boost comparison also matched all outputs and timing keys.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 4.386 (3.600–4.413) | 0.427 (0.421–0.512) | 1.433 (1.312–1.443) | 0.280 (0.270–0.281) |
| 0 / 1 | 7.625 (7.544–20.720) | 1.697 (1.667–1.755) | 8.473 (8.443–9.845) | 0.471 (0.470–0.490) |
| 0 / 2 | 1.672 (1.667–1.687) | 3.866 (3.839–3.895) | 1.593 (1.583–1.602) | 1.061 (1.052–1.102) |
| 16 / 0 | 1.622 (1.617–1.633) | 2.734 (2.724–2.817) | 1.422 (1.412–1.442) | 0.821 (0.811–0.821) |
| 16 / 1 | 8.800 (8.757–8.991) | 1.805 (1.778–1.838) | 9.925 (9.905–11.578) | 0.501 (0.500–0.501) |
| 16 / 2 | 6.738 (6.628–7.771) | 4.727 (4.227–5.595) | 5.839 (5.448–6.089) | 1.212 (1.102–1.242) |
| 4099 / 0 | 1.679 (1.676–1.693) | 9.630 (9.517–9.840) | 1.402 (1.382–1.422) | 4.657 (4.607–9.123) |
| 4099 / 1 | 226.891 (226.828–241.208) | 6.409 (6.351–6.466) | 326.794 (326.413–338.420) | 2.684 (2.674–2.825) |
| 4099 / 2 | 82.221 (76.447–84.224) | 13.947 (13.355–14.470) | 111.408 (108.634–142.385) | 5.618 (5.398–5.839) |
| 65537 / 0 | 1.739 (1.735–1.890) | 117.103 (116.799–142.810) | 1.412 (1.392–1.422) | 42.604 (41.773–42.795) |
| 65537 / 1 | 3545.066 (3525.333–3555.299) | 173.363 (173.178–180.116) | 5002.612 (5001.090–5144.045) | 49.034 (48.123–50.326) |
| 65537 / 2 | 2656.642 (2546.326–2902.270) | 148.058 (139.160–152.355) | 1682.380 (1629.570–2025.227) | 44.918 (43.025–46.951) |

## D78

[Byte rope](byte_rope.md) follows the D65 native protocol with
seed 7801. No Boost equivalent identified for a shared, balanced
byte rope. Defer comparison. Use the low bytes as initial data.
Prepare 128 cuts from x at j mod n, reduced modulo n+1, or zero
when empty. Measure construction, 128 indexed reads (reduce each
cut modulo n), or 128 rotations by splitting at the cut and
concatenating suffix then prefix with a read of the new first
byte. Use −1 for missing bytes on empty inputs. Rotations include
release of replaced roots and retain the original throughout.
Check every observed byte via modular offsets, the final flattened
List and preservation of the input snapshot. Also emit final
length and height. Full flattening and checks are outside timing.

For the 65,537-byte trace AMD recorded height 11 after building
and 12 after 128 rotations, retaining all bytes. These heights
describe these cuts only. Reference counting, node allocation
and small leaf copies contribute to the edit time. Intel outputs and timing keys matched.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.041 (0.040–0.055) |  0.020 (0.010–0.020) |
| 0 / 1 | 0.484 (0.277–0.594) |  0.080 (0.070–0.081) |
| 0 / 2 | 0.407 (0.402–0.605) |  0.161 (0.160–0.190) |
| 16 / 0 | 0.074 (0.069–0.079) |  0.040 (0.040–0.051) |
| 16 / 1 | 0.805 (0.779–0.977) |  0.310 (0.300–0.311) |
| 16 / 2 | 38.930 (30.563–45.267) |  13.351 (11.287–14.312) |
| 4099 / 0 | 2.707 (2.655–2.945) |  1.292 (1.272–1.392) |
| 4099 / 1 | 1.927 (1.609–2.902) |  0.651 (0.551–0.691) |
| 4099 / 2 | 151.843 (126.761–173.177) |  84.057 (80.542–306.092) |
| 65537 / 0 | 23.691 (20.734–26.670) |  19.910 (19.740–21.352) |
| 65537 / 1 | 2.407 (2.037–3.121) |  1.392 (1.332–2.243) |
| 65537 / 2 | 131.070 (128.173–153.172) |  112.039 (109.595–122.655) |

## D79

[Piece table](piece_table.md) uses the D65 native protocol with
seed 7901. No Boost equivalent identified. Defer comparison.
Start from low bytes. For i in 0 through 255 take x from
input i modulo n, or i for n = 0. Prepare a single byte
from bits 8–15, a local position floor(n/2)+i, a scattered
position x modulo (n+i+1) and a lookup x modulo (n+256).
Measure construction, 256 local insertions, 256 scattered
insertions or 256 indexed reads after scattered insertion.
Record piece counts after each edit and each lookup result.
Reserve 514 output integers. Verify every read, source sizes
and the entire flattened document against stdlib List outside
timing, then emit the final piece and byte counts.

At n = 65,537 the local stream retained three pieces after 256
edits. The scattered stream retained 509–513. The timing includes
rebuilding descriptors at each edit. These timings predate the
balanced tree of pieces that replaced the flat list. The original source stays
fixed while inserted bytes accumulate. Intel outputs and timing keys matched.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.018 (0.015–0.019) |  0.020 (0.010–0.021) |
| 0 / 1 | 4.799 (4.756–5.214) |  4.397 (4.376–4.417) |
| 0 / 2 | 4.784 (4.743–4.921) |  4.387 (4.377–4.397) |
| 0 / 3 | 0.518 (0.505–0.735) |  0.491 (0.490–0.501) |
| 16 / 0 | 0.030 (0.029–0.048) |  0.030 (0.030–0.040) |
| 16 / 1 | 6.625 (6.569–6.717) |  6.240 (6.219–6.289) |
| 16 / 2 | 51.219 (45.862–53.488) |  42.965 (39.279–44.568) |
| 16 / 3 | 3.780 (3.751–3.804) |  3.906 (3.895–5.569) |
| 4099 / 0 | 0.052 (0.048–0.083) |  0.060 (0.050–0.061) |
| 4099 / 1 | 6.559 (6.533–6.588) |  6.319 (6.300–6.359) |
| 4099 / 2 | 71.815 (70.096–74.051) |  63.516 (61.843–65.739) |
| 4099 / 3 | 8.289 (7.856–10.462) |  5.128 (4.927–5.298) |
| 65537 / 0 | 0.927 (0.832–1.044) |  0.541 (0.501–0.621) |
| 65537 / 1 | 6.679 (6.600–6.754) |  6.260 (6.230–6.920) |
| 65537 / 2 | 73.973 (69.214–81.952) |  63.115 (60.882–66.581) |
| 65537 / 3 | 8.348 (7.444–9.029) |  5.268 (4.907–5.538) |

## D80

[Byte history](byte_history.md) uses the D65 native protocol
with seed 8001. No Boost equivalent identified. Defer comparison.
Start from low bytes. Prepare 256 one-byte ropes and positions
as in the D79 scattered stream. With controls and initial rope
built, time all insertions using `replace` with limits 0, 8
and 256 respectively. Include release of evicted versions.
Case 3 starts after the same limit-256 edits and times 256 undos
then 256 redos including the resulting length at each step.
Reserve 514 output integers. Check all observed lengths, both
history counts and the flattened bytes of every retained version
against a List replay after timing. Emit final length and undo
count in all cases.

Each limit permits a different number of retained versions,
so these AMD medians describe different memory lifetimes.
The last case measures navigation through already built roots.
Replaying all retained bytes is excluded. Intel outputs and timing keys matched.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 74.377 (70.108–74.749) |  21.993 (21.953–22.033) |
| 0 / 1 | 78.329 (77.456–79.156) |  23.786 (23.716–23.816) |
| 0 / 2 | 53.810 (53.656–56.006) |  16.926 (16.895–18.508) |
| 0 / 3 | 28.576 (28.406–29.840) |  8.112 (8.102–8.132) |
| 16 / 0 | 229.762 (211.880–264.401) |  69.595 (64.087–79.309) |
| 16 / 1 | 238.769 (218.227–275.569) |  70.346 (66.080–80.832) |
| 16 / 2 | 195.462 (186.189–221.566) |  59.269 (55.774–66.991) |
| 16 / 3 | 28.724 (26.505–30.494) |  8.133 (8.112–8.142) |
| 4099 / 0 | 620.030 (613.242–667.945) |  238.951 (236.026–241.565) |
| 4099 / 1 | 621.941 (612.552–629.209) |  237.809 (236.317–241.024) |
| 4099 / 2 | 511.480 (482.134–531.448) |  184.038 (180.873–185.029) |
| 4099 / 3 | 22.890 (22.824–25.637) |  8.232 (8.203–8.302) |
| 65537 / 0 | 860.560 (849.400–885.376) |  334.896 (329.037–337.410) |
| 65537 / 1 | 867.410 (851.618–890.484) |  329.628 (326.583–335.196) |
| 65537 / 2 | 645.233 (637.585–706.252) |  260.503 (254.644–262.005) |
| 65537 / 3 | 23.022 (22.943–23.177) |  8.593 (8.333–8.864) |

### Wave 20 verification

The D77–D80 build input digest was
`ee59b098a91fcdb334947ff5b8b677b2d72e4f2e88ac82d74120f276120b4807`.
AMD passed 175 clean offline tasks with 758 passes, zero
failures and zero skips in 172 TestSuite runners. The four
additions contributed 22 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending. AddressSanitizer passed 77 cases across 16 runners on both hosts.

## D81

[Compressed radix map](radix_map.md) follows the D65 native
protocol with seed 8101 and n = 0, 16, 1025, 8193. Rechecked
Boost HEAD for wave 21. No direct equivalent identified for
D81–D84. External comparisons deferred. Form a key from the
four little-endian bytes of x followed by the two little-endian
bytes of its index, with index as value. Case 0 builds these
keys. Case 1 builds with 96 leading bytes of value 42. On the
latter fixture time 512 lookups (case 2) or deletion of all
even-indexed keys (case 3). Probe j selects key x at j mod n
reduced modulo n, or empty for n = 0. Append 255 on odd j.
Return −1 on a miss.

Compare every key, each probe and full lexicographic output
with ByteTrie outside timing. Emit map length and both retained
byte counts after each workload, reserving 515 outputs. Count
the map header plus arena capacity times the compiled entry
size and all label capacities for compressed edges. Values fit
inline. Exclude allocator overhead, caller fixtures and temporary
buffers. Freed slots remain in both arenas.

At n = 8193 the compressed arena retained about 1.09 MB
and ByteTrie 3,145,768 bytes on the build traces. A 96-byte
shared prefix extends one label. Long unique tails and allocator
metadata would change the comparison. Intel outputs and timing keys matched.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.055 (0.055–0.088) |  0.020 (0.020–0.030) |
| 0 / 1 | 0.054 (0.052–0.056) |  0.020 (0.020–0.030) |
| 0 / 2 | 3.241 (3.189–3.453) |  1.242 (1.222–1.332) |
| 0 / 3 | 0.041 (0.038–0.043) |  0.020 (0.010–0.020) |
| 16 / 0 | 1.413 (1.155–1.715) |  0.530 (0.500–0.581) |
| 16 / 1 | 2.985 (2.787–3.146) |  0.922 (0.862–0.961) |
| 16 / 2 | 55.761 (52.794–84.471) |  18.768 (16.676–21.803) |
| 16 / 3 | 1.187 (0.952–1.317) |  0.491 (0.450–0.551) |
| 1025 / 0 | 160.668 (157.751–220.476) |  173.472 (169.666–176.657) |
| 1025 / 1 | 183.540 (179.523–188.370) |  196.747 (194.273–200.963) |
| 1025 / 2 | 108.832 (103.012–258.059) |  112.931 (107.853–116.235) |
| 1025 / 3 | 127.335 (122.693–133.129) |  132.890 (126.311–141.123) |
| 8193 / 0 | 1791.532 (1755.156–3946.538) |  1973.840 (1944.134–1995.262) |
| 8193 / 1 | 4477.163 (4429.863–4550.924) |  2215.244 (2187.662–2278.490) |
| 8193 / 2 | 310.954 (297.323–326.569) |  153.932 (147.723–160.422) |
| 8193 / 3 | 2547.760 (2495.386–2589.733) |  1264.038 (1236.808–1291.470) |

## D82

[Streaming Aho–Corasick](aho_corasick.md) uses D65's native
protocol with seed 8201 and n = 0, 16, 1025, 16385. Initial
patterns are empty, [1], [2,1], [1,2,1], [2,1]. For cases
0–2 scan x mod 4 and add floor(n/128) patterns. Pattern i
among the additions takes 3+(i mod 8) two-bit symbols from
x at i, low bits first. Time compilation, single-feed search,
or a first empty feed then seven-byte chunks with output
concatenation. Case 3 times single-feed search on zeros with
the initial five patterns plus 1–16 nested all-zero needles.

Check all ordered records against per-ID KMP scans outside
timing. Emit each match count, total records, state count and
retained state-array plus terminal-ID capacities in bytes
(excluding headers outside those arrays, output and allocator
overhead). Comparisons with Boost are deferred.

At n = 16,385 the zero stream produced 278,426 records from
22 states. The output list dominates the storage in that case.
The chunked case additionally pays for merging result Lists.
All ordered matches agreed with the independent scans on both hosts.
Intel outputs and timing keys matched.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.539 (0.495–0.718) |  0.170 (0.160–0.171) |
| 0 / 1 | 0.123 (0.120–0.192) |  0.040 (0.030–0.041) |
| 0 / 2 | 0.087 (0.086–0.174) |  0.030 (0.030–0.030) |
| 0 / 3 | 0.124 (0.098–0.238) |  0.040 (0.030–0.070) |
| 16 / 0 | 0.453 (0.410–0.496) |  0.170 (0.170–0.180) |
| 16 / 1 | 0.591 (0.479–0.728) |  0.200 (0.181–0.211) |
| 16 / 2 | 1.208 (0.999–1.683) |  0.371 (0.350–0.471) |
| 16 / 3 | 1.246 (1.080–1.549) |  0.381 (0.371–0.410) |
| 1025 / 0 | 3.379 (2.889–3.737) |  0.882 (0.801–1.052) |
| 1025 / 1 | 39.832 (36.357–45.085) |  10.866 (10.155–11.247) |
| 1025 / 2 | 87.361 (79.789–110.452) |  26.991 (26.059–28.402) |
| 1025 / 3 | 99.065 (81.931–137.126) |  29.134 (28.914–30.046) |
| 16385 / 0 | 17.290 (16.655–17.795) |  13.561 (13.400–14.242) |
| 16385 / 1 | 325.258 (315.282–346.550) |  286.863 (283.488–297.770) |
| 16385 / 2 | 1481.215 (1418.019–1513.527) |  591.092 (577.001–603.171) |
| 16385 / 3 | 2892.983 (2845.817–3097.691) |  1232.561 (1088.313–1463.570) |

## D83

[Bounded approximate lookup](approximate_keys.md) uses D65's
native protocol with seed 8301 and n = 0, 16, 1025, 8193. For
each key take eight successive two-bit symbols from x, low bits
first, followed by two little-endian bytes of the key index.
Build before timing. Query the first key (ten zeros when
empty) with bounds 0, 2 and 10. Include result construction.
Check all matches, scores and order against full rectangular
tables over all dictionary keys. Emit matches, summed distance,
visited edge bytes and pruned branches. Boost comparison deferred.

On the n = 8193 traces the exact lookup examined about 30
edge bytes. At threshold ten it examined over 35,000 and
returned every key. Pruning depends on the query and threshold.
Memory for copied matches is separate from row workspace.
Intel outputs and timing keys matched.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.042 (0.040–0.043) |  0.020 (0.010–0.020) |
| 0 / 1 | 0.041 (0.040–0.043) |  0.020 (0.010–0.021) |
| 0 / 2 | 0.043 (0.040–0.044) |  0.020 (0.010–0.020) |
| 16 / 0 | 1.030 (0.815–1.147) |  0.421 (0.361–0.491) |
| 16 / 1 | 3.422 (3.157–4.350) |  1.362 (1.202–1.602) |
| 16 / 2 | 9.826 (9.467–266.633) |  4.146 (4.086–4.226) |
| 1025 / 0 | 1.423 (0.873–2.111) |  0.721 (0.691–0.801) |
| 1025 / 1 | 27.841 (24.632–30.046) |  28.533 (26.090–32.519) |
| 1025 / 2 | 156.858 (153.914–167.442) |  183.237 (182.475–183.988) |
| 8193 / 0 | 1.018 (0.925–1.126) |  1.081 (1.011–1.142) |
| 8193 / 1 | 80.144 (65.565–87.162) |  85.359 (70.216–92.089) |
| 8193 / 2 | 1056.051 (1032.328–1089.865) |  1225.851 (1224.449–1228.965) |

## D84

[Prefix pages](prefix_page.md) use D65's native protocol with
seed 8401 and n = 0, 16, 1025, 8193. Before timing prepare 96
bytes of value 42 as prefix and extend with the big-endian
two-byte key index and low byte of x. For 64 requests use no
cursor every eighth time starting at zero, otherwise use key x
at request index modulo n reduced modulo n. Empty dictionaries
use no cursor. Time 64 calls at limits 1, 16 and 128, retaining
all pages. Verify every byte against slices of the input, already
in increasing numeric order. Emit each page length. External
comparison deferred.

Larger limits allow more owned key copies and longer output
lifetimes. The measured batch retains even the repeated first
pages. At n = 8193 even the largest limit leaves most of the
dictionary outside each returned page. Intel outputs and timing keys matched.

| n / case | Intel Mojo | AMD Mojo |
|---|---:|---:|
| 0 / 0 | 0.459 (0.455–0.461) |  0.180 (0.170–0.181) |
| 0 / 1 | 0.464 (0.458–0.501) |  0.180 (0.170–0.181) |
| 0 / 2 | 0.461 (0.455–0.505) |  0.171 (0.170–0.180) |
| 16 / 0 | 20.914 (18.947–22.000) |  6.370 (6.079–6.580) |
| 16 / 1 | 95.759 (80.679–106.063) |  29.615 (24.998–32.709) |
| 16 / 2 | 93.688 (81.188–109.351) |  29.825 (25.389–33.701) |
| 1025 / 0 | 26.383 (18.932–52.937) |  16.275 (15.504–17.246) |
| 1025 / 1 | 63.981 (61.972–66.147) |  58.128 (56.876–59.460) |
| 1025 / 2 | 369.645 (342.168–381.826) |  302.597 (289.317–320.323) |
| 8193 / 0 | 20.190 (18.950–21.062) |  19.550 (17.797–20.181) |
| 8193 / 1 | 67.024 (65.901–78.503) |  61.433 (59.530–62.454) |
| 8193 / 2 | 392.828 (386.472–410.039) |  322.637 (317.119–341.425) |

### Wave 21 verification

The D81–D84 build input digest was
`fbf98962edac0d1dee7142b621f1c64607eaee0397837472120c6bc9823fc5aa`.
AMD passed 179 clean offline tasks with 780 passes, zero
failures and zero skips in 176 TestSuite runners. The four
additions contributed 22 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending.

## D85

[Byte suffix array](suffix_array.md) has a partial comparison
with Boost.Range
[sort](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/sort.hpp)
using
[lexicographical_compare](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/lexicographical_compare.hpp)
on [iterator ranges](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/iterator_range.hpp)
of unsigned bytes. Rechecked HEAD and the Range gitlink for
wave 22. There is no direct suffix rank builder in this
comparison. Use n = 0, 16, 513, 4097, seed 8501. Input i is
x mod 256, i mod 7 or zero respectively. Include copying the
text, ordering all nonempty suffixes, constructing the inverse
and retaining all three arrays. After timing emit alternating
position and rank entries with 2n integers reserved. During
the trace run also repeat the external sort with a counter on
the suffix comparator and check its entire order, recording
calls separately. Equal and periodic strings can require long
common-prefix scans in this adapter.

At n = 4097 the external sort made 57,373–60,973 comparator
calls on the random fixtures, 57,916 on period seven and
41,511 on identical bytes. The counter excludes per-call byte
work. Native AMD medians were lower on all three at that size.
The reference compares complete suffixes, so the gap cannot be
attributed to language or compiler in isolation. Intel matched
all outputs, comparator call counts and timing keys.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.015 (0.014–0.016) | 0.011 (0.011–0.012) | 0.020 (0.020–0.021) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.015 (0.014–0.016) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.015 (0.015–0.016) | 0.011 (0.010–0.011) | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.357 (0.336–0.392) | 0.323 (0.209–0.366) | 0.401 (0.400–0.441) | 0.221 (0.170–0.250) |
| 16 / 1 | 0.498 (0.482–0.526) | 0.150 (0.147–0.167) | 0.701 (0.631–0.782) | 0.120 (0.120–0.121) |
| 16 / 2 | 0.587 (0.579–0.600) | 0.125 (0.122–0.129) | 0.922 (0.831–0.981) | 0.110 (0.110–0.120) |
| 513 / 0 | 3.291 (1.837–3.483) | 26.978 (25.580–31.783) | 3.635 (1.913–3.906) | 16.885 (15.163–22.364) |
| 513 / 1 | 23.960 (23.917–24.151) | 17.416 (15.403–22.126) | 19.610 (19.470–19.880) | 13.551 (13.500–14.082) |
| 513 / 2 | 29.312 (28.972–29.472) | 11.339 (11.152–11.439) | 15.893 (15.864–15.914) | 11.087 (11.056–11.107) |
| 4097 / 0 | 42.903 (41.903–50.158) | 319.416 (311.613–344.489) | 30.626 (30.045–30.786) | 258.740 (256.697–261.345) |
| 4097 / 1 | 362.670 (357.318–374.647) | 943.916 (939.271–960.392) | 149.987 (149.195–154.053) | 942.112 (941.111–949.493) |
| 4097 / 2 | 386.609 (373.096–422.551) | 637.300 (631.402–677.129) | 144.337 (143.266–146.331) | 630.031 (628.719–631.333) |

## D86

[Adjacent prefix lengths](adjacent_lcp.md) have no identified
Boost equivalent. Use the D65 native protocol with n = 0, 16,
4099, 65537 and seed 8601. Take x mod 256, i mod 7 or zero by
case. Measure construction from an existing D85 index including
output allocation. Verify all lengths after timing by direct
comparison for random bytes and by the remaining length of the
shorter suffix when first bytes agree for periodic and constant
inputs. Emit the sum, maximum and output capacity in bytes.

On the all-zero 65,537-byte case, the lengths sum to
2,147,516,416 with maximum 65,536. The output capacity was
524,296 bytes. The reused match length avoids revisiting all
these matching pairs. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.020–0.020) |
| 0 / 1 | 0.020 (0.020–0.020) |
| 0 / 2 | 0.020 (0.020–0.020) |
| 16 / 0 | 0.050 (0.040–0.070) |
| 16 / 1 | 0.040 (0.040–0.050) |
| 16 / 2 | 0.040 (0.040–0.040) |
| 4099 / 0 | 8.773 (8.653–8.903) |
| 4099 / 1 | 4.637 (4.617–4.727) |
| 4099 / 2 | 4.677 (4.577–4.718) |
| 65537 / 0 | 356.398 (352.613–360.735) |
| 65537 / 1 | 76.025 (75.123–76.615) |
| 65537 / 2 | 72.950 (72.780–73.842) |

## D87

[Prefix intervals](suffix_range.md) have a partial comparison
with Boost.Range
[equal_range](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/equal_range.hpp)
using two comparator directions on suffixes truncated to pattern
length. Use D85 inputs with seed 8701 and prepare both suffix
orders before the clock. For j = 0 through 127 take a substring
starting at x indexed by j mod n, reduced modulo n, of length
j mod 67 truncated at the end. Use an empty string if n = 0.
Append 255 when j mod 3 = 2. Time searching all 128 prepared
patterns including writing lower and upper ranks into a buffer
reserved for 256 integers. The native KMP tests separately
check actual occurrences and the final empty boundary.

For the 4097-byte AMD batches the reference had a lower median
on random input. The native median was lower on period seven.
The constant-byte timing ranges overlapped. These rank queries
exclude copying actual occurrences. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.140 (0.130–0.140) | 0.230 (0.220–0.231) |
| 0 / 1 | 0.130 (0.130–0.141) | 0.230 (0.230–0.231) |
| 0 / 2 | 0.130 (0.130–0.141) | 0.230 (0.230–0.240) |
| 16 / 0 | 3.295 (3.075–3.656) | 1.413 (1.282–1.643) |
| 16 / 1 | 3.175 (3.104–3.555) | 1.622 (1.502–1.793) |
| 16 / 2 | 3.095 (2.984–3.285) | 2.554 (2.093–3.044) |
| 513 / 0 | 9.995 (9.735–10.036) | 6.220 (6.019–8.953) |
| 513 / 1 | 16.235 (15.753–16.936) | 13.941 (13.170–15.444) |
| 513 / 2 | 21.102 (20.631–21.642) | 18.708 (18.128–19.179) |
| 4097 / 0 | 13.680 (13.481–15.693) | 10.406 (10.316–13.250) |
| 4097 / 1 | 23.275 (23.005–23.596) | 27.432 (27.271–28.793) |
| 4097 / 2 | 29.094 (28.563–29.164) | 28.964 (28.353–29.104) |

## D88

[Longest repeats](longest_repeated.md) use the D86 cases
and native-only measurement protocol, seed 8801. Time one
solve from a prebuilt suffix order including scratch and
construction of the optional witness. Check against direct
adjacent byte walks on random data, the known longest repeat
on periodic and constant inputs and KMP for the two earliest
offsets. Emit length, then both offsets when present. No
direct Boost comparison was identified.

At n = 65,537 the equal-byte input yielded a repeat of length
65,536 at offsets zero and one. Overlap is essential for this
result. The measured solve excludes suffix sorting. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.010–0.021) |
| 16 / 0 | 0.061 (0.060–0.090) |
| 16 / 1 | 0.070 (0.070–0.081) |
| 16 / 2 | 0.060 (0.060–0.071) |
| 4099 / 0 | 11.027 (10.846–11.166) |
| 4099 / 1 | 6.930 (6.911–7.431) |
| 4099 / 2 | 6.871 (6.851–10.005) |
| 65537 / 0 | 393.464 (391.631–397.290) |
| 65537 / 1 | 122.275 (120.111–123.497) |
| 65537 / 2 | 117.307 (116.827–118.529) |

### Wave 22 verification

The D85–D88 build input digest was
`ac9fd7453a627877386e1775b48b526daf4d20f5edc9ff4105a62a7b0a8481df`.
AMD passed 183 clean offline tasks with 796 passes, zero
failures and zero skips in 180 TestSuite runners. The four
additions contributed 16 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending.

## D89

[Generational slots](slot_arena.md) have a partial comparison
with Boost.Pool
[object_pool](https://github.com/boostorg/pool/blob/740c8076f9d02f0216e8f3dbb15d2fd80f67d7f4/include/boost/pool/object_pool.hpp).
Rechecked HEAD and the Pool gitlink
`740c8076f9d02f0216e8f3dbb15d2fd80f67d7f4` (BSL 1.0).
The external executable uses live pointers only. It never
follows a released pointer. It lacks generation and ownership
checks. Its ordered release can require a linear search.

Use n = 0, 16, 513, 4097, seed 8901. Prepare empty owners
and reserve n keys or pointers. Case 0 times insertion of n
stream words. Other cases prepare those entries outside timing
and address j = xᵢ mod n for i in [0,n). Case 1 emits the
current value. Case 2 emits the removed value and replaces
its key with a fresh insertion of i. Afterwards emit all n
live values in key-array order. Reserve 2n output integers.

At n = 4097 the live-pointer adapter had lower medians on
all three AMD batches. Replacing the just-released element
lets it reuse the same storage. It provides no stale-key
rejection. The largest native insertion outlier was over nine
times its median. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.010–0.020) | 0.010 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.020) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.020 (0.010–0.021) | 0.010 (0.010–0.020) |
| 16 / 0 | 0.160 (0.151–0.170) | 0.040 (0.040–0.051) |
| 16 / 1 | 0.050 (0.050–0.060) | 0.040 (0.030–0.041) |
| 16 / 2 | 0.240 (0.231–0.260) | 0.030 (0.030–0.040) |
| 513 / 0 | 3.235 (3.225–3.285) | 1.071 (0.981–1.112) |
| 513 / 1 | 1.282 (1.272–1.282) | 0.691 (0.681–0.691) |
| 513 / 2 | 6.710 (6.700–6.730) | 0.681 (0.671–0.681) |
| 4097 / 0 | 25.318 (25.067–245.841) | 10.957 (10.797–11.267) |
| 4097 / 1 | 11.087 (11.047–11.337) | 5.428 (5.418–5.439) |
| 4097 / 2 | 53.401 (53.290–53.511) | 5.898 (5.859–6.169) |

## D90

[Dense slot map](dense_slot_map.md) uses the D65 native
protocol with seed 9001 and default sizes. External comparison
is deferred. Time appending the stream words while retaining
keys, a full dense sum, or removing even-numbered handles in
insertion order and summing the removed values. Cases 1 and
2 start from prebuilt maps. Check all handles, both directions
of the inverse and the sum outside timing. Emit the sum, live
count, arena buffer bytes, combined value and reverse buffer
bytes and caller key buffer bytes by capacity and type size.
Exclude fixed handles, the shared identity and allocator metadata.

After removing even handles from n = 65,537, 32,768 values
remained. The slot buffer retained 4,194,304 bytes, the dense
and reverse buffers 2,097,152, and caller keys 1,572,888.
Removal compacts the live prefix while retaining capacity.
Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.010–0.020) |
| 16 / 0 | 0.391 (0.380–0.401) |
| 16 / 1 | 0.020 (0.020–0.020) |
| 16 / 2 | 0.050 (0.040–0.051) |
| 4099 / 0 | 63.275 (62.594–70.016) |
| 4099 / 1 | 0.902 (0.801–0.982) |
| 4099 / 2 | 7.691 (7.641–7.932) |
| 65537 / 0 | 1006.930 (1001.552–1009.543) |
| 65537 / 1 | 12.469 (12.429–12.479) |
| 65537 / 2 | 125.640 (125.449–125.980) |

## D91

[Index-linked deque](linked_deque.md) has a partial comparison
with Boost.Container
[list](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/list.hpp)
using insert, single-element splice and erase with live iterators.
The reference has no corresponding stale-key check. Seed 9101,
n = 0, 16, 1025, 16385. Reserve n keys and n+1 output integers.

Case 0 times insertion of i at the front for odd xᵢ and at
the back for even xᵢ. Cases 1 and 2 start with increasing IDs.
Time moving i before xᵢ mod n for every i in order or removing
and recording even IDs in order, respectively. Emit all remaining
IDs from front to back after timing.

At n = 16,385 the reference had lower AMD medians on insertion,
relinking and removal. Its splice operates on live iterators.
The native operation validates both handles before unlinking.
There is no invalid-handle trace for the external list.
Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.231 (0.220–0.241) | 0.090 (0.080–0.101) |
| 16 / 1 | 0.100 (0.090–0.150) | 0.070 (0.050–0.110) |
| 16 / 2 | 0.060 (0.050–0.060) | 0.040 (0.040–0.050) |
| 1025 / 0 | 11.508 (11.428–11.587) | 10.616 (10.185–10.716) |
| 1025 / 1 | 4.977 (4.828–5.208) | 1.763 (1.543–1.893) |
| 1025 / 2 | 2.924 (2.924–2.945) | 1.833 (1.832–1.843) |
| 16385 / 0 | 188.324 (187.683–191.269) | 168.945 (168.454–172.480) |
| 16385 / 1 | 167.282 (166.100–169.135) | 29.655 (27.983–30.326) |
| 16385 / 2 | 46.891 (46.520–47.031) | 29.725 (29.535–29.936) |

## D92

[Sparse set](sparse_set.md) uses the D65 native protocol with
seed 9201, default sizes and universe n. The pinned Set serves
as a membership oracle. No external comparison was identified.
Time n insertions of xᵢ mod n into an already allocated empty
set, membership for each possible key after insertion, or n
clear-and-insert pairs starting with the same initial fill.
Check counts and final membership outside timing. Emit the
number of true responses, final size and combined retained
capacity bytes of both integer arrays.

For the 65,537-element universe both initialized arrays
retained 1,048,592 bytes even when repeated clears left only
one element live. Timings exclude that initialization. The
design trades space proportional to the universe for constant
time membership and logical clearing. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.010–0.020) |
| 16 / 0 | 0.090 (0.090–0.230) |
| 16 / 1 | 0.030 (0.020–0.030) |
| 16 / 2 | 0.090 (0.080–0.090) |
| 4099 / 0 | 31.918 (31.448–35.663) |
| 4099 / 1 | 1.653 (1.642–1.752) |
| 4099 / 2 | 17.567 (17.517–17.647) |
| 65537 / 0 | 591.512 (586.215–594.637) |
| 65537 / 1 | 33.009 (31.217–33.240) |
| 65537 / 2 | 308.335 (307.745–310.298) |

### Wave 23 verification

The D89–D92 build input digest was
`d42b71dfd6d68c5ba2185bb83f55850d9289402b14edb15f18e3f4e19679e5ed`.
AMD passed 187 clean offline tasks with 813 passes, zero
failures and zero skips in 184 TestSuite runners. The four
additions contributed 17 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending.

## D93

[Min–max heap](min_max_heap.md) has a partial comparison with
Boost.Container [multiset](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/set.hpp)
at gitlink `4b9cff56a71d530eb17156edb66cea3f33dfd64c` (BSL 1.0).
Rechecked HEAD for wave 24. Use seed 9301, n = 0, 16, 1025,
16385. Insert xᵢ, increasing i, or xᵢ mod 8 before timing.
Time alternating removals beginning at the minimum. Boost
erases by iterator. Emit all keys in order into a reserved
n-item list. The implementations differ in allocation and
release costs. A separate native replay counts comparisons
during insertion and removal and checks all outputs against
the uninstrumented heap. Measure the latter's Int buffer
capacity before draining.

At n = 16,385 the native Int buffer occupied 262,144 bytes.
Across nine measured samples the average comparison counts for
insertion were about 39,906, 103,780 and 36,268. Removal used
627,883, 621,279 and 551,824 respectively. All three native
drain medians exceeded the iterator-based reference medians
on AMD. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.130 (0.100–0.200) | 0.150 (0.121–0.200) |
| 16 / 1 | 0.111 (0.110–0.120) | 0.120 (0.110–0.121) |
| 16 / 2 | 0.101 (0.091–0.121) | 0.120 (0.120–0.140) |
| 1025 / 0 | 26.480 (26.440–26.721) | 13.711 (13.169–14.432) |
| 1025 / 1 | 25.509 (25.438–28.102) | 10.166 (10.135–10.295) |
| 1025 / 2 | 23.235 (22.775–23.696) | 10.716 (10.506–10.946) |
| 16385 / 0 | 653.166 (650.271–656.451) | 265.982 (259.842–270.288) |
| 16385 / 1 | 624.313 (623.261–625.104) | 174.443 (173.172–176.487) |
| 16385 / 2 | 551.372 (549.149–554.407) | 183.116 (174.053–190.067) |

## D94

[Radix heap](radix_heap.md) has a partial comparison with
Boost.Heap [d_ary_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp)
at gitlink `a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1`
(BSL 1.0), arity four and minimum-first pairs. Seed 9401,
n = 0, 16, 1025, 16385. Push x, 2 raised to ((x >> 2) mod 64)
plus (x mod 2), or x mod 8 as unsigned priorities with zero
Int payloads. Time a complete drain, emitting high and low
32-bit halves of each priority. Reserve 2n output words. The
reference accepts arbitrary later insertions. Native tests
check the stricter lower bound and per-pop redistribution work.

At n = 16,385 the native drain had lower AMD medians in all
three cases. The eight-priority case and the concentrated
power-of-two inputs incurred less time than the uniform
32-bit keys. The timings predate the stored bucket minima.
These traces use no insertions during draining.
The monotone contract excludes arbitrary priority decreases.
Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.030 (0.030–0.040) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.030 (0.030–0.041) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.040 (0.030–0.040) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.370 (0.320–0.441) | 0.090 (0.050–0.170) |
| 16 / 1 | 0.380 (0.301–0.501) | 0.070 (0.060–0.080) |
| 16 / 2 | 0.170 (0.130–0.231) | 0.090 (0.070–0.111) |
| 1025 / 0 | 19.118 (18.899–24.607) | 24.187 (21.963–25.589) |
| 1025 / 1 | 5.648 (5.508–5.759) | 35.774 (35.063–36.616) |
| 1025 / 2 | 3.626 (3.605–3.776) | 29.154 (28.172–31.257) |
| 16385 / 0 | 347.605 (345.292–351.872) | 837.434 (833.859–853.859) |
| 16385 / 1 | 61.894 (60.752–64.046) | 937.645 (932.527–941.691) |
| 16385 / 2 | 54.422 (53.000–58.989) | 733.878 (732.295–736.141) |

## D95

[Stable heap](stable_meld_heap.md) compares Boost.Heap
[pairing_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/pairing_heap.hpp)
at D94's gitlink. Use minimum-first pairs (priority,i).
Explicit insertion tags implement receiver-first ties for
this single merge. A standalone Boost stability flag is
insufficient to define an order across two owners.

Seed 9501, n = 0, 16, 1025, 16385. Push the first floor(n/2)
items into the receiver, then the rest into the donor. Priority
is xᵢ mod 17 in cases 0 and 1, constant one in case 2. Time
only meld in case 0 and meld plus drain in the other cases.
Check donor emptiness. Emit every priority and insertion ID
in drain order with 2n words reserved. Very short meld samples
include substantial clock overhead.

At n = 16,385 the tagged drain including meld had a lower
native AMD median on the 17-priority case and a higher one
on all ties. The isolated merge is tens of nanoseconds in
these samples and sensitive to clock overhead. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.040 (0.030–0.040) | 0.020 (0.010–0.031) |
| 16 / 1 | 0.281 (0.251–0.311) | 0.291 (0.220–0.400) |
| 16 / 2 | 0.201 (0.190–0.211) | 0.171 (0.170–0.260) |
| 1025 / 0 | 0.030 (0.020–0.031) | 0.020 (0.010–0.020) |
| 1025 / 1 | 91.328 (89.124–92.960) | 106.641 (102.304–113.502) |
| 1025 / 2 | 16.595 (16.485–18.318) | 14.862 (14.802–17.226) |
| 16385 / 0 | 0.060 (0.060–0.071) | 0.020 (0.020–0.030) |
| 16385 / 1 | 2068.922 (2063.714–2083.585) | 2225.009 (2161.673–2283.767) |
| 16385 / 2 | 904.375 (896.753–908.771) | 250.028 (247.724–254.594) |

## D96

[Bucket queue](bucket_queue.md) compares D94's four-way
Boost heap with signed (priority, insertion ID) pairs to
resolve ties. The reference does not constrain the priority
universe. Seed 9601, n = 0, 16, 1025, 16385. Use limit 4097
and keys x mod 4097, 4096(x mod 2), or constant 4096. Prepare
all entries first. Time one drain including writing all pairs
to 2n reserved words. The native operation releases empty rows.

At n = 16,385 the native drain had lower AMD medians on all
three fixtures. Fewer occupied rows meant fewer transitions
to empty and fewer row releases. Initializing a universe of
4,097 rows is outside this timing. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.882 (0.871–0.892) | 0.010 (0.010–0.020) |
| 0 / 1 | 0.881 (0.871–0.931) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.882 (0.871–0.931) | 0.020 (0.010–0.020) |
| 16 / 0 | 1.192 (1.161–1.231) | 0.091 (0.070–0.140) |
| 16 / 1 | 1.051 (1.041–1.072) | 0.171 (0.140–0.231) |
| 16 / 2 | 1.042 (1.031–1.101) | 0.180 (0.160–0.200) |
| 1025 / 0 | 19.108 (18.768–21.402) | 25.609 (23.095–27.101) |
| 1025 / 1 | 10.406 (10.366–11.177) | 18.898 (18.477–20.161) |
| 1025 / 2 | 10.235 (10.185–229.286) | 17.316 (17.206–17.396) |
| 16385 / 0 | 222.495 (209.646–233.623) | 932.978 (931.256–935.762) |
| 16385 / 1 | 137.027 (136.867–138.439) | 543.250 (541.828–546.275) |
| 16385 / 2 | 136.766 (136.646–138.780) | 458.973 (458.572–460.555) |

### Wave 24 verification

The D93–D96 build input digest was
`6d0eb186efff78a4d687d5795faa45f8b10d346a5412c7d37674a7776b01485d`.
AMD passed 191 clean offline tasks with 830 passes, zero
failures and zero skips in 188 TestSuite runners. The four
additions contributed 17 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending.

## D97

[Euler tour LCA](euler_lca.md) uses the D65 native protocol with
n = 0, 16, 257, 4099 and seed 9701. For D97–D100 use a path,
a star and a binary tree respectively with root zero. Vertex
i > 0 has parent i−1, 0 or floor((i−1)/2). Use x mod 101
minus 50 for initial values. For j from 0 to 127 take x at
j mod n and form (x mod n, (x >> 16) mod n). Use no pairs
when n is zero. Reserve 1024 output integers. Exclude index
construction in each case. Boost comparisons deferred for
these four operations.

Time the LCA calls with output writes. Walk the larger ID up
to meet the smaller, switching sides as needed, to check each
answer outside timing. Emit the tour length last.

The 4099-vertex queries take place after storing 8197 tour
positions and the sparse table. No preprocessing cost is in
the measured interval. Three runs each at O0, O3 and O3 with
AddressSanitizer and assertions passed the revised constructor
on AMD. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.021) |
| 0 / 2 | 0.020 (0.020–0.020) |
| 16 / 0 | 0.380 (0.380–0.391) |
| 16 / 1 | 0.380 (0.380–0.400) |
| 16 / 2 | 0.381 (0.371–0.400) |
| 257 / 0 | 0.421 (0.420–0.441) |
| 257 / 1 | 0.421 (0.401–0.431) |
| 257 / 2 | 0.421 (0.411–0.441) |
| 4099 / 0 | 1.002 (0.922–1.142) |
| 4099 / 1 | 0.832 (0.772–0.891) |
| 4099 / 2 | 0.842 (0.751–0.901) |

## D98

[Rerooted sums](rerooted_sums.md) use D97's native cases with seed
9801. Time the 128 subtree queries, rerooting at the second
endpoint and emitting each exact sum. Check the original
subtree sums aggregated in descending ID order. Climb parents
one by one to find the excluded child when applicable. Append
the vertex count after timing.

At n = 4099 all three AMD batches took around two microseconds
for the 128 preselected pairs. Many pairs avoid chain climbing.
This workload does not bound the cost of crossing many light
edges. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.020–0.021) |
| 0 / 1 | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.010–0.020) |
| 16 / 0 | 1.692 (1.482–1.773) |
| 16 / 1 | 1.412 (1.302–1.452) |
| 16 / 2 | 1.483 (1.342–1.553) |
| 257 / 0 | 1.943 (1.863–1.983) |
| 257 / 1 | 1.643 (1.562–1.703) |
| 257 / 2 | 1.673 (1.602–1.712) |
| 4099 / 0 | 2.093 (1.983–2.153) |
| 4099 / 1 | 1.793 (1.672–1.813) |
| 4099 / 2 | 1.782 (1.722–1.923) |

## D99

[Lazy path sums](lazy_path_sums.md) use D97's native cases with seed
9901. For pair j add j−64 to the path, query its sum and
emit it. After timing, move the larger endpoint up one edge
at a time in a flat model and update the meeting vertex
once. Verify every sum and every final value. Emit the
vertex count last.

The 4099-vertex AMD batch had its highest median on the binary
tree. Paths crossing more heavy chains trigger more separate
segment operations. These data combine edits and queries and
do not isolate the cost of lazy propagation. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.021) |
| 0 / 2 | 0.020 (0.010–0.020) |
| 16 / 0 | 27.031 (25.889–29.515) |
| 16 / 1 | 54.773 (48.082–61.914) |
| 16 / 2 | 54.052 (48.313–60.711) |
| 257 / 0 | 66.801 (65.458–74.683) |
| 257 / 1 | 122.855 (121.333–123.447) |
| 257 / 2 | 242.296 (233.623–252.962) |
| 4099 / 0 | 108.264 (106.941–109.606) |
| 4099 / 1 | 172.220 (171.659–173.862) |
| 4099 / 2 | 564.311 (528.838–588.728) |

## D100

[Virtual forest](virtual_tree.md) uses D97's native cases with seed
10001. Concatenate all endpoint pairs as the marks. Measure
one closure and compression, retaining the returned Lists.
Outside timing propagate marks to their original ancestors,
count occupied children and verify the retained set. Climb
parents to verify each compressed edge. Emit triples of
vertex ID, output parent index and original path length.

Each nonempty case uses 256 input IDs before deduplication.
The traversal shapes admit different numbers of repeated marks
and inserted ancestors. Sorting and allocating the returned
Lists are included. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.021 (0.020–0.030) |
| 0 / 1 | 0.020 (0.020–0.030) |
| 0 / 2 | 0.020 (0.020–0.030) |
| 16 / 0 | 2.483 (2.374–2.634) |
| 16 / 1 | 2.504 (2.394–2.614) |
| 16 / 2 | 2.464 (2.313–2.755) |
| 257 / 0 | 5.048 (4.957–7.011) |
| 257 / 1 | 5.579 (5.308–5.728) |
| 257 / 2 | 5.618 (5.488–5.698) |
| 4099 / 0 | 9.554 (8.493–11.006) |
| 4099 / 1 | 8.182 (7.972–11.307) |
| 4099 / 2 | 8.593 (8.332–9.424) |

### Wave 25 verification

The D97–D100 build input digest was
`74651855100d7f23ea79e496f659deaf610e5d572447ebf46a10a3d18959d100`.
AMD passed 195 clean offline tasks with 843 passes, zero
failures and zero skips in 192 TestSuite runners. The four
additions contributed 13 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending. AddressSanitizer passed 25 cases in six runners on AMD.

## D101

[Signed diameter](weighted_diameter.md) has a partial comparison with
Boost.Graph [eccentricity](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/eccentricity.hpp)
over an undirected [adjacency list](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/adjacency_list.hpp).
Rechecked HEAD and the graph gitlink for wave 26. Use the
D97 path, star and binary tree with n = 0, 16, 129, 513,
seed 10101 and x mod 101 minus 50 for nonroot edge weights.
Root weight zero. Time both from parent and weight arrays,
including validation in Mojo and graph creation in the
reference. Walk from each source in the adapter to supply
unique signed path totals to eccentricity. Its reduction
starts at zero. Inspect sources and equal-score destinations
in ID order to select the same endpoint pair. Emit the two
IDs and weight, or nothing on empty. Reserve three integers.
The adapter performs quadratic work on these connected trees.
Boost does not provide the signed tree recurrence here.

At 513 vertices all signed path weights and canonical endpoint
pairs matched. The reference forms all distance rows while the
tree algorithm needs one reverse traversal after validation.
The difference in work dominates these AMD batches. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.020–0.020) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.020–0.021) | 0.020 (0.020–0.020) |
| 16 / 0 | 0.581 (0.570–0.681) | 1.112 (1.091–1.121) |
| 16 / 1 | 0.491 (0.480–0.500) | 0.620 (0.601–0.651) |
| 16 / 2 | 0.601 (0.591–0.641) | 0.781 (0.761–0.802) |
| 129 / 0 | 3.405 (3.385–3.426) | 54.292 (53.882–56.665) |
| 129 / 1 | 1.823 (1.822–1.853) | 31.217 (31.187–31.377) |
| 129 / 2 | 3.425 (3.385–3.435) | 37.337 (36.976–37.777) |
| 513 / 0 | 13.401 (13.290–15.534) | 767.248 (764.304–769.401) |
| 513 / 1 | 6.299 (6.209–6.840) | 518.433 (515.679–519.404) |
| 513 / 2 | 13.170 (13.140–13.230) | 584.542 (578.744–592.845) |

## D102

[Forest centroids](forest_centroids.md) compare all centroid IDs
against Boost.Graph [connected components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/connected_components.hpp).
Use n = 0, 16, 65, 257 and seed 10201. Take the D97 topologies,
cutting edges to positive multiples of 19 in the binary tree.
The generated random words are unused. Time from parents to
output, reserving n+1 integers. Construct an undirected graph,
label components and rebuild without incident edges at each
trial cut. Relabel and count the largest surviving piece of
the original component, ignoring the removed vertex. This
quadratic adapter includes graph construction and uses no
native subtree sizes.

The 257-vertex comparison includes all trial removals and
repeated graph builds externally. The native scan visits the
original forest once to compute sizes and uses a linear pass
for the output. These timings compare those procedures only.
Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.020–0.030) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.020 (0.020–0.031) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.020 (0.020–0.030) | 0.020 (0.010–0.021) |
| 16 / 0 | 0.520 (0.511–0.651) | 10.906 (10.786–11.517) |
| 16 / 1 | 0.430 (0.421–0.431) | 8.373 (8.312–8.433) |
| 16 / 2 | 0.531 (0.531–0.551) | 9.835 (9.675–12.629) |
| 65 / 0 | 1.573 (1.562–1.573) | 214.434 (210.788–242.145) |
| 65 / 1 | 0.952 (0.942–0.992) | 198.660 (194.844–207.623) |
| 65 / 2 | 1.593 (1.592–1.713) | 267.203 (264.168–283.328) |
| 257 / 0 | 5.919 (5.889–5.949) | 3310.777 (3303.626–3322.425) |
| 257 / 1 | 3.015 (2.994–3.054) | 2938.104 (2900.758–3015.893) |
| 257 / 2 | 5.749 (5.698–5.809) | 3589.548 (3566.583–3597.520) |

## D103

[Nearest marked vertices](centroid_marks.md) compare with
Boost.Graph [breadth-first search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/breadth_first_search.hpp)
using D97 topologies, sizes and pairs with seed 10301. Start
unmarked. Time 128 operations after preprocessing, zero on
empty. Toggle the first endpoint then query from the second.
Emit the new mark bit, nearest ID and distance or two −1
sentinels. Reserve 384 outputs. The adapter runs BFS from
each query then scans marked IDs in order. Exclude graph
construction, centroid decomposition and fixture generation.
The reference has no persistent distance index.

At 4099 vertices the cached index had lower AMD medians in
all three toggle and query streams. Construction and retained
storage matter for short workloads and are excluded here.
Intel results remain pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.020–0.020) | 0.010 (0.010–0.020) |
| 0 / 1 | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.020–0.020) | 0.020 (0.010–0.021) |
| 16 / 0 | 5.428 (4.988–6.981) | 12.119 (11.878–12.409) |
| 16 / 1 | 3.405 (3.305–3.555) | 10.817 (10.536–11.197) |
| 16 / 2 | 5.278 (4.447–6.069) | 11.237 (10.997–11.417) |
| 257 / 0 | 24.086 (23.095–25.819) | 141.824 (140.462–144.819) |
| 257 / 1 | 5.969 (5.819–6.330) | 123.486 (121.703–301.374) |
| 257 / 2 | 23.185 (22.304–24.377) | 125.139 (124.257–127.433) |
| 4099 / 0 | 41.863 (38.719–44.818) | 1959.147 (1942.622–1974.290) |
| 4099 / 1 | 7.081 (6.740–7.341) | 1857.153 (1849.221–1865.456) |
| 4099 / 2 | 40.431 (39.480–41.352) | 1993.629 (1990.775–1998.025) |

## D104

[Independent set](forest_independent_set.md) uses the D65 native protocol
with D97 shapes, weights, n = 0, 16, 4099, 65537 and seed
10401. Time one solve with validation and witness construction.
Outside timing verify order, independence and objective. For
a separate check eliminate leaves in decreasing ID order.
A leaf with positive residual weight x contributes x unless
the parent is taken. Add x to a constant and subtract x from
the parent's residual weight to preserve this choice. Ignore
nonpositive leaves. Verify the constant after the final root
and emit the weight and number of vertices chosen. No matching
Boost solve was identified.

AMD covers the full solve. The chain and star differ in
stack depth and fan-out. Timings include the selected ID
list, whose size varies with the weights. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.020–0.030) |
| 0 / 1 | 0.020 (0.020–0.030) |
| 0 / 2 | 0.020 (0.020–0.031) |
| 16 / 0 | 0.741 (0.721–0.921) |
| 16 / 1 | 0.611 (0.591–0.641) |
| 16 / 2 | 0.721 (0.701–0.761) |
| 4099 / 0 | 105.629 (103.556–110.326) |
| 4099 / 1 | 49.314 (47.762–51.418) |
| 4099 / 2 | 106.581 (105.329–107.723) |
| 65537 / 0 | 2299.902 (2292.840–2308.124) |
| 65537 / 1 | 876.133 (871.275–889.352) |
| 65537 / 2 | 2138.138 (2126.830–2159.930) |

### Wave 26 verification

The D101–D104 build input digest was
`820f6fc2ce23370be83c6502643897eb25f3b13264c0c2b482408928f7bba768`.
AMD passed 199 clean offline tasks with 856 passes, zero
failures and zero skips in 196 TestSuite runners. The four
additions contributed 13 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending.

## D105

[Filtered CSR traversal](filtered_graph.md) compares Boost.Graph
[filtered_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/filtered_graph.hpp)
with an immutable mask predicate over an adjacency list carrying
original CSR positions. Rechecked HEAD for wave 27, same graph
gitlink as D101. Use seed 10501 and n = 0, 16, 1025, 16385 arcs.
Set V = floor(n/8)+1. Edge i goes from floor(i/8) to xᵢ mod V.
Reject all, retain odd xᵢ, or retain all. Prepare the graph and
mask before timing. Include view creation, visiting all vertex
rows and writing accepted (edge ID, destination) pairs into
2n reserved words. Neither implementation materializes the
filtered result in the timed region.

At 16385 arcs the AMD medians favor Boost for reject-all and
the mixed mask, and Kiln for retain-all. The distinction between
candidate and output sizes matters here. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.020–0.020) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.020 (0.020–0.030) | 0.020 (0.020–0.021) |
| 16 / 1 | 0.040 (0.020–0.051) | 0.030 (0.020–0.050) |
| 16 / 2 | 0.040 (0.030–0.041) | 0.030 (0.020–0.030) |
| 1025 / 0 | 0.491 (0.490–0.501) | 0.431 (0.420–0.440) |
| 1025 / 1 | 0.982 (0.912–1.703) | 0.881 (0.801–1.112) |
| 1025 / 2 | 1.212 (1.201–1.242) | 0.831 (0.821–0.841) |
| 16385 / 0 | 7.621 (7.611–7.622) | 7.271 (7.151–7.411) |
| 16385 / 1 | 36.676 (36.295–38.838) | 35.724 (34.252–36.355) |
| 16385 / 2 | 19.089 (19.049–19.129) | 24.277 (23.996–25.268) |

## D106

[Grid BFS](grid_graph.md) uses Boost.Graph
[grid_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/grid_graph.hpp)
and [breadth-first search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/breadth_first_search.hpp)
with a tree-edge distance recorder. Use n = 3, 7, 33, 129 rows,
n+2 columns, seed 10601. Wrap neither axis, rows only, then both.
Before timing, construct both implicit grids and choose source
x₀ mod (n·(n+2)) in row-major order. Include traversal and
distance allocation. Emit every distance in row-major order
after timing. Mojo also produces order and parent arrays.
Degenerate dimensions are checked separately in native tests.

The three 129-row AMD BFS medians were lower in Kiln.
Neighbor indexing and result storage differ between the
implementations. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 3 / 0 | 0.311 (0.291–0.331) | 0.460 (0.431–0.481) |
| 3 / 1 | 0.331 (0.320–0.371) | 0.531 (0.500–0.560) |
| 3 / 2 | 0.341 (0.330–0.351) | 0.571 (0.561–0.611) |
| 7 / 0 | 1.092 (1.062–1.132) | 1.983 (1.943–2.013) |
| 7 / 1 | 1.112 (1.091–1.192) | 2.123 (2.093–2.213) |
| 7 / 2 | 1.131 (1.102–1.141) | 2.284 (2.213–2.464) |
| 33 / 0 | 9.434 (9.173–9.745) | 38.909 (38.438–39.179) |
| 33 / 1 | 9.394 (9.294–9.644) | 38.919 (38.598–41.222) |
| 33 / 2 | 9.344 (9.324–21.552) | 39.209 (39.159–39.270) |
| 129 / 0 | 134.013 (133.171–357.380) | 588.057 (585.534–607.977) |
| 129 / 1 | 133.862 (133.000–158.088) | 578.894 (577.292–581.318) |
| 129 / 2 | 132.930 (132.760–133.392) | 579.494 (578.163–581.097) |

## D107

[DIMACS reader](read_dimacs.md) compares Boost.Graph
[read_dimacs_max_flow](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/read_dimacs.hpp).
Use seed 10701 and n = 1, 16, 257, 4097 arcs. Use 67 vertices,
zero-based terminals 0 and 66. First arc goes from 0 to 66.
For the remaining arcs use source floor(67i/n) and destination
xᵢ mod 67 or the source itself. The last case repeats the first
endpoint pair throughout. Capacities are 1+(xᵢ mod 1000000).
Prepare canonical text and the input stream before timing.
Time reading, including populating a new graph in the reference.
Emit vertex count, terminal IDs and every original arc triple
after timing, reserving 3n+3 integers. Positive capacities
distinguish originals from added zero-capacity reverse edges.
Source-major generation preserves the original order under
reference traversal. Only common well-formed instances enter
the comparison. The reference requires positive arc counts and
incident terminal arcs. Kiln's bounds and line errors have
separate native tests.

The three 4097-arc AMD medians were lower for the record
reader. The reference additionally constructs residual
graph storage. These timings cannot isolate token parsing.
Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.080 (0.080–0.090) | 0.491 (0.481–0.511) |
| 1 / 1 | 0.080 (0.080–0.100) | 0.491 (0.481–0.501) |
| 1 / 2 | 0.080 (0.070–0.090) | 0.501 (0.480–0.501) |
| 16 / 0 | 0.510 (0.491–0.541) | 2.854 (2.593–6.119) |
| 16 / 1 | 0.511 (0.491–0.521) | 2.374 (2.333–2.483) |
| 16 / 2 | 0.501 (0.470–0.902) | 2.023 (1.943–2.184) |
| 257 / 0 | 6.260 (6.109–59.440) | 30.616 (30.205–31.387) |
| 257 / 1 | 5.879 (5.809–8.112) | 26.370 (26.170–27.131) |
| 257 / 2 | 5.719 (5.619–5.899) | 23.235 (23.125–23.275) |
| 4097 / 0 | 98.639 (94.893–100.432) | 397.310 (384.551–405.943) |
| 4097 / 1 | 91.378 (89.405–95.704) | 375.847 (371.791–377.069) |
| 4097 / 2 | 86.961 (86.530–87.402) | 371.170 (369.328–372.903) |

## D108

[DIMACS writer](write_dimacs.md) compares Boost.Graph
[write_dimacs_max_flow](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/write_dimacs.hpp)
under BSL 1.0, using D107 endpoints with seed 10801, n = 0, 16,
257, 4097 and capacities xᵢ mod 1000000. Construct both inputs
before timing. Include the reference stream write and extraction
of an owned string. Its fixed leading generator comment is
removed only after timing. Emit every remaining byte with
64+20n words reserved. Source-major input avoids reordering
the graph for comparison. Native round trips separately test
arbitrary original record order.

The three 4097-arc AMD medians were lower for Kiln.
The stream implementation pays for an additional header
and extraction. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.061 (0.060–0.071) | 0.160 (0.160–0.191) |
| 0 / 1 | 0.060 (0.060–0.070) | 0.160 (0.160–0.171) |
| 0 / 2 | 0.060 (0.060–0.070) | 0.161 (0.160–0.171) |
| 16 / 0 | 0.561 (0.541–0.581) | 1.011 (0.992–1.032) |
| 16 / 1 | 0.561 (0.551–0.591) | 1.001 (0.991–1.031) |
| 16 / 2 | 0.561 (0.540–0.591) | 0.971 (0.941–1.021) |
| 257 / 0 | 9.985 (9.895–10.106) | 13.761 (13.691–13.851) |
| 257 / 1 | 9.765 (9.734–9.865) | 13.460 (13.420–13.521) |
| 257 / 2 | 9.735 (9.504–9.825) | 12.989 (12.819–13.120) |
| 4097 / 0 | 156.346 (154.474–239.091) | 223.127 (220.783–226.191) |
| 4097 / 1 | 153.392 (151.599–155.615) | 217.899 (217.398–219.401) |
| 4097 / 2 | 150.137 (149.185–156.927) | 211.249 (208.716–214.013) |

### Wave 27 verification

The D105–D108 build input digest was
`3d559abfdd7ab94535ef26e7f5394dd5a51ff69abd87d6d4d3b4c05e87c3b19f`.
AMD passed 203 clean offline tasks with 869 passes, zero
failures and zero skips in 200 TestSuite runners. The four
additions contributed 13 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending.

## D109

[Zero-one breadth-first search](zero_one_bfs.md) use the distance overlap with
Boost.Graph [Dijkstra](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp).
With seed 10901 and n = 1, 16, 257, 4097 generate a chain
from zero with weight x[i] mod 2. Case one also adds
i → x[i] mod n with weight (x[i] >> 10) mod 2 and
a zero arc to the cyclic predecessor. Case two omits the
chain edge from floor(n/2). Time adjacency construction from
triples, solve and emission of all distances
(−1 when unreachable). Boost computes all distances.
Witness selection and parent chains are checked separately in Mojo.

The three AMD medians at 4097 vertices were lower for
the binary-weight deque solve. Timings include graph
conversion on each side. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.100 (0.090–0.110) | 0.060 (0.050–0.080) |
| 1 / 1 | 0.110 (0.100–0.130) | 0.091 (0.080–0.120) |
| 1 / 2 | 0.090 (0.090–0.110) | 0.060 (0.060–0.071) |
| 16 / 0 | 0.201 (0.200–0.230) | 0.281 (0.270–0.290) |
| 16 / 1 | 0.300 (0.270–0.401) | 1.322 (1.262–1.573) |
| 16 / 2 | 0.180 (0.170–0.190) | 0.251 (0.250–0.291) |
| 257 / 0 | 2.013 (1.742–2.043) | 5.368 (5.198–5.528) |
| 257 / 1 | 3.225 (3.035–3.455) | 15.053 (14.632–17.547) |
| 257 / 2 | 1.322 (1.272–1.433) | 5.067 (4.857–5.428) |
| 4097 / 0 | 38.308 (37.757–97.237) | 83.546 (82.014–85.840) |
| 4097 / 1 | 72.399 (70.546–73.261) | 277.138 (273.292–290.469) |
| 4097 / 2 | 23.455 (23.164–23.716) | 72.379 (71.618–74.673) |

## D110

[Circular Dial search](dial_paths.md) use the distance overlap with
Boost.Graph [Dijkstra](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp).
With seed 11001 and n = 1, 16, 257, 4097 generate a chain
from zero with weight x[i] mod 16. Case one also adds
i → x[i] mod n with weight (x[i] >> 10) mod 16 and
a zero arc to the cyclic predecessor. Case two omits the
chain edge from floor(n/2). Time adjacency construction from
triples, solve and emission of all distances
(−1 when unreachable). Boost computes all distances. Dial uses bound 15.
Witness selection and parent chains are checked separately in Mojo.

The 4097-vertex AMD medians favored Boost on the two chain
cases and Dial on the graph with chords and zero cycles.
The wheel has per-bucket allocation and occupancy costs.
Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.170 (0.160–0.180) | 0.060 (0.060–0.080) |
| 1 / 1 | 0.201 (0.190–0.220) | 0.100 (0.090–0.110) |
| 1 / 2 | 0.170 (0.160–0.180) | 0.060 (0.060–0.061) |
| 16 / 0 | 0.801 (0.781–0.822) | 0.281 (0.270–0.320) |
| 16 / 1 | 1.151 (0.831–1.221) | 1.332 (1.222–1.443) |
| 16 / 2 | 0.551 (0.511–0.571) | 0.251 (0.250–0.271) |
| 257 / 0 | 10.586 (10.516–10.606) | 5.378 (5.138–5.478) |
| 257 / 1 | 8.844 (8.473–10.967) | 16.405 (16.014–16.645) |
| 257 / 2 | 5.869 (5.829–5.939) | 5.058 (4.857–5.237) |
| 4097 / 0 | 166.231 (164.589–171.969) | 79.440 (78.318–80.001) |
| 4097 / 1 | 146.551 (142.345–149.586) | 346.713 (335.386–364.099) |
| 4097 / 2 | 90.596 (90.287–92.500) | 73.721 (71.568–75.254) |

## D111

[Bidirectional shortest paths](bidirectional_dijkstra.md) use the distance overlap with
Boost.Graph [Dijkstra](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp).
With seed 11101 and n = 1, 16, 257, 4097 generate a chain
from zero with weight x[i] mod 101. Case one also adds
i → x[i] mod n with weight (x[i] >> 10) mod 101 and
a zero arc to the cyclic predecessor. Case two omits the
chain edge from floor(n/2). Time adjacency construction from
triples, solve and emission of the distance to n−1
(−1 when unreachable). Boost computes all distances. Native search includes stitching.
Witness selection and parent chains are checked separately in Mojo.

At 4097 vertices the AMD medians favored Boost for the
chains and Kiln for the case with a zero return directly
to the target. Building a transpose and producing one path
differ from filling the entire distance map. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.020 (0.020–0.031) | 0.060 (0.050–0.070) |
| 1 / 1 | 0.030 (0.020–0.030) | 0.091 (0.090–0.120) |
| 1 / 2 | 0.030 (0.020–0.030) | 0.060 (0.060–0.061) |
| 16 / 0 | 1.052 (1.051–1.101) | 0.260 (0.251–0.300) |
| 16 / 1 | 0.972 (0.891–1.001) | 1.342 (1.252–1.492) |
| 16 / 2 | 0.811 (0.771–0.861) | 0.230 (0.230–0.241) |
| 257 / 0 | 11.727 (11.648–11.848) | 5.057 (4.888–5.328) |
| 257 / 1 | 8.012 (7.932–9.023) | 16.225 (15.674–16.935) |
| 257 / 2 | 10.796 (10.626–11.037) | 4.848 (4.717–5.047) |
| 4097 / 0 | 184.188 (182.375–193.642) | 78.368 (77.658–82.154) |
| 4097 / 1 | 122.696 (120.141–127.192) | 346.754 (341.986–352.282) |
| 4097 / 2 | 172.490 (168.665–174.283) | 70.306 (69.485–72.490) |

## D112

[Loopless paths by increasing weight](loopless_paths.md) use the distance overlap with
Boost.Graph [Dijkstra](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp).
With seed 11201 and n = 1, 16, 257, 4097 generate a chain
from zero with weight x[i] mod 101. Case one also adds
i → x[i] mod n with weight (x[i] >> 10) mod 101 and
a zero arc to the cyclic predecessor. Case two omits the
chain edge from floor(n/2). Time adjacency construction from
triples, solve and emission of the distance to n−1
(−1 when unreachable). Boost computes all distances. Only the first path is compared.
Witness selection and further enumeration are checked separately in Mojo.

The 4097-vertex AMD medians for the first path favored
Boost on the chain and Kiln on the other two cases.
These measurements exclude the growth of the candidate
queue when requesting more paths. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.180 (0.160–0.201) | 0.060 (0.050–0.070) |
| 1 / 1 | 0.200 (0.200–0.221) | 0.100 (0.090–0.101) |
| 1 / 2 | 0.170 (0.170–0.201) | 0.060 (0.060–0.070) |
| 16 / 0 | 0.641 (0.631–0.671) | 0.280 (0.270–0.280) |
| 16 / 1 | 0.431 (0.370–0.490) | 1.422 (1.242–1.483) |
| 16 / 2 | 0.360 (0.350–0.370) | 0.251 (0.250–0.291) |
| 257 / 0 | 7.051 (7.041–7.081) | 5.097 (5.027–5.389) |
| 257 / 1 | 2.153 (1.983–2.293) | 16.385 (16.065–17.427) |
| 257 / 2 | 3.546 (3.545–3.566) | 4.757 (4.647–4.878) |
| 4097 / 0 | 107.282 (106.932–108.174) | 78.468 (77.467–82.875) |
| 4097 / 1 | 28.523 (27.412–29.815) | 355.817 (348.996–362.568) |
| 4097 / 2 | 54.181 (53.261–54.643) | 70.437 (69.575–73.401) |

### Wave 28 verification

The D109–D112 build input digest was
`d09f24bac83ceafef9181d958a417dd748429803f1cbd146e8866024e3a53411`.
AMD passed 207 clean offline tasks with 884 passes, zero
failures and zero skips in 204 TestSuite runners. The four
additions contributed 15 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending. AMD AddressSanitizer passed 19 cases across five runners including the shared bucket queue.

## D113

[Degree-oriented intersections](triangle_counts.md) use Boost.Graph
[clustering_coefficient](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/clustering_coefficient.hpp).
Rechecked Boost HEAD and the graph gitlink for wave 29.
Seed 11301, n = 1, 8, 47, 127. Use a path, star at 0, or
path plus distinct pairs with (x[u]+x[v]) mod 5 below two.
Prepare the graph outside timing. Time the solve and output
into n+4 reserved slots. All fixtures are connected.
Compare every vertex and the total with num_triangles_on_vertex
on an undirected adjacency matrix. The reference examines
neighbor pairs directly.

All three 127-vertex AMD medians were lower for forward
intersections. The matrix and adjacency lists differ in
memory and neighbor lookup. The chord case showed a wider
native timing range. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.050 (0.050–0.050) | 0.031 (0.030–0.040) |
| 1 / 1 | 0.050 (0.040–0.050) | 0.040 (0.030–0.040) |
| 1 / 2 | 0.050 (0.050–0.050) | 0.030 (0.030–0.040) |
| 8 / 0 | 0.170 (0.170–0.171) | 0.190 (0.190–0.201) |
| 8 / 1 | 0.160 (0.160–0.161) | 0.201 (0.200–0.211) |
| 8 / 2 | 0.401 (0.361–0.461) | 0.300 (0.261–0.370) |
| 47 / 0 | 0.792 (0.791–0.801) | 2.143 (2.133–4.837) |
| 47 / 1 | 0.781 (0.771–0.782) | 3.195 (3.175–3.265) |
| 47 / 2 | 5.679 (4.957–7.561) | 24.256 (23.446–26.820) |
| 127 / 0 | 2.053 (2.043–2.054) | 15.052 (15.002–17.346) |
| 127 / 1 | 1.983 (1.973–2.003) | 22.975 (22.965–23.095) |
| 127 / 2 | 59.379 (43.696–253.663) | 362.156 (353.303–372.292) |

## D114

[Clustering ratios](clustering_coefficients.md) use Boost.Graph
[clustering_coefficient](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/clustering_coefficient.hpp).
Seed 11401, n = 1, 8, 47, 127. Use a path, star at 0, or
path plus distinct pairs with (x[u]+x[v]) mod 5 below two.
Prepare the graph outside timing. Time the solve and output
into n+4 reserved slots. All fixtures are connected.
Use clustering_coefficient on a matrix. Recover closed pairs
by multiplying by num_paths_through_vertex and rounding to
nearest. At most 7875 pairs per vertex keeps roundoff below
half a unit. Compare the bits of every local ratio and of
transitivity. The compensated mean has direct native checks.

At 127 vertices all three AMD medians were lower for
Kiln. These workloads include the differing representations
described for D113. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.060 (0.060–0.060) | 0.060 (0.050–0.061) |
| 1 / 1 | 0.060 (0.060–0.070) | 0.060 (0.050–0.060) |
| 1 / 2 | 0.060 (0.060–0.070) | 0.060 (0.050–0.060) |
| 8 / 0 | 0.210 (0.200–0.220) | 0.431 (0.430–0.441) |
| 8 / 1 | 0.210 (0.200–0.221) | 0.360 (0.350–0.361) |
| 8 / 2 | 0.380 (0.260–0.501) | 0.571 (0.531–0.681) |
| 47 / 0 | 0.971 (0.961–0.982) | 4.848 (4.718–9.604) |
| 47 / 1 | 0.941 (0.931–0.942) | 4.146 (4.136–4.166) |
| 47 / 2 | 6.320 (4.707–8.403) | 29.074 (26.910–30.276) |
| 127 / 0 | 2.514 (2.493–2.524) | 29.975 (29.805–30.086) |
| 127 / 1 | 2.473 (2.463–2.944) | 22.324 (22.294–22.344) |
| 127 / 2 | 57.877 (37.637–72.320) | 357.871 (352.923–374.365) |

## D115

[Eccentricity](eccentricities.md) use Boost.Graph
[eccentricity](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/eccentricity.hpp).
Seed 11501, n = 1, 8, 47, 127. Use a path, star at 0, or
path plus distinct pairs with (x[u]+x[v]) mod 5 below two.
Prepare the graph outside timing. Time the solve and output
into n+4 reserved slots. All fixtures are connected.
Use Boost.Graph [BFS](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/breadth_first_search.hpp)
on an adjacency list with a tree-edge distance map per source.
Compare eccentricity at each vertex, radius and diameter.
Native tests independently check centers and farthest IDs.

At 127 vertices all three AMD medians were lower for
Kiln. Both sides include one BFS per vertex and differ in
how they clear their work arrays. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.100 (0.090–0.100) | 0.050 (0.050–0.051) |
| 1 / 1 | 0.100 (0.090–0.101) | 0.050 (0.040–0.051) |
| 1 / 2 | 0.100 (0.090–0.101) | 0.050 (0.040–0.050) |
| 8 / 0 | 0.280 (0.270–0.281) | 0.461 (0.451–0.461) |
| 8 / 1 | 0.240 (0.240–0.250) | 0.441 (0.421–0.461) |
| 8 / 2 | 0.391 (0.331–0.481) | 0.601 (0.561–0.671) |
| 47 / 0 | 8.062 (8.022–8.232) | 10.876 (10.827–11.007) |
| 47 / 1 | 5.438 (5.338–5.679) | 9.104 (9.093–9.143) |
| 47 / 2 | 16.986 (15.524–18.117) | 33.581 (30.897–34.693) |
| 127 / 0 | 59.059 (58.869–59.160) | 70.707 (70.456–71.077) |
| 127 / 1 | 35.854 (35.634–35.994) | 56.205 (56.075–56.335) |
| 127 / 2 | 275.256 (268.295–391.681) | 510.490 (503.490–514.456) |

## D116

[Geodesic mean](mean_distance.md) use Boost.Graph
[geodesic_distance](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/geodesic_distance.hpp).
Seed 11601, n = 1, 8, 47, 127. Use a path, star at 0, or
path plus distinct pairs with (x[u]+x[v]) mod 5 below two.
Prepare the graph outside timing. Time the solve and output
into n+4 reserved slots. All fixtures are connected.
Use the D115 BFS maps. Recover row sums by rounding
mean_geodesic times n−1 for n>1. Each row sum is bounded by
126², so Float64 division and multiplication cannot change
the nearest integer. Halve the total and compare unordered
count, sum and Float64 mean bits (−1 for absent). Missing
pairs and asymmetric graphs have independent native tests.

At 127 vertices all three AMD medians were lower for
Kiln on these connected inputs. A disconnected graph
uses a different reachable-pair policy in the reference.
Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.090 (0.080–0.091) | 0.050 (0.050–0.060) |
| 1 / 1 | 0.090 (0.080–0.090) | 0.050 (0.050–0.051) |
| 1 / 2 | 0.090 (0.080–0.090) | 0.050 (0.050–0.051) |
| 8 / 0 | 0.220 (0.210–0.470) | 0.461 (0.460–0.471) |
| 8 / 1 | 0.180 (0.170–0.181) | 0.451 (0.441–0.471) |
| 8 / 2 | 0.281 (0.230–0.361) | 0.631 (0.571–0.651) |
| 47 / 0 | 7.962 (7.942–7.982) | 10.756 (10.726–10.797) |
| 47 / 1 | 5.578 (5.418–5.889) | 9.083 (9.033–9.274) |
| 47 / 2 | 15.944 (15.673–20.010) | 32.920 (31.908–33.941) |
| 127 / 0 | 61.032 (60.922–62.885) | 71.047 (70.526–107.112) |
| 127 / 1 | 37.757 (37.747–38.348) | 56.305 (56.144–57.897) |
| 127 / 2 | 300.073 (274.514–408.306) | 520.566 (503.440–622.369) |

### Wave 29 verification

The D113–D116 build input digest was
`70c6110642b265fe2550ad814f13138fdd29a440138b9847b207f34189d81146`.
AMD passed 211 clean offline tasks with 896 passes, zero
failures and zero skips in 208 TestSuite runners. The four
additions contributed 12 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending. AMD AddressSanitizer passed all 12 cases in the four new runners.

## D117

[Minimum cover](bipartite_cover.md) checks matching and cover size against
Boost.Graph [Edmonds matching](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/max_cardinality_matching.hpp).
Rechecked the same Boost HEAD and graph gitlink in wave 30.
Use seed 11701 and n = 1, 16, 257, 1025 on each side. Attach
left i to i, zero or both x[i] mod n and (x[i] >> 12) mod n.
Time construction from pairs and solve. Native includes both
Hopcroft–Karp and standalone supplied-pair conversion. Validate
every edge and equality of matching and cover sizes afterwards.
Boost gives the matching cardinality, also the required cover
size. Concrete cover IDs are checked independently in Mojo.

All three 1025-per-side AMD medians were lower for
the bipartite solver plus conversion. The reference
handles general matching. The timings do not isolate
conversion alone. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 1 / 0 | 0.251 (0.240–0.260) | 0.151 (0.140–0.170) |
| 1 / 1 | 0.250 (0.240–0.251) | 0.150 (0.141–0.161) |
| 1 / 2 | 0.260 (0.250–0.261) | 0.190 (0.190–0.191) |
| 16 / 0 | 0.481 (0.471–0.510) | 0.781 (0.681–1.473) |
| 16 / 1 | 0.631 (0.621–0.681) | 0.782 (0.761–0.791) |
| 16 / 2 | 1.212 (1.032–55.744) | 2.003 (1.893–2.164) |
| 257 / 0 | 3.295 (3.275–3.335) | 14.972 (14.713–15.153) |
| 257 / 1 | 6.760 (6.730–6.810) | 14.412 (14.181–14.933) |
| 257 / 2 | 14.582 (13.350–17.687) | 44.116 (42.263–48.814) |
| 1025 / 0 | 10.616 (10.496–10.806) | 69.815 (69.085–71.819) |
| 1025 / 1 | 25.268 (24.917–27.972) | 75.233 (73.581–77.517) |
| 1025 / 2 | 80.271 (76.866–86.521) | 287.173 (253.563–305.861) |

## D118

[Directed Euler trails](directed_euler_trail.md) use D65's native protocol with n = 0, 16,
4099, 65537 arcs and seed 11801. Prepare a path through n+1
vertices, a closed walk over x[i] mod 257 and loops alternating
between two vertices in a 257-vertex graph. The last case is
infeasible when n ≥ 2. Time construction and traversal from
pairs. Verify existence, original ID permutation and continuity
after timing. Emit vertex count and endpoints, or −1 on failure.
No matching Boost trail algorithm was identified.

The 65537-arc path needs a distinct row for nearly every
arc. The walk on 257 vertices reuses rows, and rejection
on the loop case explores only one component. Intel pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.040 (0.030–0.040) |
| 0 / 1 | 0.030 (0.030–0.040) |
| 0 / 2 | 0.040 (0.030–0.040) |
| 16 / 0 | 0.661 (0.651–0.771) |
| 16 / 1 | 0.941 (0.931–1.042) |
| 16 / 2 | 0.741 (0.731–0.771) |
| 4099 / 0 | 131.218 (128.954–354.385) |
| 4099 / 1 | 56.225 (55.394–69.716) |
| 4099 / 2 | 15.223 (14.902–15.633) |
| 65537 / 0 | 2508.046 (2499.112–2528.657) |
| 65537 / 1 | 672.655 (585.854–684.823) |
| 65537 / 2 | 223.227 (221.444–260.042) |

## D119

[Strong orientations](strong_orientation.md) use Boost.Graph
[strong_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/strong_components.hpp).
Use seed 11901, n = 2, 16, 257, 4097. List the path 0 through
n−1 first. Close the cycle in cases zero and one. In case one
append (i,x[i] mod (i+1)) in order. DFS follows the path and
first meets each added incidence at its higher endpoint. Thus
the input directions are the expected orientation. Time native
construction and bridge verification versus constructing the
directed graph and testing its SCC count. Emit success and
every oriented arc, checking bridge zero on native path failure.
SCC verifies this certificate. General infeasibility is checked
by deletion in native tests.

At 4097 vertices the AMD medians were lower for checking
the supplied direction with SCC than for native orientation
and bridge detection. The two tasks have different outputs
on failure. Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 2 / 0 | 0.391 (0.371–0.461) | 0.130 (0.120–0.150) |
| 2 / 1 | 0.481 (0.440–0.581) | 0.150 (0.140–0.180) |
| 2 / 2 | 0.311 (0.300–0.331) | 0.100 (0.100–0.111) |
| 16 / 0 | 1.533 (1.493–1.572) | 0.480 (0.471–0.481) |
| 16 / 1 | 2.413 (2.264–2.524) | 0.701 (0.691–0.711) |
| 16 / 2 | 1.442 (1.432–1.452) | 0.460 (0.450–0.471) |
| 257 / 0 | 19.639 (19.589–20.611) | 7.412 (7.401–7.492) |
| 257 / 1 | 32.199 (31.848–32.279) | 12.199 (12.038–12.358) |
| 257 / 2 | 19.499 (19.449–19.590) | 7.662 (7.642–7.742) |
| 4097 / 0 | 340.294 (331.821–358.451) | 135.073 (129.645–174.163) |
| 4097 / 1 | 549.830 (546.986–562.649) | 229.627 (197.097–251.290) |
| 4097 / 2 | 337.730 (334.104–340.684) | 118.198 (117.727–119.851) |

## D120

[Alternative spanning trees](second_spanning_tree.md) use Boost.Graph
[Kruskal](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/kruskal_min_spanning_tree.hpp).
Seed 12001, n = 2, 8, 33, 129. Use cyclic edges from i to its
successor with weight x[i] mod 101 minus 50, all unit weights,
then the first case with an extra edge per i to x[i] mod n
weighted (x[i] >> 10) mod 101 minus 50. Time construction and
solution from records. Boost reruns Kruskal after excluding
each of its original tree edges separately. Every distinct
tree lacks at least one such edge. Compare the two costs after
checking both native trees for acyclicity, size and sum. If
minimum trees differ, both second costs equal the first.

The 129-vertex AMD medians were lower for a single
path-maximum index in all cases. Repeating a full solve
per deleted edge multiplies work in the reference.
Intel pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 2 / 0 | 0.401 (0.381–0.431) | 0.211 (0.180–0.251) |
| 2 / 1 | 0.381 (0.380–0.401) | 0.190 (0.180–0.221) |
| 2 / 2 | 0.440 (0.411–0.541) | 0.390 (0.321–0.441) |
| 8 / 0 | 0.961 (0.911–1.062) | 2.604 (2.524–2.634) |
| 8 / 1 | 0.862 (0.861–0.881) | 2.344 (2.333–2.404) |
| 8 / 2 | 1.201 (1.142–1.332) | 4.657 (4.547–4.708) |
| 33 / 0 | 3.105 (3.035–3.215) | 63.436 (60.722–66.280) |
| 33 / 1 | 2.794 (2.764–2.825) | 58.228 (58.007–81.422) |
| 33 / 2 | 4.227 (4.006–4.367) | 150.047 (142.966–157.838) |
| 129 / 0 | 11.237 (11.086–11.428) | 1086.139 (1068.282–1104.948) |
| 129 / 1 | 10.626 (10.616–13.020) | 900.389 (887.920–912.808) |
| 129 / 2 | 18.278 (17.737–18.748) | 2462.066 (2402.596–2503.689) |

### Wave 30 verification

The D117–D120 build input digest was
`8ec281718e9de04856323ac7246162c38d0d81d59bfe9692e5edcbd0d1bf6057`.
AMD passed 215 clean offline tasks with 910 passes, zero
failures and zero skips in 212 TestSuite runners. The four
additions contributed 14 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending. AMD AddressSanitizer passed 24 cases across six runners including weighted graph algorithms and Prim. Separate package consumers also passed for bipartite matching, weighted graph algorithms and tree queries.

## D121

[Closest pair](closest_pair.md) uses Boost.Geometry
[distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/distance.hpp). Rechecked
Boost HEAD and the geometry gitlink in wave 31.
Seed 12101, n = 0, 2, 127, 1025. Use coordinates
(x mod 10007 − 5003, (x >> 15) mod 10009 − 5004),
the line (i,2i) or (x mod 8,(x >> 15) mod 8).
Prepare points outside timing. Time construction and pair
selection. The adapter tries every pair.
Round the square of the reference distance to nearest integer.
The squared distances here are below 2.1·10⁸, keeping Float64
roundoff well below half a unit. Compare both IDs and the
squared distance after timing, or −1 on absence. Extreme
coordinates use independent exact native checks.

At 1,025 points AMD medians were 95.505, 49.394 and
23.776 µs across the three cases. The exhaustive adapter
took over 1,400 µs in each. At two points its lower setup
cost won. These results compare different algorithms using
the same output contract. Intel is pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.010–0.020) | 0.010 (0.010–0.020) |
| 0 / 1 | 0.020 (0.020–0.020) | 0.010 (0.010–0.020) |
| 0 / 2 | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 2 / 0 | 0.080 (0.060–0.110) | 0.020 (0.020–0.030) |
| 2 / 1 | 0.060 (0.050–0.100) | 0.020 (0.020–0.030) |
| 2 / 2 | 0.070 (0.060–0.080) | 0.020 (0.020–0.030) |
| 127 / 0 | 5.939 (5.628–59.730) | 22.174 (22.134–22.223) |
| 127 / 1 | 4.236 (4.186–4.287) | 22.073 (22.043–22.133) |
| 127 / 2 | 1.673 (1.272–2.133) | 23.586 (23.325–23.856) |
| 1025 / 0 | 95.505 (93.411–317.379) | 1431.030 (1429.217–1437.561) |
| 1025 / 1 | 49.394 (49.154–71.628) | 1430.179 (1429.418–1430.990) |
| 1025 / 2 | 23.776 (22.073–25.909) | 1522.078 (1518.442–1526.905) |

## D122

[Diameter](farthest_pair.md) uses Boost.Geometry
[distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/distance.hpp) and
[convex hull](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/convex_hull.hpp).
Seed 12201, n = 0, 2, 127, 1025. Use coordinates
(x mod 10007 − 5003, (x >> 15) mod 10009 − 5004),
the line (i,2i) or (x mod 8,(x >> 15) mod 8).
Prepare points outside timing. Time construction and pair
selection. Build an open counterclockwise hull and map
each hull position back to its first ID by scanning.
Try every distinct hull pair plus IDs 0 and 1 for degeneracy.
Round the square of the reference distance to nearest integer.
The squared distances here are below 2.1·10⁸, keeping Float64
roundoff well below half a unit. Compare both IDs and the
squared distance after timing, or −1 on absence. Extreme
coordinates use independent exact native checks.

The Boost hull adapter had the lower median across all
three 1,025-point fixtures on AMD. The native call includes
two sorts, one retaining original IDs and one inside the
existing hull routine. These timings include hull construction
and give no isolated caliper cost. Intel is pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.020–0.020) | 0.020 (0.020–0.021) |
| 0 / 2 | 0.020 (0.020–0.021) | 0.010 (0.010–0.010) |
| 2 / 0 | 0.131 (0.130–0.151) | 0.130 (0.100–0.140) |
| 2 / 1 | 0.130 (0.120–0.140) | 0.101 (0.100–0.110) |
| 2 / 2 | 0.140 (0.120–0.160) | 0.110 (0.100–0.141) |
| 127 / 0 | 3.335 (3.125–3.516) | 2.584 (2.284–2.944) |
| 127 / 1 | 1.462 (1.442–1.492) | 1.422 (1.412–1.432) |
| 127 / 2 | 3.135 (3.045–3.566) | 2.273 (2.113–2.714) |
| 1025 / 0 | 59.560 (59.069–63.335) | 29.725 (27.331–31.417) |
| 1025 / 1 | 20.401 (20.310–21.362) | 10.776 (10.696–10.786) |
| 1025 / 2 | 51.508 (50.026–56.906) | 26.389 (25.789–44.908) |

## D123

[Rectangle perimeter](rectangle_perimeter.md) compares Boost.Polygon
[polygon_90_set_data](https://github.com/boostorg/polygon/blob/ddb9c8adadbbb539fe52cb7f8ee0a446ba5ead04/include/boost/polygon/polygon_90_set_data.hpp)
and [perimeter](https://github.com/boostorg/polygon/blob/ddb9c8adadbbb539fe52cb7f8ee0a446ba5ead04/include/boost/polygon/polygon_traits.hpp), BSL 1.0.
Seed 12301, n = 0, 16, 257, 4097. Put a = x mod 512
and b = (x >> 10) mod 512. Generate unit squares at (2i,a),
1 by 64 strips at (i,a), and 32 by 32 squares at (a,b).
Build input lists outside timing. Time the two grouped sweeps
versus insertion, extraction of polygons with holes and
summing their boundary lengths. Compare the exact total.

For 4,097 rectangles the two sweeps took 3.62–5.21 ms
by case median on AMD. The Boost polygon adapter took
1.89–3.15 ms and had a lower median on each such case.
Only the resulting boundary length was compared.
Intel is pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.040 (0.030–0.040) | 0.020 (0.020–0.030) |
| 0 / 1 | 0.030 (0.030–0.040) | 0.020 (0.020–0.030) |
| 0 / 2 | 0.030 (0.030–0.040) | 0.020 (0.020–0.020) |
| 16 / 0 | 3.976 (3.886–5.007) | 3.415 (3.114–4.657) |
| 16 / 1 | 4.297 (4.126–56.696) | 4.147 (3.766–4.687) |
| 16 / 2 | 4.737 (4.587–4.847) | 3.996 (3.846–4.617) |
| 257 / 0 | 165.710 (160.853–170.718) | 71.388 (69.175–74.713) |
| 257 / 1 | 212.010 (209.466–218.489) | 148.884 (146.481–153.512) |
| 257 / 2 | 260.514 (257.959–263.558) | 135.785 (133.792–144.979) |
| 4097 / 0 | 3619.574 (3602.038–3630.461) | 1892.317 (1878.926–1956.944) |
| 4097 / 1 | 4712.954 (4695.809–4731.562) | 3154.883 (3131.467–3182.584) |
| 4097 / 2 | 5209.695 (5197.566–5249.143) | 2068.412 (2048.943–2075.573) |

## D124

[Minimum disks](enclosing_disk.md) use D65's native protocol with n = 0, 16,
257, 4097 and fixture seed 12401. Use points (i,0), repeated
(5,6), and (x mod 1001 − 500,(x >> 12) mod 1001 − 500).
Prepare points before timing and include the internal permutation,
solve and support reconstruction. Afterwards verify analytic
radii for line and coincident inputs and check all positions
and support distances with absolute radial slack 1e−8 at
this scale. Emit Float64 center and radius bits and every
support ID, or −1 on absence. No corresponding Boost solver
was identified.

At 4,097 points on AMD the median was 27.261 µs on
the line, 20.251 µs on equal points and 123.836 µs on
the random clouds. Cloud samples ranged from 36.135 to
177.308 µs with different inputs. The seed fixes the
permutation and gives no guarantee of linear time.
Intel is pending.

| n / case | AMD Mojo |
|---|---:|
| 0 / 0 | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.020–0.020) |
| 0 / 2 | 0.020 (0.020–0.021) |
| 16 / 0 | 0.140 (0.130–0.150) |
| 16 / 1 | 0.121 (0.120–0.130) |
| 16 / 2 | 0.370 (0.230–0.661) |
| 257 / 0 | 5.628 (5.598–5.658) |
| 257 / 1 | 1.272 (1.192–1.322) |
| 257 / 2 | 8.163 (5.128–10.366) |
| 4097 / 0 | 27.261 (27.050–27.581) |
| 4097 / 1 | 20.251 (20.150–20.301) |
| 4097 / 2 | 123.836 (36.135–177.308) |

### Wave 31 verification

The D121–D124 build input digest was
`0f64c75c6595c711f9bdc7f6e7ca5e96941932b650b1a60ab9ec1f7a089ad201`.
AMD passed 219 clean offline tasks with 927 passes, zero
failures and zero skips in 216 TestSuite runners. The four
additions contributed 17 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending. AMD AddressSanitizer passed 24 cases in six runners.
The scaled grid study in [D124](enclosing_disk.md#additional-amd-range-check)
also checked D121 and D122 on the final package.

## D125

[Static kd-tree](kd_tree.md) compares closed point queries with a packed
Boost.Geometry [R-tree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp),
using `quadratic<8,4>` parameters. Rechecked Boost HEAD and
the geometry gitlink for wave 32. For D125–D127 use
n = 0, 16, 257, 4097, seed 100·ID+1. Three shapes use
(x mod 1024 − 512,(x >> 10) mod 1024 − 512),
(i mod 7,i−512) and (0,0). For query j of 16 take w = x at
j mod n or j if empty. Centers are ((w >> 6) mod 1024 − 512,
(w >> 18) mod 1024 − 512), (3,w mod 1024 − 512), and (0,0)
respectively.

Replay identical inputs per shape. Cases 0, 2 and 4 time
building from points, cases 1, 3 and 5 time 16 queries on
the built tree. Use closed boxes extending 12 on each side.
Both modes verify each count and the entire sorted list of
IDs, reserving 16(n+1) output words. Include sorting and
emission only in query timing.

At 4,097 points, packed R-tree construction had the lower
median on every shape on AMD. The kd-tree had a lower query
median on the scattered points. The packed tree took less
time for the narrow column and the coincident inputs. The
last case returns every ID on every query. Intel is pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.060 (0.050–0.061) | 0.130 (0.130–0.151) |
| 0 / 2 | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 3 | 0.060 (0.050–0.060) | 0.131 (0.130–0.141) |
| 0 / 4 | 0.020 (0.020–0.020) | 0.020 (0.020–0.021) |
| 0 / 5 | 0.060 (0.060–0.061) | 0.140 (0.130–0.141) |
| 16 / 0 | 0.841 (0.792–0.922) | 0.170 (0.101–0.280) |
| 16 / 1 | 0.421 (0.390–0.481) | 0.431 (0.410–0.471) |
| 16 / 2 | 0.741 (0.731–0.771) | 0.090 (0.070–0.100) |
| 16 / 3 | 0.250 (0.250–0.521) | 0.291 (0.290–0.490) |
| 16 / 4 | 0.691 (0.681–0.741) | 0.080 (0.070–0.090) |
| 16 / 5 | 1.842 (1.833–1.863) | 1.953 (1.943–1.973) |
| 257 / 0 | 21.082 (20.681–24.437) | 4.437 (4.306–4.938) |
| 257 / 1 | 0.721 (0.701–0.821) | 0.811 (0.721–0.881) |
| 257 / 2 | 17.507 (17.446–17.766) | 2.143 (2.093–2.193) |
| 257 / 3 | 1.442 (0.541–2.053) | 1.242 (0.541–1.693) |
| 257 / 4 | 15.673 (15.634–15.744) | 2.133 (2.094–2.154) |
| 257 / 5 | 25.027 (24.978–25.108) | 18.929 (18.859–19.019) |
| 4097 / 0 | 656.731 (646.786–672.115) | 293.554 (282.346–307.223) |
| 4097 / 1 | 3.805 (3.175–4.517) | 4.416 (3.996–4.988) |
| 4097 / 2 | 344.490 (342.647–367.565) | 42.514 (41.974–42.674) |
| 4097 / 3 | 6.790 (6.410–7.822) | 3.736 (3.685–3.826) |
| 4097 / 4 | 324.760 (322.917–327.754) | 43.696 (43.605–43.856) |
| 4097 / 5 | 2120.942 (2118.388–2122.634) | 367.745 (361.055–371.151) |

## D126

[Nearest neighbors](kd_nearest.md) compare against the D125
[R-tree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp)
on the same three shapes with seed 12601. Time 16 queries
for eight neighbors after construction. Boost's first nearest
query sets the cutoff. Requery a box with half-side the ceiling
of that distance, then use
[comparable distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/comparable_distance.hpp)
to retain and sort every tie before truncation to eight.
The fixture coordinates and squared distances are exact in
Float64. Include tie resolution and emission, reserving
272 words for counts, IDs and squared distances.

At 4,097 points on AMD the kd-tree had lower medians
on the scattered and all-equal inputs. The R-tree adapter
had a lower median on the narrow column. In the equal
case every point is a candidate for the ID tie-break, even
for eight neighbors. Intel is pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.040 (0.030–0.041) | 0.020 (0.020–0.021) |
| 0 / 1 | 0.030 (0.030–0.040) | 0.020 (0.020–0.030) |
| 0 / 2 | 0.030 (0.030–0.040) | 0.030 (0.020–0.040) |
| 16 / 0 | 4.447 (4.267–4.847) | 5.638 (5.448–6.180) |
| 16 / 1 | 3.716 (3.595–3.835) | 3.916 (3.866–3.976) |
| 16 / 2 | 3.545 (3.486–3.585) | 4.828 (4.797–4.857) |
| 257 / 0 | 7.481 (7.251–9.094) | 10.536 (9.504–11.658) |
| 257 / 1 | 9.094 (8.773–9.474) | 5.879 (5.278–6.450) |
| 257 / 2 | 30.896 (30.716–32.749) | 41.242 (41.022–42.644) |
| 4097 / 0 | 15.684 (14.021–16.885) | 24.978 (22.954–33.952) |
| 4097 / 1 | 20.391 (19.580–20.822) | 9.755 (9.584–10.196) |
| 4097 / 2 | 549.980 (548.308–552.664) | 700.117 (696.081–702.330) |

## D127

[Moving points](spatial_hash.md) compare with the D125
[R-tree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp)
using seed 12701 and the same three shapes. Use hash width
eight. After construction time 16 updates and queries. Move
ID w mod n to the query center plus (3,−4) unless empty,
using exact removal followed by insertion for Boost. Query
closed radius 12 around that center. The reference filters
the bounding square by
[comparable distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/comparable_distance.hpp).
Include sorting and emission of counts and all IDs into
16(n+1) reserved words.

With 4,097 scattered points on AMD the hash took 2.704 µs
per batch by median, versus 27.311 µs for the adapter. The
hash also had a lower median on the column. On coincident
points the radius includes the entire input and the R-tree
adapter had a lower median. Both timings include sorting
the reported IDs. Intel is pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.150 (0.140–0.151) | 0.150 (0.150–0.180) |
| 0 / 1 | 0.150 (0.140–0.151) | 0.150 (0.150–0.150) |
| 0 / 2 | 0.140 (0.140–0.151) | 0.150 (0.140–0.161) |
| 16 / 0 | 1.752 (1.682–1.843) | 2.303 (1.242–2.855) |
| 16 / 1 | 1.743 (1.622–1.993) | 2.223 (1.773–2.524) |
| 16 / 2 | 2.865 (2.834–2.964) | 3.395 (3.065–4.076) |
| 257 / 0 | 1.573 (1.542–1.662) | 6.490 (5.519–7.762) |
| 257 / 1 | 2.193 (2.003–2.905) | 4.487 (3.565–6.710) |
| 257 / 2 | 22.954 (21.843–30.446) | 49.454 (42.404–52.980) |
| 4097 / 0 | 2.704 (2.584–2.905) | 27.311 (23.315–27.712) |
| 4097 / 1 | 3.946 (3.886–4.186) | 11.817 (10.916–12.699) |
| 4097 / 2 | 1475.276 (916.012–2175.895) | 968.492 (924.816–1003.425) |

## D128

[Closed rectangle pairs](rectangle_intersections.md) compare against Boost.Geometry
[intersects](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/intersects.hpp).
Use seed 12801, n = 0, 16, 129, 513. Cases are disjoint
strips from (0,2i) through (32,2i+1), squares of side eight
starting at (x mod 128,(x >> 10) mod 128) and coincident
starts at (0,0) ending at (i mod 3,i mod 5). Include
degenerate boxes. Time the entire report from prepared
rectangles. The reference tests every i < j and separately
scans all x intervals at each left endpoint for peak
occupancy. Emit peak, count and every ordered pair after
timing, reserving n²+2 words. See the [working memory
measurements](horizon_memory.md) for all four final waves.

These native timings predate the priority search tree and counting
sorts. They describe a maximum tree with a comparison sort.

At 513 rectangles on AMD the sweep had lower medians for the
disjoint and scattered fixtures. With coincident starts it
emitted 131,328 pairs. Its 5,924.994 µs median includes sorting
the resulting pairs. The direct scan naturally emits in ID
order and took 812.356 µs by median. Intel is pending.

| n / case | AMD Mojo | AMD Boost |
|---|---:|---:|
| 0 / 0 | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.020 (0.020–0.030) | 0.010 (0.010–0.020) |
| 0 / 2 | 0.020 (0.020–0.030) | 0.020 (0.010–0.021) |
| 16 / 0 | 0.520 (0.511–0.521) | 0.110 (0.100–0.111) |
| 16 / 1 | 0.891 (0.752–1.072) | 0.320 (0.250–0.360) |
| 16 / 2 | 2.895 (2.825–2.955) | 0.290 (0.290–0.291) |
| 129 / 0 | 8.663 (8.573–8.963) | 10.586 (10.556–15.183) |
| 129 / 1 | 23.535 (22.424–26.400) | 21.833 (18.728–22.824) |
| 129 / 2 | 302.567 (300.804–305.772) | 52.510 (52.389–52.670) |
| 513 / 0 | 45.268 (45.128–48.593) | 157.828 (157.778–157.868) |
| 513 / 1 | 282.206 (278.540–289.638) | 402.538 (391.411–410.810) |
| 513 / 2 | 5924.994 (5912.775–5985.785) | 812.356 (810.844–818.235) |

### Wave 32 verification

The D125–D128 build input digest was
`c324e3b1b7f6a610c19b6548481e1923812e791e95155c9535e0b121315fa789`.
AMD passed 223 clean offline tasks with 940 passes, zero
failures and zero skips in 220 TestSuite runners. The four
additions contributed 13 cases. All four examples matched
separate package consumers on AMD. The maintained drivers
completed with 5,600 and 108 data rows. The shared Intel lock
was busy at this checkpoint. The full Intel suite and driver
comparison remain pending. AMD AddressSanitizer passed the 13 new cases.
[Working memory](horizon_memory.md) includes
the dense output and high active-count controls.
