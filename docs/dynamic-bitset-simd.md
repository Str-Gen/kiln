# Dynamic-bitset SIMD: contract and benchmark

## Scope and selection

`DynamicBitSet` retains its UInt64 representation and scalar algorithm, and adds
explicit SIMD kernels for AND, OR, XOR, cardinality and fused intersection
count. `bit_and[width]`, `bit_or[width]`, `bit_xor[width]`, `count[width]` and
`intersection_count[width]` accept a positive power-of-two word width. The
ordinary operators and omitted widths retain width 1. Callers can explicitly
select `simd_width_of[UInt64]()` from `std.sys` for the compile target; this is
4 on the recorded AVX2 host. SIMD is opt-in pending controlled performance
measurements. There is no runtime ISA dispatch or AVX-512 requirement.

Below two vectors, each kernel calls its width-1 specialization. Otherwise a
full-vector prefix is followed by a scalar word suffix. Access alignment is
explicitly 8 bytes, never the vector size: List storage and sliced spans need
not be vector-aligned. No masked out-of-bounds loads are used. The private span
kernels require equal lengths and a destination disjoint from both inputs;
public Boolean methods ensure this by allocating an independent copy. Read-only
inputs may alias, including `a.intersection_count(a)`.

For k=ceil(n/64), all five operations take O(k+1) time, justified by visiting
each word once in the kernel. Boolean methods also copy k words into an owning
result; count and intersection count allocate nothing. Kernel scratch is
O(width), constant for a selected target width. Zero padding is preserved by
AND/OR/XOR, so no extra logical-tail mask is needed after these operations.
Lane sums and their total are bounded by n and fit Int. Empty reductions return
zero. Size mismatches raise before mutation or allocation. Full public
preconditions, ownership and invalidation are in [the bitset contract](dynamic-bitset.md).
CLRS fourth edition §11.1 remains the direct-address membership foundation;
SIMD is an implementation of word operations, not a different complexity bound.

## Native validation

The existing test task now additionally instantiates widths 1, 2, 4 and 8.
Unpacked Boolean models validate each output bit and cardinality across word
and vector boundaries, all word-tail residues, partial logical words,
zero/full/alternating/sparse/seeded patterns, empty inputs and self-aliasing.
Private-kernel tests slice spans at offsets 0 through 7 words and verify guard
words around output spans. Existing resize/shift/6,000-operation model tests
continue to exercise the default path. Mismatches are checked for every width.
The affected example demonstrates allocation-free intersection count and
explicit scalar count. The existing 6,000-operation Boost trace also matches
byte-for-byte after this change. An expanded trace uses argument modulus 4099
and explicit widths 4 and 8 to cross SIMD boundaries; both match all 6,000
Boost steps including every logical bit (see references.md for reconstruction).
Durable native tests need no Boost checkout.

## Reproducible workload

The maintained driver is native Mojo: `benchmarks/dynamic_bitset.mojo`.
It emits raw CSV, not claimed speedups. Preserve output under `profiling/`.

- Sizes (bits): 0, 65, 257, 4,099, 65,539, 1,048,583, 16,777,219,
  134,217,731. These span tiny sets, cache-resident working sets and larger
  buffers; all nonempty cases include a logical bit tail.
- Distributions: 0=zero, 1=pseudorandom dense, 2=sparse, 3=all logical bits set.
  Seed 20261005; wrapping UInt64 LCG multiplier 6364136223846793005 and increment
  1442695040888963407. For each word, generate six alternating pairs; mix each
  state with `state ^ (state >> 32)`. Dense takes the first pair; sparse ANDs
  all six pairs. Zero/full replace those results. Mask the last logical word.
  These are deterministic pseudorandom data, not independent random samples.
- Widths: 1, 2, 4, 8; width 1 is the scalar **source** baseline. Compiler
  optimization, including automatic vectorization, remains enabled for all.
