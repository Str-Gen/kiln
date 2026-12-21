# CPU algorithm measurements

Read the API and bounds in the component docs. These measurements guide
implementation choices on two Linux x86-64 systems. They do not establish
asymptotic bounds or predict performance on other processors.

## Protocol

Build separately from the same sources and `pixi.lock` with Pixi 0.85.0
and Mojo 1.3.0 (421b1046). The installed compiler selects the CPU target.
Check source hashes on transfer, including examples, tests, benchmarks,
manifest and lockfile. Build a consumer independently with `-I build`
after `pixi run --locked build`. Run the [Boost traces](references.md)
before timing. Keep C++ outside the package and native test suite.

| System | Linux CPU | ISA used for C++ | g++ |
|---|---|---|---|
| Intel Core Ultra 7 255H | 3, performance core, no SMT | x86-64-v3 (AVX2) | 16.2.1 |
| AMD Ryzen Threadripper PRO 9955WX | 3, SMT sibling 19 | x86-64-v4 (AVX-512) | 13.3.0 |

Use one thread per run unless specified. Check load before starting and
serialize all Intel builds, tests and timings under the same user lock.
Frequency, scheduling and sibling activity are uncontrolled. The absolute
times can change markedly between runs. ARM64 Linux and Apple Silicon
remain unverified. The current Pixi platform is linux-64.

For example, in the project root on Intel, take the lock in a subshell
around the entire comparison. On AMD omit the lock and use x86-64-v4.
Set `name` to the benchmark file stem. The external runner is local to
`sources/` and follows the corresponding reproduction protocol.

```bash
(
  set -e
  flock -n 9
  name=scan
  mkdir -p build "profiling/$name"
  pixi run --locked mojo build -O3 -I src "benchmarks/$name.mojo" -o build/bench
  includes=()
  for d in sources/boost/libs/{*,numeric/*}/include; do includes+=("-I$d"); done
  g++ -std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off "${includes[@]}" \
      -I sources "sources/$name/compare.cpp" -o build/boost
  taskset -c 3 build/bench >"profiling/$name/mojo.csv"
  taskset -c 3 build/boost bench >"profiling/$name/boost.csv"
) 9>"$HOME/.kiln-cpu.lock"
```

The [native timer](../benchmarks/timing.mojo) reports nanoseconds per
call over two discarded warmup batches and seven recorded batches using
`perf_counter_ns`. C++ uses `steady_clock`. Each CSV row gives workload,
size, variant, zero-based sample, iterations, ns per call and checksum.
Use the median and median absolute deviation (MAD, unscaled) of those seven
batch averages. Tables give median ± MAD rounded for display. Inputs are
prepared outside the timer. Results are consumed inside it using checksums
and compiler barriers (`keep` / `black_box` and an opaque memory use in
C++). Check exact results separately. Unless specified, the deterministic
generator starts with UInt64 state 20261221 and advances before each draw
by `s = s * 6364136223846793005 + 1442695040888963407` modulo 2⁶⁴.

## Integer scans

[Native driver](../benchmarks/scan.mojo) and [contract](scan.md).
For n in 0, 3, 8, 17, 257, 65539, 8388611 reset the generator and take
n+1 draws, mapping each high byte to its value minus 128. Skip the first
word. Use seed 9 for both modes. Charge each call for allocating, writing
and releasing n signed 64-bit results. Consume result i mod n on iteration
i, or zero when empty. Use max(2, min(50000, floor(1048576 / max(1,n))))
iterations per batch. Boost uses the superproject Algorithm iterator
overloads and a fresh uninitialized `new int64_t[n]` array with RAII.
Allocator and page reuse differences are included, particularly for the
64 MiB buffers. These are end-to-end costs, unsuitable for attributing
differences between languages to the scan loop alone.

The ordered column is the original generic fold. Scalar uses the block
kernel's direct stores with width one. Native uses four Int lanes on Intel
and eight on AMD. The driver also measures explicit widths two and four.
All corresponding checksums agreed, including Boost.

| CPU | Mode | n | Unit | Ordered | Scalar | Native | Boost |
|---|---|---:|---|---:|---:|---:|---:|
| Intel | inclusive | 17 | ns | 17.51 ± .03 | 15.36 ± .05 | 13.74 ± .06 | 16.71 ± .02 |
| Intel | exclusive | 17 | ns | 16.02 ± .09 | 15.38 ± .04 | 13.97 ± .05 | 17.16 ± .01 |
| Intel | inclusive | 65539 | µs | 13.60 ± .03 | 13.16 ± .03 | 9.43 ± .03 | 29.04 ± .05 |
| Intel | exclusive | 65539 | µs | 13.67 ± .02 | 13.29 ± .22 | 10.57 ± .01 | 28.78 ± .02 |
| Intel | inclusive | 8388611 | ms | 7.13 ± .10 | 7.21 ± .04 | 7.04 ± .11 | 13.36 ± .04 |
| Intel | exclusive | 8388611 | ms | 6.83 ± .02 | 6.85 ± .01 | 7.14 ± .10 | 12.48 ± .11 |
| AMD | inclusive | 17 | ns | 17.76 ± .04 | 16.56 ± .02 | 15.23 ± .03 | 9.12 ± .03 |
| AMD | exclusive | 17 | ns | 17.38 ± .02 | 16.57 ± .02 | 15.28 ± .04 | 9.22 ± .05 |
| AMD | inclusive | 65539 | µs | 16.68 ± .03 | 12.42 ± .01 | 7.84 ± .05 | 12.40 ± .01 |
| AMD | exclusive | 65539 | µs | 16.64 ± .01 | 12.73 ± .02 | 7.81 ± .02 | 12.64 ± .01 |
| AMD | inclusive | 8388611 | ms | 3.496 ± .008 | 3.476 ± .004 | 3.400 ± .002 | 13.81 ± .07 |
| AMD | exclusive | 8388611 | ms | 3.461 ± .002 | 3.449 ± .004 | 3.409 ± .004 | 13.99 ± .02 |

Inspect `objdump -d -C build/bench` at `scan::_run` for the chosen width.
Intel emitted YMM permutes, blends and `vpaddq`. AMD used ZMM `valignq`
and `vpaddq`. Keeping the carry broadcast removed an extraction and
rebroadcast through a general register seen in the initial Intel loop.
Both systems favored SIMD at 65539 elements. Large-array gains were small
and Intel exclusive regressed by about 5% versus ordered, so the public
default remains scalar. The optional width permits workload-specific use.

## Integer sort

