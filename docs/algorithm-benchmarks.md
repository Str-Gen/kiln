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