- Operation IDs: 0=owning AND, 1=owning OR, 2=owning XOR, 3=count,
  4=fused intersection count (Mojo) / materialized AND+count (Boost),
  5=construct all-true bitset, 6=materialized AND+count (Mojo).
- Iterations per sample: `max(4, min(10000, 1048576 // max(1,k)))`.
  Two full batches warm up each case; seven timed batches follow. Report
  median, minimum and maximum ns/op; preserve every raw sample and checksum.
- Input generation is outside timing. Operation 5 isolates construction;
  owning Boolean operations necessarily include result allocation, copying and
  destruction. Reductions repeatedly scan existing inputs with no allocation.
  This is a repeated-buffer workload, not a cold-cache streaming claim.
- Inputs are opaque through Mojo `black_box` or a C++ memory barrier. Each
  iteration consumes its result: reduction value or bit `iteration % n` of an
  owning result, with a separate barrier exposing the whole owning object.
  Empty results consume zero. Checksums wrap as UInt64 and must agree across
  widths/languages. Timing includes the call, barriers and O(1) consumption.

Boost 1.85.0 is pinned to DynamicBitset revision
`8e20aa1462bf6dcadc338835df529a6d568431b1` under Boost Software License 1.0;
see [archive, headers, license and semantic protocol](references.md#boostdynamicbitset-runtime-sized-dense-membership).
Use `boost::dynamic_bitset<std::uint64_t>`, default allocator and equal logical
sizes. This Boost version does not expose fused intersection count. Its
`(a & b).count()` is a matching **result**, with an allocation/storage difference;
compare Mojo operation 6 against Boost operation 4 for matching materialization.
Compare Mojo operations 4 and 6 to quantify fusion within the same implementation.
Do not attribute the whole cross-library difference to SIMD.
Mojo retains checked public size preconditions, while the Boost release build
disables assertions; successful-operation semantics match, but error-checking
overheads are not identical.

Memory accounting: two inputs occupy about `16*k` bytes total; an owning result
adds about `8*k` bytes plus container/allocator metadata. Fused reductions add no
O(k) temporary. These are representation bounds, not measured peak RSS or
allocation counts; allocator overhead/capacity and caches affect elapsed time.

## Commands

Recreate `sources/boost_1_85_0/` from the pinned archive in references.md,
including its license; no system Boost headers. Save the C++ block below as
`sources/simd-bitset/compare.cpp`. All external code/binaries remain ignored.

```sh
mkdir -p sources/simd-bitset profiling/simd-bitset
pixi run benchmark-dynamic-bitset-build
c++ -std=c++17 -O3 -march=native -DNDEBUG -I sources/boost_1_85_0 \
  -MD -MF profiling/simd-bitset/boost.d sources/simd-bitset/compare.cpp \
  -o profiling/simd-bitset/boost-bench
pixi run mojo --version > profiling/simd-bitset/mojo-version.txt
c++ --version > profiling/simd-bitset/cxx-version.txt
lscpu > profiling/simd-bitset/cpu.txt
# Choose an available physical core; this run used logical CPU 2.
taskset -c 2 build/benchmark-dynamic-bitset > profiling/simd-bitset/mojo.csv
taskset -c 2 profiling/simd-bitset/boost-bench > profiling/simd-bitset/boost.csv
```

Mojo's `-O3` build defaults to the host target; GCC uses `-O3 -march=native
-DNDEBUG`. Neither uses fast-math. Native bitset arithmetic is unsigned integer.
Inspect `boost.d` to confirm the pinned include tree and retain an assembly dump
if checking lowering. On the recorded AVX2 host, the binary contains vector
Boolean instructions and vector population-count lowering using `vpshufb`;
this host has scalar POPCNT but no native vector-popcount instruction.

## External comparison runner

```cpp
#include <boost/dynamic_bitset.hpp>
#include <algorithm>
#include <chrono>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <vector>
using Bits = boost::dynamic_bitset<std::uint64_t>;
template<class T> inline void keep(const T& x) {
    asm volatile("" : : "g"(&x) : "memory");
}
template<int op> __attribute__((noinline)) std::uint64_t operation(
    const Bits& a, const Bits& b, std::size_t iteration) {
    keep(a); keep(b);
    if constexpr (op == 3) return a.count();
    else if constexpr (op == 4) { auto result = a & b; keep(result); return result.count(); }
    else {
        Bits result;
        if constexpr (op == 0) result = a & b;
        else if constexpr (op == 1) result = a | b;
        else if constexpr (op == 2) result = a ^ b;
        else result.resize(a.size(), true);
        keep(result);
        return result.empty() ? 0 : result.test(iteration % result.size());
    }
}
template<int op> void measure(const Bits& a, const Bits& b, int distribution) {
    std::size_t iterations = std::max<std::size_t>(4, std::min<std::size_t>(10000,
        1048576 / std::max<std::size_t>(1, a.num_blocks())));
    for (int sample = -2; sample < 7; ++sample) {
        std::uint64_t checksum = 0;
        auto start = std::chrono::steady_clock::now();
        for (std::size_t i = 0; i < iterations; ++i) checksum += operation<op>(a,b,i);
        auto elapsed = std::chrono::duration_cast<std::chrono::nanoseconds>(
            std::chrono::steady_clock::now() - start).count();
        keep(checksum);
        if (sample >= 0) std::cout << "boost,0," << a.size() << ',' << distribution << ','
            << op << ',' << sample << ',' << iterations << ','
            << double(elapsed)/iterations << ',' << checksum << '\n';
    }
}
int main() {
    std::cout << std::setprecision(12);
    std::cout << "engine,width,bits,distribution,operation,sample,iterations,ns_per_op,checksum\n";
    for (std::size_t n : {0,65,257,4099,65539,1048583,16777219,134217731}) {
        for (int distribution=0; distribution<4; ++distribution) {
            std::vector<std::uint64_t> av((n+63)/64), bv(av.size());
            std::uint64_t state=20261005;
            for (std::size_t i=0; i<av.size(); ++i) {
                std::uint64_t a=~std::uint64_t(0), b=a;
                for (int j=0; j<6; ++j) {
                    state=state*UINT64_C(6364136223846793005)+UINT64_C(1442695040888963407);
                    if (j==0 || distribution==2) a &= state ^ (state>>32);
                    state=state*UINT64_C(6364136223846793005)+UINT64_C(1442695040888963407);
                    if (j==0 || distribution==2) b &= state ^ (state>>32);
                }
                if (distribution==0) a=b=0;
                else if (distribution==3) a=b=~std::uint64_t(0);
                av[i]=a; bv[i]=b;
            }
            Bits a(av.begin(),av.end()), b(bv.begin(),bv.end());
            a.resize(n); b.resize(n);
            std::vector<std::uint64_t>().swap(av);
            std::vector<std::uint64_t>().swap(bv);
            measure<0>(a,b,distribution); measure<1>(a,b,distribution);
            measure<2>(a,b,distribution); measure<3>(a,b,distribution);
            measure<4>(a,b,distribution); measure<5>(a,b,distribution);
        }
    }
}
```

## Recorded results

Measured 2026-10-05 on Linux x86-64, AMD Ryzen 9 5950X (16 cores/32 threads),
AVX2 and scalar POPCNT, frequency boost enabled. Mojo 1.1.0 (`8189361e`), GCC
16.2.1 (20260810), flags and reference revision as above. All processes were
pinned to logical CPU 2, but the host was **not otherwise isolated**: recorded
one-minute load averages were roughly 58–70 during the investigation. Treat
these as exploratory measurements, not calibrated cross-library speedups.

The final driver was run twice per implementation. The table shows dense
pseudorandom inputs, **microseconds per operation: median [minimum–maximum]**
across the 14 timed samples (two runs of seven). Width 4 is an explicitly
selected SIMD path, not the default. Small inputs below two vectors execute the
scalar fallback even when width 4 is requested.

| Bits | Operation | Mojo width 1 | Mojo width 4 | Boost |
|---:|---|---:|---:|---:|
| 65 | count | 0.0049 [0.00452–0.00606] | 0.00416 [0.0039–0.0049] | 0.00303 [0.00279–0.00368] |
| 257 | AND | 0.0666 [0.0407–0.0763] | 0.055 [0.0382–0.073] | 0.0348 [0.0333–0.0383] |
| 65,539 | AND | 0.741 [0.667–0.906] | 0.363 [0.316–0.399] | 0.433 [0.404–0.446] |
| 65,539 | OR | 0.812 [0.7–0.875] | 0.353 [0.315–0.394] | 0.419 [0.386–0.44] |
| 65,539 | XOR | 0.807 [0.67–0.874] | 0.689 [0.62–0.721] | 0.423 [0.384–0.456] |
| 65,539 | count | 1.23 [1.18–1.29] | 0.302 [0.26–0.326] | 0.305 [0.285–0.342] |
| 65,539 | fused intersection count | 0.609 [0.592–0.657] | 0.241 [0.226–0.257] | — (no fused API) |
| 65,539 | materialized AND+count | 1.45 [1.38–1.52] | 0.687 [0.636–0.719] | 0.76 [0.705–0.83] |
| 1,048,583 | count | 20.6 [17–23.7] | 4.65 [4.21–5.78] | 4.52 [4.04–4.93] |
| 1,048,583 | fused intersection count | 10 [8.63–11.5] | 3.78 [3.48–4.12] | — (no fused API) |
| 134,217,731 | AND | 3.48e+03 [3.3e+03–3.94e+03] | 4.38e+03 [3.51e+03–1.06e+04] | 5.42e+03 [4.39e+03–8.57e+03] |
| 134,217,731 | count | 1.32e+03 [1.09e+03–1.44e+03] | 975 [768–1.63e+03] | 497 [484–511] |
| 134,217,731 | fused intersection count | 1.79e+03 [1.36e+03–2.17e+03] | 1.56e+03 [1.39e+03–1.76e+03] | — (no fused API) |
| 134,217,731 | materialized AND+count | 5.26e+03 [3.87e+03–7e+03] | 5.36e+03 [4.45e+03–8.52e+03] | 6.49e+03 [5.93e+03–1.05e+04] |

The medium-size observations justify retaining SIMD as a useful explicit
option, while the larger-buffer variability and mixed Boolean results do not
justify changing defaults. In particular, a wider vector did not consistently
improve every operation or size. No general speed advantage over Boost is
claimed. Fused intersection count avoids the temporary by construction;
its timing difference from materialized AND+count includes both allocation and
memory-traffic differences, not just SIMD.

Raw final files: `profiling/simd-bitset/mojo.csv`, `mojo-repeat.csv`, `boost.csv`
and `boost-repeat.csv`. `summary.csv` groups every size/distribution/operation/
width and records count/minimum/median/maximum. Reconstruct it by grouping the
four CSV files on `(engine,width,bits,distribution,operation)` and aggregating
`ns_per_op`. The displayed table selects distribution 1. Preserve the raw
samples when rerunning; do not average away the spread. Source and binary
hashes are in `provenance.sha256`, CPU/compiler reports alongside them.

All **13,888** final sample checksums agree across widths, repetitions and
matching Boost operations (map Mojo operation 6 to Boost operation 4).
`pixi run fmt`, all **46** runners in `pixi run test`, `pixi run build`, and the
bitset, subset-selection and compact-genetic-algorithm examples pass. Both
expanded SIMD Boost traces match all 6,000 steps. Scalar defaults preserve the
conservative library behavior while users can select and measure SIMD widths
for their own workload and target.
