# DynamicBitSet on Intel and AMD

On 2026-12-21 we built the same source at `bf6f829` on both hosts with
Mojo 1.3.0 (421b1046), Pixi 0.85.0 and the checked-in lockfile. We compared
the existing scalar and SIMD paths. No default changed. This experiment
compares Kiln with itself across widths. It makes no Boost speed claim.

The same packaged example, `examples/dense_membership.mojo`, selected four
UInt64 lanes on Intel and eight on AMD through `simd_width_of[UInt64]()`.
To inspect this locally print `width` just after its compile-time declaration
in a scratch copy. Both targets returned the same scalar and SIMD counts.

## One representative case

Median nanoseconds per `count` call with minimum–maximum in parentheses,
over seven timed batches on the same 1,048,583-bit dense pseudorandom input.
Each batch made 63 calls. The inputs were reused and the reduction allocated
no output array. Width counts UInt64 lanes in source. The compiler may
vectorize width 1 or split a wide vector across instructions.

| Width | Intel Core Ultra 7 255H | AMD Ryzen Threadripper PRO 9955WX |
|---|---:|---:|
| 1 | 9733 (9524–9778) | 3123 (3102–3139) |
| 2 | 6359 (6356–6390) | 3116 (3108–3133) |
| 4 | 3192 (3190–3264) | 1555 (1555–1570) |
| 8 | 3182 (3175–3184) | 774 (773–788) |

Moving from four to eight lanes changed the median by less than 1% on
Intel and roughly halved it on AMD in this case. Results depend on input
size, operation and memory traffic. This single run on each CPU provides
a reason to measure target-derived widths across workloads. It does not
establish a universal threshold or isolate the effect of any instruction.

## Reproduction

Use an idle core on each machine and the same working tree. Here both
runs used Linux x86-64 logical CPU 3, the powersave governor and one
benchmark thread. Intel exposed AVX2 and CPU 3 belonged to the performance
core set. AMD exposed AVX-512 including VPOPCNTDQ and CPU 3 shared a core
with CPU 19. Frequency and sibling activity were uncontrolled.

```bash
pixi run --locked test-dynamic-bitset
pixi run --locked benchmark-dynamic-bitset-build
mkdir -p profiling
taskset -c 3 build/benchmark-dynamic-bitset > profiling/bitset.csv
```

The build task uses `mojo build -O3 -I src`. Follow the
[workload definition](dynamic-bitset-simd.md#reproducible-workload) for the
seed, distributions, two warmup batches, sample sizes and allocation costs.
Filter for distribution 1, operation 3 and the bit length above to reproduce
the table. Each machine produced 5,600 sample rows. All checksums agreed
across machines and widths for matching inputs, operations, iterations
and samples. Fused and materialized intersection counts also agreed.
The native bitset suite separately checks all bits, tails and unaligned views.
No ARM or Apple Silicon hardware was tested.