[Contract](integer-sort.md) and [external comparison](references.md#boostsort-integer-keys).
The [record driver](../benchmarks/integer_sort.mojo) sorts two UInt32 fields
by the first. For n in 17, 257, 65539, 1048579 use modes 0, 1, 2 of the trace
(uniform, skew, sorted). Each batch starts with clamp(floor(262144/n), 1, 8192)
independent identical copies laid out contiguously. Time sorting each slice
once, including scratch, and sum keys at i mod n on iteration i. Restore
inputs outside timing. For Boost time the same two iterator algorithms as in
the trace. Spreadsort can switch to comparison sorting on small inputs.
Only Kiln, Mojo stable and Boost flat stable preserve ties. The unstable
algorithms are separate ordering and permutation baselines.

| CPU | Workload | n | Unit | Kiln | Mojo stable | Mojo unstable | Boost flat stable | Boost spreadsort |
|---|---|---:|---|---:|---:|---:|---:|---:|
| Intel | uniform | 17 | ns | 133.2 ± 0.6 | 70.9 ± 7.6 | 42.3 ± 4.9 | 170.5 ± 0.9 | 35.1 ± 0.1 |
| Intel | uniform | 65539 | µs | 396.9 ± 0.4 | 1794.8 ± 13.1 | 2584.7 ± 25.1 | 2900.9 ± 16.0 | 1027.0 ± 2.0 |
| Intel | uniform | 1048579 | ms | 17.12 ± 0.68 | 82.73 ± 0.26 | 111.90 ± 0.50 | 59.93 ± 0.31 | 28.83 ± 0.37 |
| Intel | skew | 1048579 | ms | 19.73 ± 0.05 | 28.38 ± 0.24 | 2.14 ± 0.01 | 15.68 ± 0.09 | 14.53 ± 0.05 |
| Intel | sorted | 1048579 | ms | 1.49 ± 0.01 | 18.60 ± 0.33 | 3.90 ± 0.05 | 0.56 ± 0.03 | 0.48 ± 0.01 |
| AMD | uniform | 17 | ns | 35.3 ± 0.035 | 26.8 ± 0.1 | 25.1 ± 0.2 | 270.3 ± 0.9 | 28.7 ± 0.023 |
| AMD | uniform | 65539 | µs | 206.3 ± 0.1 | 1677.8 ± 1.1 | 2335.1 ± 6.6 | 2678.5 ± 1.5 | 980.0 ± 1.4 |
| AMD | uniform | 1048579 | ms | 4.75 ± 0.05 | 32.93 ± 0.04 | 46.17 ± 0.17 | 56.90 ± 0.03 | 27.55 ± 0.03 |
| AMD | skew | 1048579 | ms | 4.44 ± 0.01 | 26.16 ± 0.0038 | 1.94 ± 0.0027 | 7.60 ± 0.0039 | 5.06 ± 0.0022 |
| AMD | sorted | 1048579 | ms | 0.79 ± 0.00061 | 16.74 ± 0.01 | 3.46 ± 0.01 | 0.20 ± 0.000060 | 0.20 ± 0.0012 |

[Primitive driver](../benchmarks/integer_sort_values.mojo). Build as above
with `name=integer_sort_values` and run on CPUs 0–3 for every worker budget
(four Intel performance cores or four separate AMD cores). Use the same
first two distributions and batch sizes, with n in 17, 65539, 262147,
524303, 1048579, 4194307. Sort plain UInt32 values and consume the middle value.
Check output against stdlib sort outside timing. Width is one or the target
width (Intel 8, AMD 16). Budgets count the caller. Through n=262147 all modes
are serial. With 524303 values the full four-worker budget is eligible.

| CPU | Workload | n | Unit | 1 worker | SIMD, 1 | Up to 2 | Up to 4 | SIMD, up to 4 |
|---|---|---:|---|---:|---:|---:|---:|---:|
| Intel | uniform | 65539 | µs | 230.8 ± 0.9 | 219.0 ± 1.1 | 232.1 ± 1.3 | 232.9 ± 2.8 | 221.9 ± 3.9 |
| Intel | uniform | 262147 | µs | 1182.0 ± 8.6 | 1124.2 ± 3.7 | 1182.1 ± 11.6 | 1190.0 ± 21.6 | 1139.2 ± 16.8 |
| Intel | uniform | 524303 | ms | 2.13 ± 0.01 | 2.02 ± 0.01 | 3.97 ± 0.54 | 1.99 ± 0.11 | 1.43 ± 0.09 |
| Intel | uniform | 1048579 | ms | 4.00 ± 0.01 | 3.79 ± 0.0029 | 2.97 ± 0.34 | 3.35 ± 0.45 | 1.47 ± 0.07 |
| Intel | uniform | 4194307 | ms | 36.49 ± 1.22 | 34.35 ± 0.50 | 22.61 ± 0.67 | 17.09 ± 0.88 | 9.05 ± 1.29 |
| Intel | skew | 1048579 | ms | 7.68 ± 0.0035 | 6.94 ± 0.02 | 5.99 ± 0.06 | 5.42 ± 0.33 | 5.35 ± 0.62 |
| Intel | skew | 4194307 | ms | 68.20 ± 0.25 | 61.80 ± 0.08 | 51.31 ± 0.06 | 30.54 ± 4.29 | 18.02 ± 4.83 |
| AMD | uniform | 65539 | µs | 145.4 ± 0.2 | 146.9 ± 0.3 | 145.2 ± 0.4 | 145.1 ± 0.2 | 146.9 ± 0.7 |
| AMD | uniform | 262147 | µs | 602.9 ± 0.9 | 643.9 ± 1.5 | 605.1 ± 0.9 | 603.8 ± 1.3 | 640.4 ± 4.0 |
| AMD | uniform | 524303 | ms | 1.23 ± 0.00059 | 1.30 ± 0.0046 | 0.69 ± 0.02 | 0.36 ± 0.0035 | 0.39 ± 0.01 |
| AMD | uniform | 1048579 | ms | 2.37 ± 0.00086 | 2.60 ± 0.01 | 1.28 ± 0.0044 | 0.65 ± 0.00097 | 0.70 ± 0.0035 |
| AMD | uniform | 4194307 | ms | 10.75 ± 0.10 | 11.62 ± 0.10 | 6.24 ± 0.16 | 4.27 ± 0.32 | 4.41 ± 0.18 |
| AMD | skew | 1048579 | ms | 3.94 ± 0.0011 | 3.86 ± 0.0039 | 2.17 ± 0.02 | 1.33 ± 0.18 | 1.71 ± 0.11 |
| AMD | skew | 4194307 | ms | 15.87 ± 0.01 | 15.44 ± 0.01 | 9.28 ± 0.19 | 5.65 ± 0.26 | 5.99 ± 0.20 |

For the isolated operations below, use separate buffers of n+1 signed
Int32 inputs and n UInt32 keys and outputs. Skip the first input after
generating n+1 draws, using the same two modes (0 uniform, 1 skew). Test
n in 17, 65539, 1048579. Use max(3, min(8192, floor(4194304/n))) calls
per batch and CPU 3. Measure these loops separately in Mojo at widths
one and target with scalar tails, checking every output before timing.

* **norm** bitcasts signed inputs, flips the sign bit and writes all keys.
* **hist** starts 256 Int counters at zero, extracts the high byte of
  each normalized key and increments one counter per lane in order.
* **scatter** copies the 256 exclusive offsets prepared from hist and
  writes keys using the same digits, advancing one cursor per lane.

Pass input through `black_box`, retain output with `keep` and sum the
output at i mod n or counter at i mod 256. These isolated high-byte loops
help diagnose conflicts. The serial full sort fuses counts for all bytes
and the projected sort also moves payloads.

| CPU | Workload | n | Unit | Scalar | SIMD |
|---|---|---:|---|---:|---:|
| Intel | norm0 | 1048579 | µs | 414.4 ± 1.0 | 391.1 ± 0.5 |
| Intel | hist0 | 1048579 | µs | 597.7 ± 0.5 | 522.4 ± 0.8 |
| Intel | scatter0 | 1048579 | µs | 2950.2 ± 1.7 | 1638.8 ± 0.8 |
| Intel | norm1 | 1048579 | µs | 409.8 ± 1.2 | 392.0 ± 0.8 |
| Intel | hist1 | 1048579 | µs | 2778.7 ± 1.7 | 2790.8 ± 0.7 |
| Intel | scatter1 | 1048579 | µs | 2939.4 ± 2.0 | 3344.4 ± 1.9 |
| AMD | norm0 | 1048579 | µs | 194.4 ± 0.2 | 49.8 ± 0.043 |
| AMD | hist0 | 1048579 | µs | 211.0 ± 0.3 | 187.8 ± 0.4 |
| AMD | scatter0 | 1048579 | µs | 1611.6 ± 0.3 | 510.6 ± 0.2 |
| AMD | norm1 | 1048579 | µs | 194.4 ± 0.2 | 61.7 ± 0.1 |
| AMD | hist1 | 1048579 | µs | 1297.6 ± 0.1 | 1300.2 ± 1.2 |
| AMD | scatter1 | 1048579 | µs | 1788.8 ± 2.5 | 1501.6 ± 1.4 |

All checksums agreed. For large uniform projected records radix sorting
beats both stable comparison sorts here. Insertion on 17 rows trails
Mojo stable, and the skewed Intel case trails Boost flat stable. Sorted
rows still need n projections, n cached keys and histogram updates.
Both Boost sorts exploit order cheaply. On primitives, repeated digits
make cursor increments dependent even with SIMD. The isolated gains on
uniform digits do not reliably carry over to the full sort. On AMD,
native width slows large uniform serial inputs by about 8–10%. Both
width and worker count therefore default to one.

The crossover experiment used the primitive driver with four warmups
and 17 samples, replacing the sizes by 131071, 262147, 524303, 786433
and 1048579. With just the 131072 minimum block size, two workers at
262147 uniform keys took 1963 ± 225 µs against 1173 ± 8 serial on Intel,
505 ± 70 against 615 ± 1 on AMD. The released path also requires at least
524288 values. This avoids launching tasks at the smaller size.

There is no sharp crossover. At 524303 uniform values the Intel two-worker
median was 1658 ± 376 µs in that probe and 3970 µs in the main run.
Repeating the 17-sample probe with the new cutoff on CPUs 2–3 and then
0–3 gave 4293 ± 125 and 3836 ± 480 µs respectively, with corresponding
serial times of 4652 ± 6 and 4693 ± 14 µs. Even the serial measurement
varied by over 2× between runs. On AMD the same repeats gave 1051 ± 199
and 697 ± 26 µs against 1219 ± 1 and 1197 ± 2 µs. Load averages around
the main runs were 1.8 on Intel and 2.0 on AMD. Scheduling, shared
resources, runtime wakeup and frequency changes remain possible sources
of variation. Benchmark with the intended affinity and budget before
enabling workers. The benefit at four million keys on both systems
supports offering the option.

## Streaming statistics

[Driver](../benchmarks/statistics.mojo), [order and error policy](statistics.md)
and [accuracy comparison](references.md#boostaccumulators-streaming-moments).
Add `--fp-mode contract=off` to the Mojo build. Use modes 1 and 2 of the
trace for n in 1, 7, 17, 257, 65539, 1048579. Time a fresh summary, all
ingestion, a mean and a population variance. Keep both floating results
live and sum counts. Use clamp(floor(1048576/n), 2, 32768) iterations.
Single feeds one value per call. Bulk 1 preserves input order using a
single working copy. The driver also measures widths 2, 4 and native
(4 on Intel, 8 on AMD). Boost feeds the matching immediate accumulator
one value at a time. Boost does not include Kiln's state validity and
overflow checks.

The last column times only recombination of previously computed
summaries. Prepare ordered contiguous groups of 256 with a short last
group, and merge from left to right. For g groups, run
clamp(floor(16384/g), 2, 32768) iterations. The input list and these
g summaries are outside the timer. Kiln's state is one Int and three
Float64 values. The SIMD path additionally uses one such summary per
lane and a constant number of vectors. No operation allocates per sample.
Count checksums agreed. Full numerical checks ran separately.

| CPU | Workload | n | Unit | Single | Bulk 1 | Bulk 2 | Native | Boost | Merge only |
|---|---|---:|---|---:|---:|---:|---:|---:|---:|
| Intel | mixed | 1 | ns | 16.9 ± 0.027 | 17.5 ± 0.040 | 14.6 ± 1.1 | 8.0 ± 0.022 | 2.9 ± 0.0072 | 8.6 ± 0.0090 |
| Intel | mixed | 7 | ns | 32.5 ± 0.011 | 11.7 ± 0.0098 | 14.9 ± 0.016 | 20.8 ± 0.042 | 32.4 ± 0.2 | 6.5 ± 0.0011 |
| Intel | mixed | 17 | ns | 77.0 ± 0.1 | 23.7 ± 0.012 | 22.4 ± 0.0086 | 23.2 ± 0.1 | 91.3 ± 0.025 | 6.5 ± 0.0022 |
| Intel | mixed | 257 | ns | 1407.0 ± 302.8 | 916.8 ± 1.0 | 509.3 ± 0.5 | 278.5 ± 0.3 | 2160.2 ± 0.6 | 31.1 ± 0.022 |
| Intel | mixed | 65539 | µs | 627.21 ± 0.92 | 243.97 ± 0.20 | 125.78 ± 0.26 | 62.82 ± 0.01 | 567.23 ± 0.38 | 3.25 ± 0.0013 |
| Intel | mixed | 1048579 | ms | 10.418 ± 0.078 | 3.905 ± 0.003 | 2.011 ± 0.002 | 1.005 ± 0.00038 | 9.083 ± 0.013 | 0.052 ± 0.000030 |
| Intel | shifted | 1048579 | ms | 10.408 ± 0.039 | 3.905 ± 0.001 | 2.012 ± 0.001 | 1.006 ± 0.001 | 9.078 ± 0.004 | 0.052 ± 0.000028 |
| AMD | mixed | 1 | ns | 6.5 ± 0.0055 | 8.4 ± 0.010 | 8.6 ± 0.031 | 8.9 ± 0.020 | 0.7 ± 0.00027 | 9.1 ± 0.0018 |
| AMD | mixed | 7 | ns | 53.6 ± 0.012 | 15.5 ± 0.017 | 20.7 ± 0.010 | 16.3 ± 0.028 | 15.2 ± 0.047 | 7.3 ± 0.0024 |
| AMD | mixed | 17 | ns | 133.9 ± 0.032 | 26.3 ± 0.0070 | 28.6 ± 0.0077 | 49.8 ± 0.0030 | 47.4 ± 0.2 | 7.3 ± 0.0037 |
| AMD | mixed | 257 | ns | 2048.8 ± 0.2 | 401.8 ± 0.5 | 221.8 ± 0.1 | 95.3 ± 0.2 | 990.4 ± 6.5 | 17.7 ± 0.0098 |
| AMD | mixed | 65539 | µs | 522.66 ± 0.02 | 104.46 ± 0.05 | 52.62 ± 0.03 | 13.23 ± 0.01 | 259.20 ± 1.66 | 2.10 ± 0.01 |
| AMD | mixed | 1048579 | ms | 8.365 ± 0.00016 | 1.679 ± 0.00022 | 0.845 ± 0.00050 | 0.214 ± 0.00040 | 4.613 ± 0.014 | 0.033 ± 0.000037 |
| AMD | shifted | 1048579 | ms | 8.365 ± 0.001 | 1.676 ± 0.001 | 0.843 ± 0.001 | 0.213 ± 0.00036 | 4.528 ± 0.024 | 0.033 ± 0.000010 |

Computing one reciprocal per step lets the division proceed independently
of the previous mean. Deferred validation of private working moments
also removes branches from the ordered loop. As a sensitivity check,
replace `d * (Float64(1) / Float64(n))` with `d / Float64(n)` and
feed each scalar tail point through the single-point helper. For
1048579 mixed observations, ordered bulk took 6.95 ± 0.004 ms on Intel
and 3.54 ± 0.001 ms on AMD, with native-width times of 1.74 ± 0.002
and 0.447 ± 0.0002 ms. Replacing just the tail helper with the ordered
batch loop on the reciprocal path reduced seven-element AMD native
time from 45.3 ± 0.04 ns to 16.3 ± 0.03 ns.

The native-width loop uses packed double multiplies (YMM and ZMM on the
respective targets). Large batches benefit on both systems. Lane and
tree setup can dominate small cases, particularly at 17 elements on AMD.
Ordered bulk remains the reproducible default. Final run load averages
were about 1.3 and 2.5. Intel timings varied appreciably between builds
and even within the 257-element single-update case. Use the local scalar
measurements alongside the vector results.

## Sorted bounds

[Driver](../benchmarks/bounds.mojo), [contract](bounds.md) and
[Boost.Range](references.md#boostrange-sorted-bounds). Create n signed
64-bit integers with value 2 floor(i/r). Hit and miss use r=1, run8
uses r=8 and long uses r=floor(n/2)+1. For each table reset the generator,
take 32768 draws and probe the value at high32(draw) mod n, adding one
only for misses. These odd probes include the insertion position at the
end. Build both arrays once, outside timing. Repeat the same queries
in order per batch. For Boost run the default overloads on a contiguous
vector with random access iterators. Time per probe includes the query
load. No search allocates storage.

Sum the returned offsets, both for a range, or the presence bits.
Compare each unique or duplicate run against its arithmetic boundaries
outside timing. Check matching sums, including both vendors and C++.
Member uses a lower bound and an equality check. Mojo member calls
`Span.binary_search_by` with the sign of the comparison. These two
columns check presence only.

| CPU | Workload | n | Unit | Lower | Boost lower | Upper | Boost upper | Member | Mojo member |
|---|---|---:|---|---:|---:|---:|---:|---:|---:|
| Intel | hit | 17 | ns | 40.3 ± 3.7 | 27.5 ± 0.1 | 17.3 ± 1.8 | 29.3 ± 0.019 | 15.3 ± 0.035 | 4.0 ± 0.0036 |
| Intel | miss | 17 | ns | 15.5 ± 0.0081 | 28.6 ± 0.019 | 15.5 ± 0.026 | 29.8 ± 0.1 | 15.6 ± 0.1 | 4.0 ± 0.0022 |
| Intel | hit | 1024 | ns | 40.8 ± 0.2 | 74.3 ± 0.1 | 41.7 ± 0.1 | 79.5 ± 0.041 | 40.7 ± 0.1 | 9.2 ± 0.0050 |
| Intel | miss | 1024 | ns | 41.0 ± 0.1 | 77.1 ± 0.1 | 41.5 ± 0.1 | 75.9 ± 0.1 | 40.4 ± 0.2 | 9.2 ± 0.0048 |
| Intel | hit | 65536 | ns | 174.1 ± 0.2 | 146.3 ± 0.2 | 172.2 ± 0.4 | 151.2 ± 0.6 | 172.2 ± 0.2 | 61.3 ± 0.023 |
| Intel | miss | 65536 | ns | 173.4 ± 0.3 | 149.4 ± 0.6 | 172.0 ± 0.3 | 150.8 ± 0.2 | 172.5 ± 0.1 | 61.3 ± 0.039 |
| Intel | hit | 4194304 | ns | 703.8 ± 2.1 | 765.2 ± 18.3 | 401.0 ± 4.4 | 770.4 ± 20.1 | 729.8 ± 23.6 | 456.2 ± 11.4 |
| Intel | miss | 4194304 | ns | 712.6 ± 3.2 | 748.8 ± 1.8 | 716.0 ± 0.5 | 751.6 ± 5.6 | 712.1 ± 11.1 | 459.3 ± 9.1 |
| AMD | hit | 17 | ns | 15.2 ± 0.1 | 11.1 ± 0.030 | 7.1 ± 0.0043 | 11.8 ± 0.1 | 14.6 ± 0.037 | 16.6 ± 0.032 |
| AMD | miss | 17 | ns | 15.6 ± 0.031 | 11.7 ± 0.024 | 7.1 ± 0.0058 | 11.8 ± 0.1 | 15.0 ± 0.1 | 16.3 ± 0.025 |
| AMD | hit | 1024 | ns | 41.3 ± 0.2 | 32.0 ± 0.0086 | 18.7 ± 0.017 | 32.2 ± 0.2 | 40.1 ± 0.1 | 36.1 ± 0.1 |
| AMD | miss | 1024 | ns | 41.0 ± 0.021 | 32.6 ± 0.0085 | 18.7 ± 0.013 | 32.1 ± 0.047 | 40.2 ± 0.2 | 36.2 ± 0.2 |
| AMD | hit | 65536 | ns | 75.7 ± 0.041 | 63.5 ± 0.028 | 52.3 ± 0.0031 | 65.0 ± 0.031 | 74.1 ± 0.1 | 81.6 ± 0.2 |
| AMD | miss | 65536 | ns | 75.5 ± 0.034 | 63.7 ± 0.043 | 52.3 ± 0.013 | 65.0 ± 0.044 | 74.2 ± 0.1 | 81.5 ± 0.1 |
| AMD | hit | 4194304 | ns | 190.5 ± 0.1 | 172.6 ± 0.4 | 212.8 ± 0.3 | 174.0 ± 0.3 | 189.7 ± 0.031 | 258.0 ± 0.5 |
| AMD | miss | 4194304 | ns | 190.6 ± 0.3 | 172.5 ± 0.2 | 212.8 ± 0.6 | 173.9 ± 0.1 | 188.8 ± 0.1 | 257.9 ± 0.5 |

Two searches is the scalar baseline. Find the lower bound and check
the candidate. If it matches, find the upper bound in the remaining
suffix. Kiln range brackets a matching run before binary search.
The largest table takes 32 MiB plus 256 KiB for the query list.

| CPU | Workload | n | Unit | Two searches | Kiln range | Boost range |
|---|---|---:|---|---:|---:|---:|
| Intel | hit | 17 | ns | 18.5 ± 0.1 | 16.4 ± 0.021 | 29.7 ± 0.1 |
| Intel | miss | 17 | ns | 17.3 ± 0.1 | 16.5 ± 0.026 | 30.9 ± 0.015 |
| Intel | run8 | 17 | ns | 10.4 ± 0.017 | 11.1 ± 0.028 | 14.5 ± 0.1 |
| Intel | long | 17 | ns | 10.2 ± 0.019 | 9.9 ± 0.0098 | 14.9 ± 0.1 |
| Intel | hit | 1024 | ns | 56.7 ± 0.2 | 41.4 ± 0.1 | 87.4 ± 0.1 |
| Intel | miss | 1024 | ns | 40.9 ± 0.1 | 41.0 ± 0.1 | 84.6 ± 0.034 |
| Intel | run8 | 1024 | ns | 81.0 ± 0.2 | 72.7 ± 0.2 | 62.7 ± 0.1 |
| Intel | long | 1024 | ns | 41.2 ± 0.042 | 43.6 ± 0.013 | 26.2 ± 0.1 |
| Intel | hit | 65536 | ns | 266.2 ± 0.9 | 174.5 ± 0.3 | 170.3 ± 1.7 |
| Intel | miss | 65536 | ns | 175.5 ± 0.1 | 174.6 ± 0.1 | 157.3 ± 0.2 |
| Intel | run8 | 65536 | ns | 235.7 ± 0.1 | 166.1 ± 0.4 | 153.0 ± 0.1 |
| Intel | long | 65536 | ns | 71.9 ± 0.1 | 73.1 ± 0.049 | 35.6 ± 0.1 |
| Intel | hit | 4194304 | ns | 904.2 ± 4.2 | 424.6 ± 28.5 | 781.9 ± 5.1 |
| Intel | miss | 4194304 | ns | 726.5 ± 6.6 | 749.0 ± 9.6 | 756.9 ± 5.4 |
| Intel | run8 | 4194304 | ns | 531.9 ± 9.2 | 419.8 ± 4.0 | 760.2 ± 3.5 |
| Intel | long | 4194304 | ns | 160.5 ± 0.013 | 125.8 ± 0.1 | 54.9 ± 0.2 |
| AMD | hit | 17 | ns | 17.1 ± 0.1 | 15.7 ± 0.1 | 11.0 ± 0.1 |
| AMD | miss | 17 | ns | 15.5 ± 0.036 | 15.9 ± 0.1 | 12.8 ± 0.034 |
| AMD | run8 | 17 | ns | 10.1 ± 0.012 | 10.6 ± 0.038 | 5.6 ± 0.1 |
| AMD | long | 17 | ns | 10.0 ± 0.028 | 10.1 ± 0.041 | 5.6 ± 0.016 |
| AMD | hit | 1024 | ns | 57.0 ± 0.1 | 40.8 ± 0.2 | 32.9 ± 0.1 |
| AMD | miss | 1024 | ns | 40.6 ± 0.1 | 39.9 ± 0.1 | 34.9 ± 0.031 |
| AMD | run8 | 1024 | ns | 45.9 ± 0.1 | 33.2 ± 0.1 | 22.8 ± 0.1 |
| AMD | long | 1024 | ns | 28.0 ± 0.0077 | 24.7 ± 0.013 | 8.4 ± 0.029 |
| AMD | hit | 65536 | ns | 130.8 ± 0.1 | 75.4 ± 0.2 | 69.4 ± 0.2 |
| AMD | miss | 65536 | ns | 74.6 ± 0.028 | 74.8 ± 0.1 | 67.8 ± 0.1 |
| AMD | run8 | 65536 | ns | 124.9 ± 0.2 | 71.4 ± 0.1 | 62.4 ± 0.1 |
| AMD | long | 65536 | ns | 57.3 ± 0.039 | 44.8 ± 0.1 | 14.5 ± 0.018 |
| AMD | hit | 4194304 | ns | 534.9 ± 0.3 | 192.5 ± 0.2 | 181.3 ± 0.1 |
| AMD | miss | 4194304 | ns | 189.5 ± 0.2 | 191.1 ± 0.2 | 179.3 ± 0.033 |
| AMD | run8 | 4194304 | ns | 511.9 ± 0.8 | 192.5 ± 0.1 | 174.9 ± 0.6 |
| AMD | long | 4194304 | ns | 96.1 ± 0.013 | 73.9 ± 0.0077 | 32.1 ± 0.033 |

An additional lower-bound experiment uses the original unique tables,
probes and iteration counts. Run the same calls on Int spans in the
following order for each of hit and miss. Check each answer with the
arithmetic model. These separate runs illustrate why the midpoint
search remains the general implementation.

* **Midpoint** is the public lower bound.
* **Power** starts with p equal to the largest power of two ≤ n. Set
  base to n−p+1 if element n−p is less than the query, otherwise zero.
  Halve p, then repeatedly advance base by p if element base+p−1
  precedes the query, halving p each iteration until zero.
* **Fixed** starts at base 0 with length n. While length exceeds one,
  take h=floor(length/2). Advance base by h if element base+h−1
  precedes the query. Subtract h from length in either case. Advance
  once more if the final candidate precedes the query.

| CPU | Workload | n | Unit | Midpoint | Power | Fixed |
|---|---|---:|---|---:|---:|---:|
| Intel | hit | 17 | ns | 43.8 ± 0.5 | 18.8 ± 0.2 | 15.2 ± 0.1 |
| Intel | hit | 1024 | ns | 40.8 ± 0.2 | 36.0 ± 0.3 | 36.5 ± 0.1 |
| Intel | hit | 65536 | ns | 78.1 ± 0.1 | 69.5 ± 0.2 | 69.2 ± 0.1 |
| Intel | hit | 4194304 | ns | 387.9 ± 2.5 | 832.2 ± 9.4 | 729.8 ± 1.2 |
| AMD | hit | 17 | ns | 15.1 ± 0.1 | 13.0 ± 0.1 | 15.0 ± 0.036 |
| AMD | hit | 1024 | ns | 41.2 ± 0.7 | 34.9 ± 0.2 | 32.9 ± 0.2 |
| AMD | hit | 65536 | ns | 75.9 ± 0.1 | 71.4 ± 0.1 | 69.0 ± 0.1 |
| AMD | hit | 4194304 | ns | 192.2 ± 0.3 | 190.3 ± 0.3 | 185.1 ± 0.2 |

Fixed-step variants reduced some small-table medians, but both had
substantial large Intel regressions in this run. Fixed can also repeat
comparisons. The conventional midpoint loop has the optimal worst-case
comparison count, simple bounds and handles expensive callbacks.

Bracketing the upper bound was useful for unique hits and short runs
on large tables. A 17-element run8 case costs roughly 0.5–0.7 ns more
per query than two searches. Long interior runs can also cost more at
1024 and 65536 on Intel. The final-element check mitigates this for
suffix runs. In a separate comparison with just the lower search and
doubling from distance one (cap at the final valid index), this check
reduced the long 65536 case from 37.8 ± 0.029 to 33.9 ± 0.0088 ns on
Intel and from 52.4 ± 0.015 to 44.8 ± 0.018 ns on AMD. Boost remained
particularly effective on long runs. Membership-only results do not
predict relative boundary search performance.

Main run load averages were about 1.5 on Intel and 2.1 on AMD. Intel
showed large run-to-run and within-run changes, especially at the
largest size. A range query can appear faster than its own first lower
search when measured in different batches. Treat those ratios cautiously.

## Selection

[Record driver](../benchmarks/selection.mojo), [API and invariants](selection.md),
[reference implementations](references.md#boostrange-selection). Work on
rows of two signed 64-bit integers. Run mode 6 of the trace (random)
at n in 17, 1025, 65539, 1048579 with k equal to 1, floor(n/2) or n−1
(one, mid and last respectively). Use ascending order. Select rank k−1,
or order the first k rows. Also run the middle case with modes 3 (saw)
and 2 (pipe) through n=65539. All trials restore independent contiguous
copies before the timer, using clamp(floor(131072/n), 1, 4096) calls per
batch. Each call processes one copy. Keep the rearranged span alive and
sum the key at k−1. Check against a full sort, including prefix order
where specified, row IDs and partition conditions. All corresponding
checksums agreed.

Kiln nth uses projected keys. Forced fallback invokes the private scalar
selector with zero budget, bypassing even the public extreme-rank scans.
Mojo partition is the pinned builtin algorithm with a field comparator.
Boost nth and Boost partial delegate through the same Range overloads as
in the trace. Use separate mutable iterator ranges on the restored copies.
The record drivers charge all internal scratch. Kiln swaps live elements
in place and uses logarithmic stack space. No record buffer or projected
key array is allocated. The stdlib quicksort uses an explicit stack.
No particular memory bound on the external implementations is assumed.

| CPU | Workload | n | Unit | Kiln nth | Forced fallback | Mojo partition | Boost nth |
|---|---|---:|---|---:|---:|---:|---:|
| Intel | random-mid | 17 | ns | 53.6 ± 1.6 | 82.9 ± 7.0 | 28.7 ± 0.2 | 21.9 ± 0.022 |
| Intel | random-mid | 1025 | µs | 1.11 ± 0.01 | 5.69 ± 0.01 | 1.76 ± 0.0038 | 2.20 ± 0.01 |
| Intel | random-mid | 65539 | µs | 419.2 ± 1.1 | 2642.2 ± 69.3 | 898.0 ± 2.2 | 640.1 ± 1.8 |
| Intel | random-one | 1048579 | ms | 1.347 ± 0.074 | 41.652 ± 0.175 | 13.328 ± 0.020 | 10.475 ± 0.021 |
| Intel | random-mid | 1048579 | ms | 16.194 ± 0.047 | 43.312 ± 0.171 | 14.136 ± 0.041 | 14.332 ± 0.028 |
| Intel | random-last | 1048579 | ms | 2.250 ± 0.098 | 43.259 ± 0.140 | 5.065 ± 0.057 | 5.321 ± 0.014 |
| AMD | random-mid | 17 | ns | 32.0 ± 0.1 | 57.6 ± 0.5 | 25.1 ± 0.1 | 10.0 ± 0.0073 |
| AMD | random-mid | 1025 | µs | 1.16 ± 0.0037 | 5.16 ± 0.01 | 1.35 ± 0.0024 | 0.64 ± 0.01 |
| AMD | random-mid | 65539 | µs | 417.8 ± 1.0 | 1185.3 ± 1.9 | 358.3 ± 2.6 | 245.8 ± 1.2 |
| AMD | random-one | 1048579 | ms | 0.304 ± 0.002 | 18.624 ± 0.051 | 5.095 ± 0.020 | 3.844 ± 0.006 |
| AMD | random-mid | 1048579 | ms | 7.230 ± 0.008 | 19.363 ± 0.030 | 5.383 ± 0.041 | 5.375 ± 0.008 |
| AMD | random-last | 1048579 | ms | 0.803 ± 0.003 | 19.477 ± 0.018 | 1.773 ± 0.004 | 1.890 ± 0.002 |

The pinned partition can repeatedly discard only one value. Its saw
and pipe runs are limited to 1025 records. The larger cases below
compare the two Kiln pivot choices and Boost.

| CPU | Workload | n | Unit | Kiln nth | Forced fallback | Boost nth |
|---|---|---:|---|---:|---:|---:|
| Intel | saw-mid | 65539 | µs | 158.3 ± 0.2 | 355.8 ± 3.0 | 122.7 ± 2.4 |
| Intel | pipe-mid | 65539 | µs | 250.5 ± 0.4 | 1402.8 ± 15.3 | 401.5 ± 14.2 |
| AMD | saw-mid | 65539 | µs | 75.8 ± 0.1 | 119.7 ± 1.9 | 28.9 ± 0.2 |
| AMD | pipe-mid | 65539 | µs | 116.2 ± 0.2 | 603.5 ± 1.6 | 170.2 ± 0.5 |

The next table requires an ordered prefix. Mojo full sort orders the
whole input and serves as a baseline for that extra work.

| CPU | Workload | n | Unit | Kiln sorted k | Boost partial | Mojo full sort |
|---|---|---:|---|---:|---:|---:|
| Intel | random-mid | 17 | ns | 30.5 ± 0.1 | 173.0 ± 0.1 | 29.5 ± 0.8 |
| Intel | random-mid | 1025 | µs | 3.64 ± 0.0049 | 21.04 ± 0.02 | 6.49 ± 0.06 |
| Intel | random-mid | 65539 | µs | 3809.0 ± 2.9 | 4564.6 ± 12.5 | 5709.2 ± 12.8 |
| Intel | random-one | 1048579 | ms | 1.451 ± 0.057 | 0.929 ± 0.007 | 114.566 ± 0.082 |
| Intel | random-mid | 1048579 | ms | 71.479 ± 0.178 | 134.860 ± 1.422 | 114.711 ± 0.185 |
| Intel | random-last | 1048579 | ms | 129.787 ± 0.175 | 86.466 ± 3.113 | 114.494 ± 0.117 |
| Intel | saw-mid | 65539 | µs | 249.7 ± 0.8 | 2917.4 ± 10.1 | 250.9 ± 7.2 |
| Intel | pipe-mid | 65539 | µs | 1403.2 ± 9.8 | 3592.3 ± 3.7 | 2267.1 ± 14.4 |
| AMD | random-mid | 17 | ns | 33.5 ± 0.012 | 61.2 ± 0.032 | 26.0 ± 0.032 |
| AMD | random-mid | 1025 | µs | 3.95 ± 0.01 | 6.03 ± 0.01 | 3.31 ± 0.01 |
| AMD | random-mid | 65539 | µs | 1671.1 ± 1.8 | 3337.1 ± 1.2 | 2307.2 ± 1.6 |
| AMD | random-one | 1048579 | ms | 0.410 ± 0.003 | 0.227 ± 0.004 | 45.790 ± 0.023 |
| AMD | random-mid | 1048579 | ms | 31.631 ± 0.022 | 72.676 ± 0.031 | 45.810 ± 0.094 |
| AMD | random-last | 1048579 | ms | 57.291 ± 0.082 | 90.016 ± 0.033 | 46.009 ± 0.078 |
| AMD | saw-mid | 65539 | µs | 120.4 ± 0.8 | 1882.5 ± 3.2 | 78.9 ± 1.4 |
| AMD | pipe-mid | 65539 | µs | 651.7 ± 5.6 | 2299.0 ± 2.1 | 1049.6 ± 2.2 |

[Primitive driver](../benchmarks/selection_values.mojo). For n in
17, 257, 65539, 1048579 select rank floor(n/2) of a signed Int span.
Use clamp(floor(262144/n), 1, 8192) copies with one extra leading Int.
Use mode 6 as uniform, its values modulo seven as few, and modes 0, 1
and 2 for sorted, reverse and pipe. Time each selection, including its
scalar tail, and sum the selected values. Check partition inequalities
and the entire sorted multiset after timing. SIMD setup keeps two
endpoint blocks plus a working vector and masks. Widths 1, 2, 4 and
native (4 Intel, 8 AMD) require no extra heap allocation.

| CPU | Workload | n | Unit | Scalar | Width 2 | Width 4 | Native |
|---|---|---:|---|---:|---:|---:|---:|
| Intel | uniform | 17 | ns | 33.4 ± 0.2 | 38.9 ± 0.1 | 42.0 ± 0.2 | 41.3 ± 0.1 |
| Intel | uniform | 257 | ns | 657.0 ± 2.2 | 700.7 ± 2.6 | 797.1 ± 25.4 | 816.0 ± 8.1 |
| Intel | uniform | 65539 | µs | 872.6 ± 0.5 | 595.2 ± 3.0 | 282.7 ± 2.7 | 270.8 ± 0.3 |
| Intel | uniform | 1048579 | ms | 15.364 ± 0.034 | 12.557 ± 0.017 | 6.564 ± 0.013 | 6.573 ± 0.010 |
| Intel | few | 1048579 | ms | 12.149 ± 0.017 | 3.276 ± 0.022 | 2.335 ± 0.004 | 2.341 ± 0.006 |
| Intel | sorted | 1048579 | ms | 0.300 ± 0.001 | 0.482 ± 0.005 | 0.480 ± 0.00038 | 0.481 ± 0.001 |
| Intel | reverse | 1048579 | ms | 0.543 ± 0.00011 | 0.618 ± 0.012 | 1.314 ± 0.002 | 1.311 ± 0.001 |
| Intel | pipe | 1048579 | ms | 3.000 ± 0.001 | 3.432 ± 0.021 | 3.860 ± 0.009 | 3.861 ± 0.007 |
| AMD | uniform | 17 | ns | 12.0 ± 0.1 | 16.4 ± 0.034 | 15.9 ± 0.0037 | 12.6 ± 0.0098 |
| AMD | uniform | 257 | ns | 312.6 ± 1.1 | 403.3 ± 0.8 | 395.8 ± 1.8 | 187.9 ± 0.6 |
| AMD | uniform | 65539 | µs | 381.5 ± 0.7 | 284.5 ± 3.3 | 75.5 ± 0.3 | 28.7 ± 0.1 |
| AMD | uniform | 1048579 | ms | 6.691 ± 0.033 | 5.727 ± 0.022 | 3.273 ± 0.006 | 1.494 ± 0.003 |
| AMD | few | 1048579 | ms | 5.188 ± 0.015 | 3.427 ± 0.017 | 2.539 ± 0.004 | 1.649 ± 0.005 |
| AMD | sorted | 1048579 | ms | 0.388 ± 0.00020 | 0.581 ± 0.002 | 0.543 ± 0.001 | 0.223 ± 0.016 |
| AMD | reverse | 1048579 | ms | 0.583 ± 0.001 | 0.561 ± 0.001 | 0.622 ± 0.020 | 0.229 ± 0.003 |
| AMD | pipe | 1048579 | ms | 1.490 ± 0.004 | 1.695 ± 0.001 | 1.859 ± 0.025 | 0.737 ± 0.027 |

The initial record implementation used first/middle/last pivots on
every fast partition, swapped every classified strict key, selected
rank k−1 for every proper nonempty prefix and used heapsort for its
ordering. With the same driver at 1048579 random records, rank zero
took 14.555 ± 0.031 ms on Intel and 6.365 ± 0.013 ms on AMD. Ordering
n−1 took 207.51 ± 0.20 ms and 98.47 ± 0.02 ms respectively. The direct
scans, sampled pivots, skipped redundant swaps and depth-limited prefix
sort reduced both costs. Full sorting still beats Kiln when almost
everything must be ordered in these tests. On large random records
the standard partition and Boost nth beat Kiln for the middle rank.
Forcing guaranteed pivots from the outset has a substantial constant
cost here.

For Int, the two-store path avoids emulating masked compression on
short vectors. In a separate build using compressed stores at all vector
widths, Intel width four at 65539 uniform values took 1226 ± 3 µs
against 897 ± 3 µs scalar. With two stores and conditional cursor
advances it took 283 ± 3 µs against 873 ± 1 µs in the main build.
The final drivers contained packed signed integer comparisons on Intel
and packed compressed stores on AMD. Large uniform and low-cardinality
inputs benefit on both targets. Intel sorted, reversed and pipe cases
and some small inputs regress. Keep the scalar default. Main load
averages were 1.0–1.3 and 0.2–0.3. As with the preceding comparisons,
frequency variation limits the precision of between-run ratios.

## Sorted sets

[Driver](../benchmarks/sorted_sets.mojo), [API](sorted-sets.md) and
[Boost sequence checks](references.md#boostrange-sorted-sets).
Use signed 64-bit integers. Each batch does
max(2,min(2048,floor(131072/max(n,1)))) calls with allocation and
destruction. Consume length and element i modulo length (zero for empty)
on iteration i. Boost uses a fresh vector with the same initial capacity
and back insertion. Tail appends and allocator behavior can differ.
For equal lengths n in 0, 17, 4099 and 65539, compare all four operations
on 2i and 3i. For these unique inputs also time the equivalent pinned
Set operation on prebuilt sets including materializing a new list and
sorting it. The costs exclude constructing or sorting either input.
The benchmark verifies every Mojo result before timing. Corresponding
checksums agree, including Boost.

For skewed intersections use n in 4099, 65539 and 1048579, ratio q given
by the workload suffix and m=floor(n/q). The left input is 2i and the
right is 2iq+(i mod 2) for stride, 2iq+(high32(draw) mod 2q) for jitter
and 2i for front. Reset the shared generator for each case. For runs use
2 floor(i/9) on the left and 2q floor(i/11) on the right. The first
nine records of each right run have matches. Validate with even-key
membership or those run counts.

The following counts come from a separate pass over these inputs with a
capturing less-than counter per operation. Read length and List capacity
before disposal. Both intersection variants give the same capacity.
The copy counter in the native tests checks one copy per result. Element
relocation during List growth and the peak coexistence of output buffers
are described in the contract.

| Workload | n | m | Merge comparisons | Gallop comparisons | Length | Capacity |
|---|---:|---:|---:|---:|---:|---:|
| union | 65539 | 65539 | 131078 | — | 109231 | 131078 |
| intersection | 65539 | 65539 | 131078 | 196616 | 21847 | 32768 |
| difference | 65539 | 65539 | 131078 | — | 43692 | 65536 |
| symmetric | 65539 | 65539 | 131078 | — | 87384 | 131072 |
| stride16 | 1048579 | 65536 | 1146865 | 819189 | 32768 | 32768 |
| stride64 | 1048579 | 16384 | 1073089 | 270321 | 8192 | 8192 |
| jitter64 | 1048579 | 16384 | 1073046 | 280207 | 8275 | 16384 |
| stride1024 | 1048579 | 1024 | 1049089 | 25065 | 512 | 512 |
| jitter1024 | 1048579 | 1024 | 1049247 | 25731 | 525 | 1024 |
| front1024 | 1048579 | 1024 | 2048 | 2048 | 1024 | 1024 |
| runs1024 | 1048579 | 1024 | 858299 | 4930 | 838 | 1024 |

| CPU | Workload | n | Unit | Merge | Mojo Set + sort | Boost |
|---|---|---:|---|---:|---:|---:|
| Intel | union | 17 | ns | 114.1 ± 1.3 | 330.2 ± 33.8 | 30.1 ± 0.1 |
| Intel | intersection | 17 | ns | 82.6 ± 0.1 | 140.4 ± 4.0 | 33.0 ± 0.022 |
| Intel | difference | 17 | ns | 71.4 ± 0.7 | 163.7 ± 2.2 | 35.6 ± 0.042 |
| Intel | symmetric | 17 | ns | 98.0 ± 0.8 | 438.3 ± 4.1 | 52.9 ± 0.042 |
| Intel | union | 65539 | µs | 55.3 ± 0.1 | 2147.7 ± 10.9 | 75.7 ± 0.5 |
| Intel | intersection | 65539 | µs | 38.2 ± 0.4 | 902.1 ± 8.2 | 26.9 ± 0.6 |
| Intel | difference | 65539 | µs | 69.6 ± 0.1 | 1389.1 ± 60.3 | 69.4 ± 0.6 |
| Intel | symmetric | 65539 | µs | 57.0 ± 0.4 | 3486.4 ± 12.8 | 403.4 ± 0.7 |
| AMD | union | 17 | ns | 44.2 ± 0.4 | 175.0 ± 1.2 | 25.1 ± 0.2 |
| AMD | intersection | 17 | ns | 66.4 ± 0.1 | 126.3 ± 0.7 | 39.2 ± 0.1 |
| AMD | difference | 17 | ns | 77.0 ± 0.049 | 152.3 ± 1.2 | 45.1 ± 0.034 |
| AMD | symmetric | 17 | ns | 92.9 ± 0.4 | 410.3 ± 1.0 | 61.1 ± 1.3 |
| AMD | union | 65539 | µs | 53.8 ± 1.7 | 2032.7 ± 7.1 | 46.9 ± 0.3 |
| AMD | intersection | 65539 | µs | 39.5 ± 0.2 | 700.2 ± 1.7 | 34.2 ± 0.7 |
| AMD | difference | 65539 | µs | 78.0 ± 0.2 | 1138.7 ± 1.8 | 71.5 ± 0.1 |
| AMD | symmetric | 65539 | µs | 63.2 ± 0.8 | 3125.5 ± 3.1 | 229.4 ± 0.4 |

| CPU | Workload | n | Unit | Merge | Gallop | Boost |
|---|---|---:|---|---:|---:|---:|
| Intel | intersection | 17 | ns | 82.6 ± 0.1 | 82.9 ± 0.3 | 33.0 ± 0.022 |
| Intel | intersection | 65539 | µs | 38.2 ± 0.4 | 89.5 ± 0.2 | 26.9 ± 0.6 |
| Intel | stride16 | 1048579 | µs | 368.1 ± 1.2 | 542.7 ± 0.5 | 343.2 ± 0.2 |
| Intel | stride64 | 1048579 | µs | 459.7 ± 3.3 | 223.3 ± 0.7 | 383.5 ± 43.7 |
| Intel | jitter64 | 1048579 | µs | 478.9 ± 1.1 | 623.2 ± 2.2 | 362.1 ± 0.1 |
| Intel | stride1024 | 1048579 | µs | 349.5 ± 0.4 | 43.0 ± 0.1 | 261.9 ± 0.1 |
| Intel | jitter1024 | 1048579 | µs | 351.2 ± 0.5 | 38.1 ± 0.4 | 260.2 ± 0.5 |
| Intel | front1024 | 1048579 | µs | 0.75 ± 0.0040 | 0.86 ± 0.0010 | 0.76 ± 0.01 |
| Intel | runs1024 | 1048579 | µs | 284.4 ± 2.0 | 6.0 ± 0.014 | 209.7 ± 0.5 |
| AMD | intersection | 17 | ns | 66.4 ± 0.1 | 76.6 ± 0.2 | 39.2 ± 0.1 |
| AMD | intersection | 65539 | µs | 39.5 ± 0.2 | 104.3 ± 0.1 | 34.2 ± 0.7 |
| AMD | stride16 | 1048579 | µs | 410.7 ± 0.2 | 511.4 ± 0.1 | 265.0 ± 0.1 |
| AMD | stride64 | 1048579 | µs | 398.1 ± 0.9 | 208.5 ± 0.2 | 217.0 ± 0.1 |
| AMD | jitter64 | 1048579 | µs | 532.6 ± 0.1 | 540.4 ± 1.1 | 344.6 ± 0.5 |
| AMD | stride1024 | 1048579 | µs | 408.7 ± 0.3 | 24.2 ± 0.045 | 220.9 ± 0.6 |
| AMD | jitter1024 | 1048579 | µs | 405.9 ± 0.2 | 23.6 ± 0.2 | 217.0 ± 0.2 |
| AMD | front1024 | 1048579 | µs | 0.86 ± 0.00 | 0.87 ± 0.01 | 1.03 ± 0.01 |
| AMD | runs1024 | 1048579 | µs | 321.4 ± 0.2 | 4.2 ± 0.024 | 165.3 ± 0.2 |

The merge benefits from the existing input order on unique data.
Boost was faster at 17 keys. Galloping greatly reduced the comparison
count for widely spaced queries but added searches and less predictable
accesses. In particular jitter64 made about four times fewer comparisons
and still ran slower than a merge on Intel. The matches concentrated at
the front provide no opportunity to skip. The two-cursor merge remains
the default, with explicit galloping for sparse intersections. One-minute
load averages were about 0.8 on Intel and 0.2 on AMD.

## Horspool

[Driver](../benchmarks/horspool.mojo), [API](horspool.md) and
[Boost trace](references.md#boostalgorithm-horspool). Use n in 129,
4099 and 262147, max(2,min(4096,floor(524288/n))) searches per batch.
Consume the first byte offset or −1. Reset the shared generator and
take high bytes for random data, looking for the final 33 bytes. For
text repeat the driver's two English sentences including the trailing
space, truncate to n bytes and search for `the window of the old inn`.
Repeat uses n copies of a. Periodic replaces each byte at a multiple
of 97 with b, including byte zero. Both seek c followed by 96 copies
of a. All checksums agreed.

The first table reuses compiled patterns. Kiln KMP owns its prefix
table. Boost retains iterators and uses 256 difference-sized shifts.
The second table includes copying, compiling, searching and releasing
the pattern each time, including a fresh pattern vector for Boost.
StringSpan.find has no compiled pattern and is measured separately
on valid text only, with conversion outside the timer. SIMD means
32 bytes on Intel and 64 on AMD. Only full blocks preceding the
window's last byte are vectorized.

| CPU | Workload | n | Unit | Scalar | SIMD | KMP | Boost |
|---|---|---:|---|---:|---:|---:|---:|
| Intel | random | 129 | ns | 39.5 ± 0.1 | 10.7 ± 0.031 | 97.6 ± 5.2 | 9.4 ± 0.0044 |
| Intel | text | 129 | ns | 15.7 ± 0.1 | 12.6 ± 0.0066 | 58.3 ± 1.0 | 5.0 ± 0.013 |
| Intel | repeat | 129 | ns | 224.6 ± 0.9 | 143.5 ± 0.2 | 49.8 ± 0.011 | 644.2 ± 0.2 |
| Intel | periodic | 129 | ns | 42.3 ± 0.0052 | 3.2 ± 0.0027 | 49.8 ± 0.017 | 9.1 ± 0.0027 |
| Intel | random | 262147 | µs | 17.0 ± 0.0075 | 17.0 ± 0.1 | 93.7 ± 0.044 | 34.0 ± 0.011 |
| Intel | text | 262147 | µs | 42.3 ± 0.033 | 42.4 ± 0.038 | 109.0 ± 0.1 | 85.0 ± 0.1 |
| Intel | repeat | 262147 | µs | 200.7 ± 0.1 | 91.2 ± 0.4 | 85.9 ± 0.014 | 11558.9 ± 6.7 |
| Intel | periodic | 262147 | µs | 5.4 ± 0.0055 | 5.4 ± 0.0065 | 85.9 ± 0.015 | 12.6 ± 0.6 |
| AMD | random | 129 | ns | 13.7 ± 0.0025 | 16.1 ± 0.013 | 47.8 ± 0.2 | 8.8 ± 0.0049 |
| AMD | text | 129 | ns | 8.2 ± 0.0049 | 8.3 ± 0.00025 | 47.0 ± 1.3 | 5.1 ± 0.0047 |
| AMD | repeat | 129 | ns | 197.2 ± 0.6 | 189.5 ± 0.5 | 60.0 ± 0.2 | 593.2 ± 0.1 |
| AMD | periodic | 129 | ns | 23.7 ± 0.022 | 13.3 ± 0.0074 | 59.6 ± 0.1 | 19.0 ± 0.0 |
| AMD | random | 262147 | µs | 17.3 ± 0.0050 | 17.3 ± 0.014 | 107.4 ± 0.044 | 15.7 ± 0.0 |
| AMD | text | 262147 | µs | 41.0 ± 0.0055 | 41.0 ± 0.014 | 96.4 ± 0.030 | 37.2 ± 0.0050 |
| AMD | repeat | 262147 | µs | 158.2 ± 0.1 | 126.8 ± 0.040 | 96.9 ± 0.035 | 4647.4 ± 2.5 |
| AMD | periodic | 262147 | µs | 5.5 ± 0.0 | 5.5 ± 0.00050 | 96.9 ± 0.025 | 5.0 ± 0.0045 |

| CPU | Workload | n | Unit | Scalar once | SIMD once | Boost once |
|---|---|---:|---|---:|---:|---:|
| Intel | random | 129 | ns | 115.2 ± 0.7 | 96.4 ± 0.2 | 35.2 ± 0.1 |
| Intel | text | 129 | ns | 57.5 ± 0.7 | 47.7 ± 0.7 | 32.4 ± 0.0069 |
| Intel | repeat | 129 | ns | 280.3 ± 1.7 | 200.2 ± 0.3 | 705.0 ± 0.8 |
| Intel | periodic | 129 | ns | 101.8 ± 0.036 | 58.0 ± 0.1 | 55.8 ± 0.042 |
| Intel | random | 262147 | µs | 17.1 ± 0.012 | 16.9 ± 0.0055 | 34.1 ± 0.044 |
| Intel | text | 262147 | µs | 42.4 ± 0.010 | 42.5 ± 0.014 | 85.2 ± 0.1 |
| Intel | repeat | 262147 | µs | 200.8 ± 0.1 | 91.0 ± 0.1 | 13048.8 ± 6.7 |
| Intel | periodic | 262147 | µs | 5.5 ± 0.016 | 5.4 ± 0.0035 | 13.2 ± 0.3 |
| AMD | random | 129 | ns | 39.2 ± 0.012 | 42.9 ± 0.025 | 28.2 ± 0.0098 |
| AMD | text | 129 | ns | 39.5 ± 0.3 | 39.8 ± 0.025 | 31.8 ± 0.020 |
| AMD | repeat | 129 | ns | 264.3 ± 0.4 | 241.7 ± 0.1 | 632.6 ± 0.1 |
| AMD | periodic | 129 | ns | 75.7 ± 0.1 | 63.1 ± 0.045 | 53.1 ± 0.0098 |
| AMD | random | 262147 | µs | 17.3 ± 0.0050 | 17.3 ± 0.0 | 15.7 ± 0.00050 |
| AMD | text | 262147 | µs | 41.0 ± 0.040 | 41.0 ± 0.00050 | 37.2 ± 0.0050 |
| AMD | repeat | 262147 | µs | 158.3 ± 0.040 | 126.9 ± 0.1 | 4294.3 ± 26.2 |
| AMD | periodic | 262147 | µs | 5.6 ± 0.0045 | 5.6 ± 0.0050 | 5.1 ± 0.00050 |

| CPU | Workload | n | Unit | StringSpan.find |
|---|---|---:|---|---:|
| Intel | text | 129 | ns | 8.0 ± 0.2 |
| Intel | repeat | 129 | ns | 4.0 ± 0.0044 |
| Intel | periodic | 129 | ns | 4.0 ± 0.0032 |
| Intel | text | 262147 | µs | 9.2 ± 0.014 |
| Intel | repeat | 262147 | µs | 6.3 ± 0.1 |
| Intel | periodic | 262147 | µs | 6.2 ± 0.1 |
| AMD | text | 129 | ns | 10.9 ± 0.010 |
| AMD | repeat | 129 | ns | 14.6 ± 0.0025 |
| AMD | periodic | 129 | ns | 14.8 ± 0.0027 |
| AMD | text | 262147 | µs | 5.0 ± 0.0050 |
| AMD | repeat | 262147 | µs | 2.8 ± 0.0045 |
| AMD | periodic | 262147 | µs | 2.9 ± 0.030 |

On repeated bytes the KMP handoff bounded the cost of long matching
suffixes. SIMD reduced verification time on both machines. Precompiled
KMP alone did better there. The text pattern is too short for either
native width and the random pattern has just enough bytes for Intel.
The AMD 129-byte random case regressed with the wider specialization
even though the verification loop stayed scalar. Keep width one by
default. One-minute load averages were 1.6 on Intel and 0.3 on AMD.

## Integer fields

[Driver](../benchmarks/endian.mojo), [API](endian.md) and
[Boost.Endian comparison](references.md#boostendian-integer-fields).
Reset the generator for each new buffer and use successive high bytes.
Single fields use a 68-byte buffer and 262144 operations per batch,
with the byte offset i mod 64 passed through a compiler barrier.
Read unsigned big-endian fields into UInt32 and sum the results.
For writes use 61i, which fits 24 bits for all iterations, and consume
the last byte after a memory barrier. The Mojo fixed-array baseline
includes moving four bytes to or from the array for from_bytes or
as_bytes. Boost takes valid pointers and performs no length or value
checks. These are batch throughput measurements with loop, check
and barrier costs, particularly significant for a single integer.

For bulk reversal use n fields of N bytes, n in 3, 17, 4099 and 1048579.
Allocate nN+1 bytes outside the timer and skip the first byte. Run
max(2,min(4096,floor(1048576/n))) iterations rounded up to even, reusing
the buffer and alternating directions. Consume byte i mod (nN) in the
view each iteration. Validate every Kiln byte after one conversion and
the entire original buffer after even repetitions. Boost loads an
unsigned big-endian field and stores little endian at the same address,
using UInt32-sized temporaries for 24 bits. Neither loop allocates.
The native-width columns use 32 bytes per block on Intel and 64 on
AMD. The four-field and native cases coincide for 64 bits on Intel.
All corresponding checksums agreed.

| CPU | Workload | n | Unit | Kiln | Mojo fixed array | Boost |
|---|---|---:|---|---:|---:|---:|
| Intel | load32 | 1 | ns | 1.399 ± 0.002 | 1.541 ± 0.00027 | 0.550 ± 0.008 |
| Intel | store32 | 1 | ns | 2.220 ± 0.041 | 2.251 ± 0.011 | 3.929 ± 0.007 |
| AMD | load32 | 1 | ns | 0.780 ± 0.00012 | 0.750 ± 0.001 | 0.245 ± 0.001 |
| AMD | store32 | 1 | ns | 1.343 ± 0.055 | 0.923 ± 0.00015 | 0.424 ± 0.001 |

| CPU | Workload | n | Unit | Kiln | Boost |
|---|---|---:|---|---:|---:|
| Intel | load24 | 1 | ns | 1.689 ± 0.042 | 0.932 ± 0.007 |
| Intel | store24 | 1 | ns | 2.065 ± 0.088 | 3.063 ± 0.015 |
| Intel | swap24 | 17 | ns | 20.18 ± 0.02 | 51.44 ± 0.06 |
| Intel | swap24 | 4099 | µs | 4.039 ± 0.008 | 16.044 ± 0.007 |
| Intel | swap24 | 1048579 | µs | 1030.5 ± 30.7 | 4110.6 ± 2.0 |
| AMD | load24 | 1 | ns | 0.749 ± 0.00023 | 0.425 ± 0.00026 |
| AMD | store24 | 1 | ns | 1.185 ± 0.001 | 0.739 ± 0.00031 |
| AMD | swap24 | 17 | ns | 10.37 ± 0.01 | 16.91 ± 0.01 |
| AMD | swap24 | 4099 | µs | 2.037 ± 0.003 | 3.870 ± 0.002 |
| AMD | swap24 | 1048579 | µs | 523.7 ± 0.3 | 988.5 ± 0.2 |

| CPU | Workload | n | Unit | Scalar | Four fields | Native | Boost |
|---|---|---:|---|---:|---:|---:|---:|
| Intel | swap16 | 3 | ns | 7.27 ± 0.0042 | 8.65 ± 0.02 | 9.47 ± 0.01 | 4.96 ± 0.01 |
| Intel | swap32 | 3 | ns | 6.99 ± 0.02 | 8.23 ± 0.05 | 8.15 ± 0.01 | 4.95 ± 0.01 |
| Intel | swap64 | 3 | ns | 6.81 ± 0.02 | 8.29 ± 0.01 | 8.29 ± 0.01 | 5.01 ± 0.02 |
| Intel | swap16 | 17 | ns | 22.66 ± 0.02 | 7.42 ± 0.01 | 8.02 ± 0.01 | 9.10 ± 0.15 |
| Intel | swap32 | 17 | ns | 20.71 ± 0.01 | 7.42 ± 0.02 | 10.05 ± 0.03 | 9.32 ± 0.04 |
| Intel | swap64 | 17 | ns | 20.83 ± 0.01 | 9.19 ± 0.02 | 9.18 ± 0.03 | 9.52 ± 0.07 |
| Intel | swap16 | 4099 | µs | 4.917 ± 0.005 | 0.362 ± 0.00022 | 0.200 ± 0.000035 | 0.191 ± 0.000039 |
| Intel | swap32 | 4099 | µs | 4.522 ± 0.003 | 0.494 ± 0.00021 | 0.389 ± 0.00012 | 0.380 ± 0.00014 |
| Intel | swap64 | 4099 | µs | 4.515 ± 0.002 | 0.768 ± 0.001 | 0.768 ± 0.001 | 0.762 ± 0.003 |
| Intel | swap16 | 1048579 | µs | 1269.2 ± 1.1 | 110.7 ± 0.1 | 65.2 ± 0.020 | 69.5 ± 1.1 |
| Intel | swap32 | 1048579 | µs | 1151.6 ± 0.6 | 184.1 ± 0.7 | 172.2 ± 2.0 | 177.7 ± 1.7 |
| Intel | swap64 | 1048579 | µs | 1153.9 ± 1.4 | 413.7 ± 0.5 | 409.0 ± 0.5 | 413.9 ± 3.9 |
| AMD | swap16 | 3 | ns | 3.20 ± 0.0022 | 3.94 ± 0.00024 | 4.22 ± 0.0049 | 1.43 ± 0.0046 |
| AMD | swap32 | 3 | ns | 3.03 ± 0.0027 | 3.91 ± 0.0024 | 3.92 ± 0.0024 | 1.30 ± 0.0024 |
| AMD | swap64 | 3 | ns | 3.08 ± 0.0049 | 3.96 ± 0.0027 | 3.98 ± 0.0027 | 1.30 ± 0.00 |
| AMD | swap16 | 17 | ns | 10.10 ± 0.0024 | 3.17 ± 0.0046 | 10.24 ± 0.01 | 2.27 ± 0.00 |
| AMD | swap32 | 17 | ns | 10.54 ± 0.0024 | 3.22 ± 0.0027 | 2.84 ± 0.0027 | 3.33 ± 0.0024 |
| AMD | swap64 | 17 | ns | 9.17 ± 0.0024 | 3.26 ± 0.0024 | 3.16 ± 0.01 | 2.89 ± 0.01 |
| AMD | swap16 | 4099 | µs | 1.987 ± 0.006 | 0.198 ± 0.000004 | 0.042 ± 0.003 | 0.040 ± 0.000039 |
| AMD | swap32 | 4099 | µs | 2.285 ± 0.001 | 0.212 ± 0.000078 | 0.086 ± 0.00012 | 0.090 ± 0.000039 |
| AMD | swap64 | 4099 | µs | 1.796 ± 0.003 | 0.198 ± 0.000039 | 0.152 ± 0.001 | 0.154 ± 0.000004 |
| AMD | swap16 | 1048579 | µs | 504.8 ± 0.2 | 48.5 ± 0.020 | 15.5 ± 0.1 | 16.5 ± 0.1 |
| AMD | swap32 | 1048579 | µs | 582.0 ± 0.1 | 52.6 ± 0.025 | 35.1 ± 0.2 | 34.5 ± 0.1 |
| AMD | swap64 | 1048579 | µs | 459.9 ± 0.1 | 77.5 ± 0.5 | 70.9 ± 0.3 | 68.7 ± 0.1 |

Both optimized binaries contain packed byte shuffles (vpshufb).
At 4099 and 1048579 fields native width improved on the scalar source
for every supported vectorized size on both hosts. At three fields no
full vector fits and setup was a net cost. AMD's native 16-bit block
also needs more than 17 fields. The scalar default keeps these tiny
cases simple. Use explicit native width for large arrays. The one-minute
load averages were 1.8 on Intel and 0.2 on AMD. The reused buffers can
remain cache-resident, so these numbers do not estimate cold memory
bandwidth.
