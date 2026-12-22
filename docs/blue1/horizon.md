# Blue1 Horizon evidence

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
applies throughout. Inspect local headers, verify the revision of each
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
line. Compare every byte across engines and machines before timing.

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
| 0 / 0 | 0.017 (0.016–0.025) | 0.014 (0.014–0.015) | 0.020 (0.020–0.210) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.017 (0.016–0.272) | 0.013 (0.010–0.015) | 0.020 (0.020–0.021) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.017 (0.016–0.019) | 0.014 (0.012–0.015) | 0.020 (0.020–0.200) | 0.020 (0.010–0.020) |
| 16 / 0 | 1.559 (1.346–1.775) | 1.142 (1.022–1.328) | 1.382 (1.312–1.533) | 0.992 (0.921–1.132) |
| 16 / 1 | 1.735 (1.561–1.907) | 1.135 (0.961–1.466) | 1.292 (1.172–1.522) | 0.771 (0.681–1.001) |
| 16 / 2 | 1.966 (1.875–2.167) | 1.194 (0.903–1.381) | 1.242 (1.132–1.452) | 0.581 (0.511–0.651) |
| 257 / 0 | 19.258 (18.290–25.607) | 18.698 (17.176–24.142) | 18.928 (17.196–20.551) | 14.892 (13.801–15.724) |
| 257 / 1 | 29.143 (29.062–30.258) | 25.854 (25.011–27.006) | 25.398 (24.597–25.949) | 13.491 (13.160–14.262) |
| 257 / 2 | 30.795 (29.882–31.399) | 25.162 (23.428–26.442) | 25.889 (24.928–26.681) | 10.936 (10.355–11.457) |
| 4099 / 0 | 253.573 (245.262–259.613) | 410.180 (399.208–439.988) | 232.310 (229.907–233.823) | 365.262 (363.328–369.147) |
| 4099 / 1 | 461.229 (451.778–477.074) | 504.768 (496.359–517.356) | 390.980 (387.455–396.999) | 433.054 (427.535–435.227) |
| 4099 / 2 | 496.742 (482.489–501.341) | 438.532 (433.345–449.715) | 424.190 (420.565–426.754) | 366.763 (364.941–368.587) |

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
| 0 / 0 | 0.023 (0.017–0.030) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.023 (0.017–0.028) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.022 (0.018–0.030) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 3 | 0.025 (0.017–0.036) | 0.011 (0.010–0.011) | 0.020 (0.020–0.031) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.237 (0.233–0.372) | 0.070 (0.069–0.074) | 0.211 (0.210–0.221) | 0.070 (0.070–0.071) |
| 16 / 1 | 0.289 (0.259–0.329) | 0.154 (0.100–0.212) | 0.260 (0.260–0.291) | 0.110 (0.110–0.130) |
| 16 / 2 | 3.774 (1.850–4.919) | 0.652 (0.549–0.772) | 1.142 (0.921–1.272) | 0.581 (0.441–0.611) |
| 16 / 3 | 1.532 (1.487–1.598) | 1.473 (1.323–1.550) | 1.332 (1.322–1.372) | 1.402 (1.242–1.753) |
| 257 / 0 | 3.531 (3.443–3.660) | 0.818 (0.809–0.824) | 3.055 (2.995–3.145) | 0.871 (0.861–0.872) |
| 257 / 1 | 4.136 (3.971–4.671) | 1.490 (1.390–1.572) | 3.536 (3.446–3.586) | 1.563 (1.502–1.642) |
| 257 / 2 | 64.079 (60.052–68.667) | 10.409 (9.718–10.631) | 17.446 (16.455–18.438) | 8.983 (8.563–9.034) |
| 257 / 3 | 14.968 (14.843–15.337) | 15.304 (13.843–16.083) | 13.250 (13.200–13.450) | 16.344 (15.393–16.625) |
| 4099 / 0 | 58.280 (56.840–62.630) | 25.146 (23.375–25.597) | 50.225 (48.243–50.516) | 21.723 (21.622–24.527) |
| 4099 / 1 | 68.198 (66.416–75.199) | 37.897 (36.279–38.588) | 53.981 (53.711–56.205) | 32.369 (32.129–33.331) |
| 4099 / 2 | 1017.794 (1003.988–1062.891) | 184.623 (175.715–194.687) | 266.002 (264.039–270.578) | 145.279 (142.785–153.101) |
| 4099 / 3 | 222.036 (220.842–232.551) | 250.647 (243.537–273.240) | 187.773 (187.413–189.155) | 251.169 (231.089–255.986) |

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
All three n=16385 construction medians were higher in Mojo. The gap
was largest for a single expanded run, where Boost can copy a flat
array directly. The linear comparison bound says nothing about relative
allocation and pointer-linking costs.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.034 (0.033–0.035) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.034 (0.033–0.035) | 0.011 (0.010–0.012) | 0.020 (0.020–0.020) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.035 (0.033–0.036) | 0.011 (0.010–0.013) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.373 (0.366–0.467) | 0.016 (0.014–0.016) | 0.181 (0.180–0.260) | 0.020 (0.020–0.031) |
| 16 / 1 | 1.015 (0.823–1.143) | 0.072 (0.053–0.091) | 0.451 (0.400–0.501) | 0.070 (0.050–0.080) |
| 16 / 2 | 0.811 (0.707–0.865) | 0.065 (0.062–0.077) | 0.361 (0.350–0.370) | 0.040 (0.040–0.040) |
| 4099 / 0 | 41.788 (40.968–45.624) | 1.190 (1.096–1.369) | 40.932 (40.672–41.303) | 0.821 (0.811–0.862) |
| 4099 / 1 | 110.089 (108.253–112.177) | 41.092 (39.966–41.959) | 116.696 (114.723–117.688) | 30.797 (29.715–31.918) |
| 4099 / 2 | 88.604 (85.939–95.757) | 52.229 (51.490–53.663) | 92.700 (92.479–94.483) | 27.551 (27.432–27.842) |
| 16385 / 0 | 206.713 (201.023–210.531) | 3.940 (3.865–4.320) | 199.631 (199.210–201.744) | 3.195 (3.145–3.244) |
| 16385 / 1 | 586.102 (575.741–610.471) | 164.548 (163.362–198.607) | 559.124 (557.842–563.670) | 136.276 (135.815–137.808) |
| 16385 / 2 | 474.521 (471.237–485.665) | 131.897 (128.993–145.742) | 482.859 (481.046–486.484) | 69.214 (68.934–69.505) |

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
both hosts at all three densities. Intel query spreads include long
outliers. The directory uses 130 samples here and moves the original
words into the index. The position vector's construction cost depends
strongly on set density. This comparison concerns the enumeration
adapter, with no direct Boost rank directory in scope.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.042 (0.042–0.046) | 0.025 (0.024–0.026) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.042 (0.041–0.043) | 0.024 (0.024–0.026) | 0.030 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.042 (0.041–0.044) | 0.025 (0.022–0.025) | 0.030 (0.020–0.031) | 0.020 (0.010–0.020) |
| 0 / 3 | 0.040 (0.039–0.042) | 0.024 (0.023–0.025) | 0.030 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 4 | 0.039 (0.038–0.041) | 0.025 (0.024–0.025) | 0.020 (0.020–0.031) | 0.020 (0.010–0.021) |
| 0 / 5 | 0.040 (0.038–0.041) | 0.025 (0.024–0.025) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.042 (0.040–0.044) | 0.025 (0.023–0.166) | 0.030 (0.020–0.030) | 0.020 (0.010–0.080) |
| 16 / 1 | 0.043 (0.042–0.044) | 0.134 (0.121–0.184) | 0.020 (0.020–0.030) | 0.080 (0.061–0.110) |
| 16 / 2 | 0.042 (0.041–0.044) | 0.092 (0.078–0.132) | 0.020 (0.020–0.030) | 0.060 (0.050–0.080) |
| 16 / 3 | 0.169 (0.133–0.204) | 0.098 (0.096–0.155) | 0.070 (0.060–0.090) | 0.030 (0.030–0.070) |
| 16 / 4 | 0.152 (0.133–0.185) | 0.208 (0.162–0.372) | 0.070 (0.060–0.100) | 0.080 (0.060–0.100) |
| 16 / 5 | 0.152 (0.139–0.178) | 0.197 (0.122–0.247) | 0.071 (0.061–0.081) | 0.060 (0.050–0.070) |
| 4099 / 0 | 0.081 (0.079–0.094) | 0.539 (0.483–0.828) | 0.030 (0.030–0.040) | 0.210 (0.200–0.240) |
| 4099 / 1 | 0.086 (0.077–0.100) | 23.645 (23.443–23.727) | 0.030 (0.030–0.040) | 8.753 (8.724–8.774) |
| 4099 / 2 | 0.107 (0.085–0.122) | 12.629 (12.442–13.652) | 0.040 (0.030–0.040) | 4.747 (4.657–5.038) |
| 4099 / 3 | 105.822 (99.052–108.670) | 191.951 (180.628–205.895) | 28.763 (28.613–30.656) | 62.495 (55.454–65.248) |
| 4099 / 4 | 108.493 (104.090–109.844) | 417.979 (413.462–498.904) | 29.484 (28.814–29.885) | 163.016 (162.014–169.446) |
| 4099 / 5 | 107.567 (92.462–110.269) | 385.364 (372.206–390.548) | 32.789 (32.329–33.360) | 146.972 (145.400–148.885) |
| 65537 / 0 | 0.686 (0.668–0.723) | 16.498 (15.287–17.150) | 0.290 (0.280–0.301) | 5.559 (5.208–5.849) |
| 65537 / 1 | 0.687 (0.677–0.703) | 817.414 (774.657–828.544) | 0.281 (0.280–0.291) | 232.280 (232.160–233.252) |
| 65537 / 2 | 0.691 (0.675–1.125) | 463.193 (429.492–547.079) | 0.290 (0.280–0.290) | 119.551 (119.010–151.729) |
| 65537 / 3 | 1820.911 (1792.790–5165.870) | 5571.986 (5503.730–5612.694) | 724.213 (712.185–726.416) | 2194.643 (2164.597–2334.364) |
| 65537 / 4 | 1813.771 (1705.507–5130.340) | 9513.168 (9497.479–9539.460) | 722.490 (715.991–726.036) | 3895.329 (3885.805–3928.699) |
| 65537 / 5 | 1815.818 (1727.842–1832.166) | 8710.928 (8609.358–9230.443) | 723.783 (717.573–724.854) | 3600.544 (3527.424–3936.692) |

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
no extra per-value array. The Boost methods supply enumeration only.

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
| 65537 / 2 | 12685.40 (12578.60–13141.80) | 9293.11 (9148.44–9673.89) | 7557.11 (7496.67–7715.11) | 7542.78 (7476.56–8481.89) |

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
| 65537 / 0 | 12195.00 (12137.20–12286.30) | 2373.67 (2371.33–2377.00) | 2372.44 (2369.11–2379.11) | 2371.33 (2370.22–2517.11) |
| 65537 / 1 | 12141.70 (12138.30–12201.70) | 2372.56 (2371.44–2385.78) | 2372.56 (2370.33–2385.78) | 2371.44 (2370.22–2373.56) |
| 65537 / 2 | 12411.00 (12270.70–12449.90) | 6285.00 (6271.67–6440.89) | 4080.67 (4017.22–4214.11) | 2783.11 (2725.22–2819.89) |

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
| 0 / 0 | 0.036 (0.035–0.037) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.034 (0.032–0.035) | 0.011 (0.010–0.011) | 0.020 (0.020–0.020) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.036 (0.034–0.037) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.021) |
| 0 / 3 | 0.033 (0.033–0.035) | 0.011 (0.010–0.011) | 0.020 (0.020–0.020) | 0.020 (0.020–0.020) |
| 0 / 4 | 0.036 (0.035–0.036) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.020–0.020) |
| 0 / 5 | 0.033 (0.032–0.034) | 0.011 (0.010–0.011) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.052 (0.051–0.060) | 0.016 (0.015–0.018) | 0.030 (0.030–0.030) | 0.020 (0.020–0.020) |
| 16 / 1 | 0.050 (0.049–0.051) | 0.014 (0.013–0.015) | 0.030 (0.020–0.030) | 0.020 (0.020–0.030) |
| 16 / 2 | 0.054 (0.052–0.056) | 0.020 (0.019–0.021) | 0.030 (0.030–0.030) | 0.020 (0.020–0.031) |
| 16 / 3 | 0.050 (0.049–0.051) | 0.014 (0.013–0.015) | 0.030 (0.030–0.030) | 0.020 (0.020–0.030) |
| 16 / 4 | 0.064 (0.063–0.069) | 0.173 (0.170–0.175) | 0.030 (0.030–0.040) | 0.250 (0.240–0.250) |
| 16 / 5 | 0.061 (0.057–0.065) | 0.170 (0.168–0.173) | 0.030 (0.030–0.040) | 0.210 (0.210–0.220) |
| 4099 / 0 | 0.555 (0.515–1.100) | 10.871 (9.002–12.035) | 0.281 (0.271–0.301) | 3.445 (3.426–3.495) |
| 4099 / 1 | 0.573 (0.546–0.641) | 5.745 (5.600–5.920) | 0.270 (0.260–0.281) | 4.236 (4.176–4.647) |
| 4099 / 2 | 0.538 (0.505–0.574) | 9.330 (9.235–10.806) | 0.291 (0.281–0.470) | 3.435 (3.406–3.476) |
| 4099 / 3 | 0.532 (0.517–0.638) | 5.767 (5.631–6.007) | 0.271 (0.260–0.281) | 4.216 (4.166–4.637) |
| 4099 / 4 | 1.420 (1.411–1.439) | 47.424 (47.294–47.525) | 1.573 (1.572–3.084) | 61.873 (61.743–63.746) |
| 4099 / 5 | 1.302 (1.292–1.496) | 45.258 (44.115–45.828) | 1.562 (1.562–6.690) | 49.134 (48.923–50.786) |
| 16385 / 0 | 2.116 (1.918–2.276) | 40.616 (39.979–42.164) | 1.042 (1.032–6.740) | 15.334 (15.163–15.403) |
| 16385 / 1 | 2.074 (1.969–2.225) | 22.613 (22.181–23.784) | 1.071 (1.031–21.382) | 15.874 (15.754–16.275) |
| 16385 / 2 | 1.907 (1.810–2.079) | 40.618 (39.976–42.989) | 1.081 (1.062–2.044) | 15.323 (15.173–15.483) |
| 16385 / 3 | 2.067 (1.986–2.212) | 22.884 (22.234–23.591) | 1.081 (1.061–1.282) | 15.914 (15.784–15.984) |
| 16385 / 4 | 4.669 (4.571–4.826) | 193.238 (192.549–198.844) | 6.139 (6.119–6.159) | 249.186 (249.076–254.254) |
| 16385 / 5 | 4.556 (4.528–6.030) | 175.655 (174.723–178.915) | 6.110 (6.109–6.409) | 196.016 (195.204–196.897) |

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
All three native medians are higher at n=65,537. The cost is
especially visible with concentrated fills and the fixed-size
merge. The native operation checks finiteness, preserves correction
terms and prepares for rollback. Keep the accuracy and failure
contract. No throughput advantage is claimed.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.015 (0.014–0.016) | 0.011 (0.010–0.012) | 0.040 (0.040–0.040) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.014 (0.014–0.015) | 0.011 (0.010–0.011) | 0.040 (0.040–0.050) | 0.020 (0.020–0.021) |
| 0 / 2 | 1.254 (1.245–1.267) | 0.147 (0.141–0.159) | 2.583 (2.573–2.604) | 0.160 (0.160–0.161) |
| 16 / 0 | 0.456 (0.434–0.480) | 0.153 (0.131–0.217) | 0.852 (0.801–0.931) | 0.130 (0.100–0.190) |
| 16 / 1 | 0.459 (0.457–0.471) | 0.097 (0.068–0.138) | 0.781 (0.771–0.831) | 0.101 (0.090–0.120) |
| 16 / 2 | 1.257 (1.241–1.266) | 0.144 (0.138–0.156) | 1.222 (1.201–1.423) | 0.170 (0.160–0.171) |
| 4099 / 0 | 203.864 (199.309–217.994) | 144.638 (143.340–149.017) | 160.522 (159.771–161.754) | 111.779 (110.256–112.630) |
| 4099 / 1 | 119.251 (119.000–127.038) | 21.622 (20.494–23.333) | 93.261 (92.850–93.872) | 21.983 (21.322–22.974) |
| 4099 / 2 | 1.263 (1.250–1.389) | 0.158 (0.146–0.162) | 1.211 (1.191–1.232) | 0.150 (0.150–0.160) |
| 65537 / 0 | 3303.006 (3291.059–3331.857) | 2295.885 (2291.789–2328.830) | 2836.852 (2833.537–2840.607) | 2072.118 (2061.151–2083.405) |
| 65537 / 1 | 1945.262 (1931.372–1961.596) | 344.057 (341.274–361.147) | 1499.003 (1497.250–1500.845) | 381.436 (365.041–389.578) |
| 65537 / 2 | 1.303 (1.277–1.657) | 0.163 (0.152–0.173) | 1.242 (1.232–1.432) | 0.161 (0.150–0.200) |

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
| 0 / 0 | 0.015 (0.014–0.015) | 0.024 (0.023–0.032) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 1.759 (1.655–1.845) | 0.385 (0.368–0.395) | 1.292 (1.291–1.292) | 0.150 (0.150–0.161) |
| 0 / 2 | 1.664 (1.650–1.676) | 0.386 (0.370–0.395) | 1.292 (1.282–1.483) | 0.160 (0.150–0.161) |
| 16 / 0 | 0.530 (0.518–0.566) | 0.349 (0.257–0.476) | 0.450 (0.440–0.591) | 0.120 (0.100–0.180) |
| 16 / 1 | 1.784 (1.779–1.795) | 0.631 (0.534–0.692) | 1.432 (1.422–1.453) | 0.200 (0.180–0.221) |
| 16 / 2 | 1.686 (1.666–3.687) | 0.408 (0.381–0.469) | 1.322 (1.311–1.512) | 0.180 (0.170–0.181) |
| 4099 / 0 | 264.559 (262.327–499.869) | 312.377 (310.612–315.890) | 239.982 (239.482–245.932) | 113.331 (112.150–115.755) |
| 4099 / 1 | 3.442 (3.432–3.899) | 0.810 (0.787–0.837) | 3.636 (3.625–3.675) | 0.391 (0.380–0.400) |
| 4099 / 2 | 2.158 (2.128–2.957) | 0.492 (0.444–0.595) | 1.853 (1.843–1.873) | 0.200 (0.190–0.241) |
| 65537 / 0 | 4364.756 (4330.930–4413.573) | 5037.299 (5014.795–5093.066) | 4126.529 (4123.644–4131.086) | 2084.887 (2063.615–2092.518) |
| 65537 / 1 | 3.499 (3.466–7.767) | 0.832 (0.813–0.844) | 3.675 (3.655–3.696) | 0.391 (0.390–0.420) |
| 65537 / 2 | 4.826 (4.812–4.867) | 0.466 (0.450–0.492) | 1.883 (1.873–1.883) | 0.220 (0.190–0.260) |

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
At n=65,537 each native median is lower on both CPUs. The fixed
integer grouping and the general reduce operation differ in setup.
The comparison covers one regular axis, full groups, retained flows
and routing leftovers to overflow.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.029 (0.028–0.047) | 0.029 (0.028–0.037) | 0.031 (0.030–0.050) | 0.040 (0.040–0.080) |
| 0 / 1 | 0.029 (0.028–0.030) | 0.026 (0.024–0.028) | 0.040 (0.030–0.041) | 0.040 (0.040–0.050) |
| 0 / 2 | 0.029 (0.026–0.050) | 0.026 (0.025–0.029) | 0.040 (0.030–0.040) | 0.040 (0.040–0.050) |
| 16 / 0 | 0.049 (0.047–0.051) | 0.049 (0.047–0.050) | 0.050 (0.040–0.080) | 0.060 (0.060–0.100) |
| 16 / 1 | 0.048 (0.046–0.050) | 0.050 (0.044–0.056) | 0.050 (0.050–0.060) | 0.060 (0.060–0.091) |
| 16 / 2 | 0.048 (0.047–0.050) | 0.046 (0.044–0.048) | 0.050 (0.050–0.051) | 0.060 (0.060–0.070) |
| 4099 / 0 | 5.118 (5.096–5.144) | 10.751 (10.223–14.459) | 5.328 (5.198–5.438) | 6.439 (6.409–6.510) |
| 4099 / 1 | 5.040 (5.026–8.934) | 8.727 (8.523–11.788) | 5.168 (4.998–5.328) | 6.149 (6.129–6.180) |
| 4099 / 2 | 5.010 (4.993–5.056) | 7.599 (7.151–9.622) | 4.847 (4.797–4.897) | 5.839 (5.818–5.879) |
| 65537 / 0 | 83.615 (81.797–84.563) | 160.132 (159.661–166.564) | 84.678 (84.388–86.571) | 101.303 (96.967–109.015) |
| 65537 / 1 | 82.713 (82.558–84.341) | 135.335 (133.575–141.896) | 82.174 (81.633–84.037) | 89.595 (89.365–93.371) |
| 65537 / 2 | 81.615 (81.110–88.560) | 121.358 (121.131–128.276) | 77.647 (77.587–91.909) | 85.389 (85.199–87.292) |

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
| 0 / 0 | 7.942 (7.905–8.021) | 2.468 (2.346–2.563) | 8.453 (8.443–9.574) | 1.603 (1.592–1.653) |
| 0 / 1 | 35.803 (35.625–42.172) | 8.337 (8.270–8.401) | 39.259 (39.209–41.423) | 5.088 (5.047–5.108) |
| 0 / 2 | 1.582 (1.567–1.610) | 0.506 (0.494–0.546) | 1.603 (1.602–1.613) | 0.341 (0.340–0.361) |
| 16 / 0 | 7.814 (7.787–8.044) | 2.357 (2.341–2.393) | 8.473 (8.443–8.493) | 1.603 (1.582–1.653) |
| 16 / 1 | 35.649 (35.261–38.214) | 8.344 (8.272–8.870) | 39.379 (39.260–39.409) | 5.088 (5.077–5.148) |
| 16 / 2 | 1.582 (1.564–1.596) | 0.536 (0.530–0.594) | 1.622 (1.612–1.633) | 0.341 (0.321–0.351) |
| 4099 / 0 | 7.906 (7.895–7.976) | 2.367 (2.349–2.784) | 8.473 (8.452–8.533) | 1.613 (1.602–1.663) |
| 4099 / 1 | 35.636 (35.597–36.412) | 8.319 (8.292–8.369) | 39.610 (39.309–39.750) | 5.108 (5.048–5.128) |
| 4099 / 2 | 1.595 (1.587–1.617) | 0.509 (0.499–0.579) | 1.613 (1.612–1.683) | 0.341 (0.310–0.351) |
| 65537 / 0 | 8.238 (7.928–10.556) | 2.375 (2.364–2.455) | 8.503 (8.483–8.813) | 1.622 (1.542–1.682) |
| 65537 / 1 | 36.123 (35.620–38.723) | 8.379 (8.295–8.772) | 39.450 (39.359–41.452) | 5.167 (5.108–5.228) |
| 65537 / 2 | 1.666 (1.614–2.095) | 0.521 (0.516–0.562) | 1.632 (1.622–1.652) | 0.360 (0.270–0.401) |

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
| 0 / 0 | 5.201 (4.528–5.231) | 6.297 (2.990–8.726) | 4.958 (4.957–4.998) | 4.466 (4.447–8.413) |
| 0 / 1 | 22.894 (22.834–22.933) | 11.885 (11.411–13.167) | 23.466 (23.445–23.545) | 21.562 (21.513–21.622) |
| 0 / 2 | 0.998 (0.990–1.041) | 0.446 (0.445–0.477) | 0.951 (0.951–0.962) | 0.801 (0.801–0.811) |
| 16 / 0 | 4.520 (4.500–4.587) | 2.493 (2.357–2.530) | 4.958 (4.948–4.968) | 4.126 (4.097–4.136) |
| 16 / 1 | 22.848 (22.806–22.902) | 11.442 (11.081–11.847) | 23.516 (23.435–23.526) | 20.771 (20.751–20.842) |
| 16 / 2 | 0.928 (0.917–0.951) | 0.471 (0.465–0.530) | 0.951 (0.941–220.653) | 0.791 (0.791–0.812) |
| 4099 / 0 | 4.530 (4.516–4.543) | 2.409 (2.168–2.586) | 4.967 (4.957–4.978) | 4.166 (4.147–4.177) |
| 4099 / 1 | 23.107 (22.885–23.750) | 9.514 (9.456–9.538) | 23.496 (23.425–30.596) | 20.181 (20.161–22.965) |
| 4099 / 2 | 0.963 (0.926–1.103) | 0.485 (0.472–0.542) | 0.952 (0.951–0.971) | 0.821 (0.811–0.832) |
| 65537 / 0 | 4.589 (4.538–4.742) | 2.535 (2.481–2.599) | 4.987 (4.947–5.008) | 4.156 (4.126–5.969) |
| 65537 / 1 | 23.097 (22.863–25.061) | 9.462 (9.428–9.526) | 23.565 (23.475–23.856) | 20.251 (20.161–20.361) |
| 65537 / 2 | 0.989 (0.945–1.041) | 0.481 (0.469–0.505) | 0.971 (0.952–1.002) | 0.811 (0.801–0.831) |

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
| 0 / 0 | 0.045 (0.044–0.065) | 0.029 (0.027–0.106) | 0.030 (0.020–0.031) | 0.020 (0.020–0.030) |
| 0 / 1 | 0.045 (0.043–0.045) | 0.027 (0.026–0.028) | 0.030 (0.020–0.030) | 0.020 (0.020–0.030) |
| 0 / 2 | 0.044 (0.043–0.046) | 0.027 (0.026–0.030) | 0.030 (0.020–0.030) | 0.020 (0.020–0.030) |
| 16 / 0 | 0.130 (0.117–0.163) | 0.105 (0.096–0.109) | 0.060 (0.060–0.100) | 0.060 (0.050–0.061) |
| 16 / 1 | 0.138 (0.122–0.249) | 0.102 (0.097–0.127) | 0.060 (0.050–0.060) | 0.060 (0.060–0.091) |
| 16 / 2 | 0.172 (0.161–0.192) | 0.137 (0.133–0.176) | 0.081 (0.080–0.090) | 0.080 (0.080–0.090) |
| 4099 / 0 | 18.946 (18.764–19.969) | 13.592 (13.322–14.029) | 5.959 (5.939–7.220) | 2.965 (2.924–2.985) |
| 4099 / 1 | 20.054 (19.890–24.162) | 36.271 (35.533–42.582) | 6.550 (6.530–7.352) | 7.762 (7.712–9.023) |
| 4099 / 2 | 36.029 (35.526–39.197) | 27.903 (26.572–28.125) | 14.101 (13.961–14.592) | 12.138 (11.998–12.179) |
| 65537 / 0 | 529.417 (524.216–537.973) | 875.853 (826.729–927.545) | 117.006 (114.893–118.128) | 143.957 (140.102–146.150) |
| 65537 / 1 | 377.325 (343.163–389.953) | 1296.883 (1237.909–1334.789) | 107.953 (107.823–109.185) | 271.750 (253.192–289.286) |
| 65537 / 2 | 571.453 (564.389–580.173) | 921.929 (885.166–951.767) | 225.250 (224.309–226.322) | 260.653 (260.173–261.495) |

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
| 0 / 0 | 0.029 (0.028–0.044) | 0.013 (0.012–0.032) | 0.031 (0.030–0.040) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.028 (0.027–0.030) | 0.013 (0.012–0.013) | 0.031 (0.030–0.040) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.029 (0.028–0.044) | 0.013 (0.012–0.013) | 0.030 (0.030–0.030) | 0.020 (0.020–0.020) |
| 16 / 0 | 0.180 (0.161–0.219) | 0.636 (0.514–0.706) | 0.170 (0.160–0.200) | 0.430 (0.360–0.541) |
| 16 / 1 | 0.244 (0.227–0.271) | 0.727 (0.643–0.791) | 0.231 (0.230–0.260) | 0.651 (0.621–0.862) |
| 16 / 2 | 0.189 (0.162–0.234) | 0.473 (0.375–0.518) | 0.160 (0.150–0.170) | 0.311 (0.290–0.360) |
| 4099 / 0 | 35.773 (34.126–38.121) | 140.826 (132.693–148.326) | 31.948 (31.718–81.934) | 133.201 (131.599–143.968) |
| 4099 / 1 | 38.949 (37.657–40.728) | 198.319 (196.338–208.608) | 43.486 (43.396–44.367) | 155.886 (155.064–157.177) |
| 4099 / 2 | 27.423 (26.239–30.484) | 50.467 (48.403–52.299) | 27.281 (26.821–29.254) | 65.499 (64.648–69.134) |
| 16385 / 0 | 157.316 (143.766–167.966) | 569.722 (553.016–644.706) | 135.945 (135.214–137.909) | 585.053 (581.968–668.790) |
| 16385 / 1 | 156.766 (155.112–209.594) | 460.299 (436.461–533.227) | 173.642 (170.567–175.115) | 456.840 (454.476–459.063) |
| 16385 / 2 | 112.014 (111.215–113.061) | 191.434 (184.411–196.506) | 109.205 (108.794–110.247) | 252.681 (248.535–253.943) |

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
| 0 / 0 | 0.025 (0.024–0.028) | 0.016 (0.015–0.037) | 0.020 (0.020–0.030) | 0.030 (0.030–0.030) |
| 0 / 1 | 0.025 (0.024–0.025) | 0.016 (0.015–0.017) | 0.020 (0.020–0.030) | 0.030 (0.030–0.030) |
| 0 / 2 | 0.024 (0.024–0.025) | 0.016 (0.015–0.017) | 0.020 (0.020–0.030) | 0.030 (0.030–0.030) |
| 16 / 0 | 0.167 (0.156–0.193) | 0.096 (0.080–0.147) | 0.140 (0.130–0.160) | 0.110 (0.090–0.171) |
| 16 / 1 | 0.229 (0.197–0.301) | 0.161 (0.138–0.170) | 0.180 (0.170–0.200) | 0.161 (0.140–0.170) |
| 16 / 2 | 0.176 (0.160–0.195) | 0.094 (0.079–0.104) | 0.150 (0.130–0.160) | 0.110 (0.100–0.130) |
| 4099 / 0 | 28.686 (26.959–29.873) | 12.787 (11.235–14.288) | 18.217 (17.967–18.538) | 7.391 (6.870–8.102) |
| 4099 / 1 | 28.693 (28.152–29.215) | 20.831 (19.487–23.852) | 26.420 (26.340–26.620) | 27.021 (26.560–27.311) |
| 4099 / 2 | 9.441 (9.371–9.609) | 1.334 (1.298–1.372) | 10.746 (10.666–10.826) | 1.402 (1.372–1.463) |
| 16385 / 0 | 104.563 (102.005–108.786) | 76.304 (66.209–81.071) | 95.234 (93.481–98.259) | 52.599 (50.346–66.771) |
| 16385 / 1 | 104.115 (101.151–109.042) | 157.939 (156.934–165.655) | 105.670 (105.149–106.872) | 71.408 (69.465–73.120) |
| 16385 / 2 | 35.766 (35.284–37.485) | 9.991 (9.223–11.670) | 42.024 (41.884–42.274) | 4.787 (4.737–6.750) |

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
| 0 / 0 | 0.026 (0.025–0.027) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.025 (0.025–0.026) | 0.011 (0.010–0.012) | 0.020 (0.020–0.030) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.026 (0.025–0.069) | 0.011 (0.010–0.012) | 0.020 (0.020–0.031) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.367 (0.300–0.411) | 0.101 (0.086–0.123) | 0.231 (0.211–0.250) | 0.130 (0.120–0.141) |
| 16 / 1 | 0.456 (0.454–0.475) | 0.188 (0.187–0.197) | 0.301 (0.300–0.310) | 0.310 (0.300–0.311) |
| 16 / 2 | 0.305 (0.300–0.339) | 0.089 (0.079–0.124) | 0.241 (0.221–0.260) | 0.121 (0.111–0.130) |
| 4099 / 0 | 75.531 (62.502–293.531) | 46.814 (45.688–48.419) | 55.183 (54.272–275.997) | 33.561 (32.889–34.242) |
| 4099 / 1 | 87.700 (85.909–99.776) | 216.046 (213.714–2603.230) | 61.573 (61.502–75.604) | 152.841 (152.290–166.221) |
| 4099 / 2 | 53.933 (53.677–54.129) | 55.630 (45.813–76.927) | 43.225 (43.095–43.566) | 22.884 (20.912–23.155) |
| 16385 / 0 | 247.163 (245.512–250.350) | 221.007 (218.444–225.870) | 242.787 (241.855–245.650) | 175.435 (174.063–177.408) |
| 16385 / 1 | 349.932 (348.006–356.610) | 968.544 (959.093–990.886) | 247.243 (246.222–249.747) | 654.208 (652.816–658.404) |
| 16385 / 2 | 217.551 (216.886–218.864) | 112.654 (111.092–114.312) | 175.776 (174.964–178.048) | 94.372 (93.791–95.083) |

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
| 0 / 0 | 0.031 (0.031–0.033) | 0.011 (0.010–0.012) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.032 (0.031–0.033) | 0.011 (0.010–0.011) | 0.020 (0.010–0.021) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.032 (0.031–0.033) | 0.011 (0.009–0.011) | 0.020 (0.010–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.347 (0.266–0.491) | 0.101 (0.063–0.115) | 0.170 (0.140–0.201) | 0.090 (0.070–0.121) |
| 16 / 1 | 0.176 (0.158–0.191) | 0.036 (0.035–0.039) | 0.080 (0.070–0.091) | 0.040 (0.030–0.041) |
| 16 / 2 | 0.164 (0.132–0.227) | 0.043 (0.039–0.052) | 0.091 (0.080–0.101) | 0.050 (0.040–0.070) |
| 4099 / 0 | 93.540 (87.359–364.238) | 30.024 (26.882–31.191) | 31.417 (30.796–33.210) | 18.198 (17.537–18.808) |
| 4099 / 1 | 16.346 (16.217–16.617) | 5.937 (5.805–7.073) | 17.967 (16.836–18.738) | 5.999 (5.989–6.700) |
| 4099 / 2 | 15.196 (14.294–15.400) | 9.330 (8.135–11.232) | 12.499 (12.098–12.760) | 7.211 (7.030–7.361) |
| 65537 / 0 | 718.333 (710.552–731.050) | 561.589 (547.443–633.382) | 694.198 (692.715–700.707) | 523.119 (520.005–533.244) |
| 65537 / 1 | 261.491 (260.613–274.453) | 95.973 (95.343–113.492) | 272.601 (258.190–279.883) | 106.221 (98.379–107.012) |
| 65537 / 2 | 232.561 (228.534–237.285) | 155.117 (145.126–159.189) | 214.644 (213.392–215.826) | 150.518 (145.049–151.989) |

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
| 0 / 0 | 0.015 (0.015–0.017) | 0.014 (0.013–0.015) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.016 (0.015–0.016) | 0.013 (0.013–0.014) | 0.020 (0.020–0.020) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.015 (0.015–0.016) | 0.013 (0.013–0.014) | 0.020 (0.020–0.030) | 0.020 (0.020–0.021) |
| 16 / 0 | 0.586 (0.533–0.617) | 3.645 (3.429–3.743) | 0.450 (0.431–0.491) | 4.336 (4.276–4.427) |
| 16 / 1 | 0.812 (0.784–0.926) | 4.928 (4.874–4.974) | 0.701 (0.671–0.751) | 6.610 (6.500–6.750) |
| 16 / 2 | 0.797 (0.597–0.904) | 4.959 (4.907–5.015) | 0.751 (0.661–0.851) | 6.399 (6.319–6.530) |
| 513 / 0 | 11.103 (11.064–13.488) | 105.747 (104.296–127.669) | 11.197 (11.116–12.780) | 136.036 (134.803–137.567) |
| 513 / 1 | 48.614 (47.113–51.535) | 128.065 (123.617–148.843) | 32.289 (30.976–35.243) | 172.861 (169.987–177.998) |
| 513 / 2 | 18.825 (17.646–20.106) | 188.572 (187.875–197.363) | 16.135 (15.843–16.425) | 235.696 (234.725–238.860) |
| 4099 / 0 | 119.209 (117.920–139.201) | 858.721 (841.446–874.119) | 120.962 (119.610–123.376) | 1127.081 (1118.087–1159.110) |
| 4099 / 1 | 412.303 (404.911–437.266) | 1006.667 (995.769–1032.740) | 360.554 (356.298–367.975) | 1300.843 (1288.965–1317.008) |
| 4099 / 2 | 152.154 (146.981–165.842) | 1265.214 (1242.293–1329.904) | 123.066 (121.423–125.279) | 1573.085 (1568.718–1581.507) |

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
| 0 / 0 | 0.028 (0.026–0.051) | 0.062 (0.061–0.087) | 0.040 (0.030–0.050) | 0.050 (0.050–0.060) |
| 0 / 1 | 0.027 (0.027–0.051) | 0.062 (0.061–0.064) | 0.040 (0.030–0.040) | 0.050 (0.050–0.060) |
| 0 / 2 | 0.027 (0.026–0.029) | 0.062 (0.061–0.084) | 0.030 (0.030–0.040) | 0.060 (0.050–0.061) |
| 16 / 0 | 0.789 (0.726–1.202) | 0.242 (0.185–0.911) | 0.821 (0.761–1.042) | 0.311 (0.220–0.912) |
| 16 / 1 | 1.538 (1.152–1.582) | 0.728 (0.685–0.818) | 1.201 (1.182–1.212) | 0.781 (0.771–0.801) |
| 16 / 2 | 0.827 (0.753–0.873) | 0.273 (0.239–0.334) | 0.822 (0.802–0.861) | 0.381 (0.361–0.431) |
| 4099 / 0 | 148.362 (146.622–166.561) | 50.756 (48.439–52.803) | 148.214 (146.391–151.318) | 34.822 (31.007–36.475) |
| 4099 / 1 | 244.310 (237.614–253.326) | 155.890 (154.987–160.847) | 252.411 (250.267–253.773) | 218.229 (201.244–245.801) |
| 4099 / 2 | 100.374 (99.296–101.584) | 97.758 (96.148–99.666) | 98.879 (95.544–103.145) | 83.767 (81.463–88.394) |
| 16385 / 0 | 632.102 (616.029–666.324) | 236.498 (224.809–282.610) | 633.446 (630.863–639.776) | 198.630 (191.940–202.626) |
| 16385 / 1 | 1083.299 (1075.751–1121.616) | 648.789 (642.120–659.458) | 1121.713 (1110.386–1129.254) | 816.502 (813.618–823.243) |
| 16385 / 2 | 402.321 (396.902–410.932) | 387.285 (378.215–391.890) | 389.258 (386.613–391.311) | 367.384 (360.033–373.274) |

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
| 0 / 0 | 0.016 (0.015–0.016) | 0.015 (0.013–0.023) | 0.020 (0.020–0.031) | 0.030 (0.020–0.030) |
| 0 / 1 | 0.016 (0.015–0.017) | 0.014 (0.013–0.014) | 0.020 (0.020–0.020) | 0.030 (0.020–0.040) |
| 0 / 2 | 0.016 (0.015–0.017) | 0.014 (0.013–0.015) | 0.020 (0.020–0.020) | 0.030 (0.020–0.030) |
| 16 / 0 | 0.531 (0.476–0.582) | 0.171 (0.141–0.216) | 0.491 (0.471–0.551) | 0.150 (0.111–0.260) |
| 16 / 1 | 0.474 (0.458–0.511) | 0.211 (0.192–0.244) | 0.450 (0.430–0.491) | 0.191 (0.160–0.210) |
| 16 / 2 | 1.004 (0.847–1.073) | 0.291 (0.218–0.311) | 0.911 (0.802–1.021) | 0.301 (0.210–0.351) |
| 513 / 0 | 14.145 (13.781–15.098) | 4.385 (4.166–4.658) | 13.310 (13.180–15.673) | 3.185 (3.004–3.706) |
| 513 / 1 | 12.807 (12.754–13.829) | 3.386 (3.365–3.487) | 11.748 (11.707–11.758) | 2.223 (2.193–2.243) |
| 513 / 2 | 43.546 (41.112–44.475) | 14.588 (13.695–19.378) | 34.752 (33.320–36.415) | 10.195 (9.985–10.987) |
| 8193 / 0 | 249.334 (243.648–258.793) | 147.560 (92.797–155.134) | 223.477 (219.021–227.604) | 85.900 (76.445–87.732) |
| 8193 / 1 | 266.711 (263.343–276.660) | 134.969 (134.123–137.277) | 234.224 (233.042–235.055) | 61.733 (61.442–63.005) |
| 8193 / 2 | 749.165 (738.946–796.321) | 305.165 (299.804–313.218) | 719.086 (701.238–725.845) | 316.938 (314.635–319.152) |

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
and hosts. At 8193 vertices native medians were higher on AMD
and lower on Intel. The substantial Intel reference spread and
different rankings preclude a general speed claim.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.016 (0.015–0.017) | 0.025 (0.024–0.029) | 0.041 (0.040–0.050) | 0.020 (0.010–0.021) |
| 0 / 1 | 0.016 (0.015–0.017) | 0.025 (0.023–0.026) | 0.040 (0.040–0.050) | 0.020 (0.010–0.021) |
| 0 / 2 | 0.016 (0.015–0.017) | 0.025 (0.024–0.027) | 0.050 (0.040–0.050) | 0.020 (0.010–0.020) |
| 16 / 0 | 0.608 (0.518–0.674) | 0.469 (0.364–0.539) | 0.551 (0.501–0.781) | 0.220 (0.181–0.321) |
| 16 / 1 | 0.539 (0.475–0.561) | 0.409 (0.402–0.420) | 0.461 (0.451–0.530) | 0.170 (0.170–0.171) |
| 16 / 2 | 1.016 (0.889–1.190) | 0.974 (0.774–1.268) | 0.971 (0.861–1.062) | 0.521 (0.401–1.232) |
| 513 / 0 | 14.040 (13.661–191.767) | 14.753 (14.235–18.554) | 13.891 (13.571–14.051) | 4.997 (4.867–5.609) |
| 513 / 1 | 12.900 (12.782–14.015) | 11.205 (10.172–11.387) | 12.129 (12.078–12.189) | 4.016 (3.986–4.036) |
| 513 / 2 | 44.536 (41.090–49.586) | 56.658 (52.148–58.384) | 35.734 (34.492–39.009) | 15.263 (14.441–16.034) |
| 8193 / 0 | 255.157 (249.138–270.341) | 569.574 (364.719–587.867) | 231.289 (228.445–243.317) | 107.031 (93.732–110.037) |
| 8193 / 1 | 275.642 (269.349–288.244) | 414.519 (410.874–486.919) | 240.393 (240.042–241.865) | 98.849 (90.076–105.249) |
| 8193 / 2 | 754.171 (749.925–804.943) | 1202.535 (944.214–1264.138) | 741.360 (733.026–745.075) | 425.392 (411.932–465.172) |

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
108 timing keys. At 8193 vertices native medians were higher in
all three families on both hosts. Ordering and validating a
permutation affect the end-to-end choice of coloring strategy.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.033 (0.032–0.034) | 0.011 (0.010–0.012) | 0.040 (0.040–0.050) | 0.020 (0.010–0.020) |
| 0 / 1 | 0.033 (0.032–0.034) | 0.011 (0.010–0.011) | 0.040 (0.040–0.051) | 0.020 (0.010–0.020) |
| 0 / 2 | 0.034 (0.032–0.036) | 0.011 (0.010–0.012) | 0.040 (0.040–0.050) | 0.020 (0.020–0.020) |
| 16 / 0 | 0.397 (0.360–0.525) | 0.051 (0.036–0.089) | 0.180 (0.160–0.290) | 0.070 (0.040–0.170) |
| 16 / 1 | 0.353 (0.316–0.466) | 0.029 (0.028–0.040) | 0.161 (0.150–0.200) | 0.040 (0.030–0.051) |
| 16 / 2 | 0.716 (0.534–1.060) | 0.088 (0.074–0.110) | 0.310 (0.260–0.441) | 0.110 (0.090–0.190) |
| 513 / 0 | 4.229 (4.101–11.855) | 1.644 (1.549–1.853) | 4.257 (4.136–5.188) | 1.092 (1.032–1.162) |
| 513 / 1 | 3.360 (3.048–4.189) | 0.726 (0.670–0.756) | 3.616 (3.535–223.307) | 0.731 (0.721–0.741) |
| 513 / 2 | 18.315 (17.623–19.463) | 7.329 (6.829–8.666) | 9.544 (9.164–10.827) | 4.026 (3.796–4.477) |
| 8193 / 0 | 81.987 (80.110–94.457) | 67.777 (33.419–71.429) | 81.524 (78.739–95.014) | 28.103 (25.037–33.731) |
| 8193 / 1 | 96.076 (95.335–100.258) | 53.928 (49.300–59.619) | 105.149 (104.267–106.711) | 20.380 (20.180–21.683) |
| 8193 / 2 | 359.608 (355.260–392.980) | 168.734 (162.894–177.925) | 384.711 (379.203–437.270) | 168.614 (167.222–177.288) |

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
| 0 / 0 | 0.018 (0.018–0.028) | 0.020 (0.017–0.043) | 0.020 (0.010–0.021) | 0.030 (0.020–0.030) |
| 0 / 1 | 0.018 (0.017–0.019) | 0.019 (0.017–0.039) | 0.020 (0.020–0.020) | 0.030 (0.020–0.031) |
| 0 / 2 | 0.018 (0.017–0.018) | 0.019 (0.018–0.019) | 0.020 (0.010–0.020) | 0.030 (0.020–0.031) |
| 6 / 0 | 0.495 (0.296–0.610) | 0.195 (0.112–0.304) | 0.391 (0.200–0.530) | 0.260 (0.090–0.381) |
| 6 / 1 | 0.623 (0.424–0.776) | 0.359 (0.223–0.605) | 0.551 (0.461–3.345) | 0.381 (0.230–0.641) |
| 6 / 2 | 0.738 (0.699–0.775) | 0.376 (0.361–0.408) | 0.571 (0.551–0.631) | 0.411 (0.410–0.421) |
| 12 / 0 | 1.042 (0.751–1.954) | 0.670 (0.337–1.039) | 0.881 (0.641–1.332) | 0.781 (0.431–1.012) |
| 12 / 1 | 2.950 (2.133–6.021) | 3.468 (2.643–7.432) | 2.113 (1.583–2.785) | 3.085 (2.213–6.099) |
| 12 / 2 | 7.055 (6.930–7.166) | 7.023 (6.984–7.194) | 6.430 (6.379–6.519) | 7.201 (7.190–7.291) |
| 21 / 0 | 2.227 (1.207–4.266) | 2.519 (1.180–6.951) | 2.043 (1.102–3.295) | 1.823 (0.981–4.868) |
| 21 / 1 | 14.431 (11.880–20.846) | 40.625 (28.860–61.472) | 9.725 (8.112–12.819) | 29.535 (23.024–42.494) |
| 21 / 2 | 195.994 (191.938–219.615) | 313.608 (296.734–345.186) | 210.448 (195.044–416.258) | 324.580 (323.638–335.516) |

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
| 0 / 0 | 0.048 (0.046–0.050) | 0.045 (0.043–0.090) | 0.050 (0.040–0.051) | 0.030 (0.030–0.031) |
| 0 / 1 | 0.047 (0.045–0.049) | 0.045 (0.043–0.080) | 0.050 (0.040–0.051) | 0.030 (0.030–0.031) |
| 0 / 2 | 0.047 (0.045–0.048) | 0.045 (0.043–0.047) | 0.050 (0.040–0.051) | 0.030 (0.020–0.030) |
| 16 / 0 | 8.613 (8.050–8.836) | 5.775 (5.525–6.774) | 6.379 (5.939–6.860) | 3.054 (2.935–3.486) |
| 16 / 1 | 5.419 (4.772–6.867) | 4.470 (4.112–5.044) | 4.106 (3.455–5.047) | 2.254 (2.003–2.734) |
| 16 / 2 | 7.323 (6.924–8.661) | 5.362 (4.797–6.242) | 6.049 (5.669–6.380) | 2.994 (2.844–3.095) |
| 65 / 0 | 117.321 (114.427–119.126) | 84.429 (83.551–90.410) | 42.804 (42.544–43.025) | 43.576 (42.845–44.477) |
| 65 / 1 | 65.092 (60.031–74.888) | 57.149 (53.303–63.449) | 25.879 (23.766–241.083) | 29.124 (27.832–32.309) |
| 65 / 2 | 89.466 (86.290–93.217) | 74.960 (70.581–80.708) | 36.595 (35.784–36.846) | 39.480 (38.328–40.120) |
| 161 / 0 | 566.338 (543.620–570.037) | 486.483 (453.712–501.502) | 252.891 (246.653–257.108) | 248.005 (241.795–254.834) |
| 161 / 1 | 299.880 (273.412–311.347) | 290.347 (278.700–311.480) | 138.629 (126.731–146.761) | 157.648 (144.528–165.429) |
| 161 / 2 | 467.505 (463.036–473.613) | 406.421 (402.865–449.556) | 222.896 (221.504–225.711) | 228.405 (224.980–236.517) |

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
both machines. The AMD path run included a high outlier. Only
the reciprocal measure uses the reference centrality primitive
directly. The additional measures include adapter costs.

| n / case | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| 0 / 0 | 0.016 (0.015–0.017) | 0.012 (0.011–0.021) | 0.020 (0.020–0.021) | 0.020 (0.020–0.020) |
| 0 / 1 | 0.016 (0.015–0.017) | 0.012 (0.011–0.013) | 0.020 (0.020–0.030) | 0.020 (0.020–0.020) |
| 0 / 2 | 0.016 (0.015–0.016) | 0.012 (0.012–0.012) | 0.020 (0.020–0.020) | 0.020 (0.010–0.020) |
| 16 / 0 | 1.454 (1.388–1.858) | 1.863 (1.803–2.042) | 1.463 (1.352–1.672) | 2.043 (1.983–2.113) |
| 16 / 1 | 1.047 (0.842–1.318) | 1.369 (1.241–1.657) | 1.081 (0.882–1.232) | 1.623 (1.432–1.993) |
| 16 / 2 | 1.284 (1.188–1.508) | 1.731 (1.601–1.860) | 1.362 (1.272–1.462) | 1.883 (1.783–1.993) |
| 65 / 0 | 19.434 (18.116–21.529) | 25.060 (24.546–25.649) | 16.765 (16.195–16.996) | 25.058 (23.656–25.398) |
| 65 / 1 | 10.502 (9.286–11.474) | 15.864 (14.844–17.160) | 8.623 (8.032–10.035) | 16.405 (15.713–17.787) |
| 65 / 2 | 14.447 (13.902–14.814) | 20.535 (19.769–21.413) | 14.623 (14.191–15.213) | 22.845 (22.423–23.115) |
| 161 / 0 | 96.897 (95.652–101.739) | 124.817 (123.889–127.820) | 88.914 (87.432–305.661) | 132.740 (131.709–133.762) |
| 161 / 1 | 52.630 (46.687–56.413) | 81.381 (74.126–85.582) | 43.336 (37.897–47.111) | 82.715 (76.746–88.724) |
| 161 / 2 | 74.585 (73.482–76.539) | 110.262 (108.403–124.425) | 80.681 (79.130–82.575) | 124.629 (123.977–126.441) |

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
a constant.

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
