# F001–F004 · Hash tables, bulk random words and CRC

The [first four assignments](../../prompts/f-series.md#wave-1--hash-tables-and-bulk-data)
share two kinds of independent work. The hash structures read contiguous
control bytes before checking individual keys. The bulk algorithms group
words or records only where the data dependencies permit it.

## Correctness

Use the [discrete comparison procedure](../references.md#hash-and-bulk-data-panels).
The Intel runs produced identical Mojo and Boost output files for each panel.

| Component | Compared rows | SHA-256 |
|---|---:|---|
| [HashMap and HashSet](../hash-probing.md) | 42,245 | `1dc2c372ec9510fcd23d6ff254bb65a7299c98e27620cef62b19f369e14e7023` |
| [HashMultiMap](../hash-multimap.md) | 42,245 | `eb747c3546f02ee301a37702bbd337749dc2e8504b912a8ec96cc4b6e6f5fc80` |
| [MT19937](../mt19937-bulk.md) | 762,240 | `6c8945e2fa007d223f62d938c2fe22213e2c82ccdebc7c5b9e3e286fbb50743a` |
| [CRC](../crc.md) | 355,830 | `056adad45b0ef1f9a3dae4596df9306850e111ca1d78b16d4f6d7c3a4c1f7507` |

The [native tests](../../tests) use independent references as well.
All 19 new cases passed under the host settings and in generic x86-64
executables. Existing retention tests exercise destruction and movement
in the grouped layout. Source and precompiled-package examples printed
equal output. Invalid hash and MT widths, an invalidated multimap view
and six unsupported CRC configurations failed compilation as expected.

The four new test runners, four examples and five benchmark drivers
produced generic Linux AArch64 objects. The drivers also compiled with
`--target-cpu cortex-a78`. These checks cover code generation. Native AMD
and ARM execution remain pending.

## Measurement procedure

The Intel Core Ultra 7 255H run used Linux x86-64, logical CPU 3 (P core,
AVX2), the powersave governor and a shared exclusive CPU lock. Compile
the five native [benchmark drivers](../../benchmarks) as separate programs
with `pixi run --offline --locked mojo build -O3 --fp-mode contract=off -I build`
after `pixi run --offline --locked build`. This uses Mojo 1.3.0
(421b1046), host defaults. Compile the isolated Boost equivalents with
G++ 16.2.1, `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`
and the [pinned headers](../references.md#hash-and-bulk-data-panels).
Run each with `taskset -c 3`. Each process runs two discarded warmup
samples per configuration before seven retained samples. Use three
processes per implementation, changing the order between runs. Keep the
outputs live and verify each checksum, including the next MT word.

All 10,899 primary timing rows passed those comparisons. The tables show
median nanoseconds per unit with median absolute deviation in parentheses
over the 21 retained samples. A small pooled deviation can hide a slow
process. For example, the scalar MT draw in the 624-word case had
process medians of 2.25, 0.97 and 0.97 ns. The comparison columns report
observations under those conditions. No CPU frequency was fixed or
measured during the samples. Recheck on the intended CPU before choosing
a width. The untracked logs are under `profiling/F001/intel` through
`profiling/F004/intel`.

### Map and set probes

[hash_probing.mojo](../../benchmarks/hash_probing.mojo) reserves for
8, 512, 32,768 and 524,288 sequential UInt64 keys. Use the same digest
on each side and repeat at 32,768 with its bottom five bits cleared.
For each size use the [seed and recurrence](../references.md#recreate-the-discrete-comparisons)
to form 131,072 queries from bits 32 upward, masked by n−1. Misses add n.
Mixed queries add n on set bit 15. Measure creation with reserve and
insertion, hits, misses, mixed probes, removal and replacement of even
keys, a second mixed pass and set membership separately. Widths 1, 8,
16, 32 and 64 use the same hashes and input order. The comparison uses
Boost flat containers.

| 32,768 keys, ns per operation | Scalar | 16 | 32 | Boost |
|---|---:|---:|---:|---:|
| Build | 18.83 (0.13) | 19.35 (0.49) | 20.30 (0.47) | 6.27 (0.11) |
| Hit | 13.08 (0.08) | 9.69 (0.02) | 10.09 (0.01) | 4.44 (0.12) |
| Miss | 24.23 (0.04) | 5.60 (0.01) | 6.31 (0.13) | 2.84 (0.01) |
| Mixed after churn | 39.41 (0.09) | 18.72 (0.06) | 19.71 (0.16) | 14.16 (0.09) |
| Clustered miss | 45.13 (0.10) | 18.53 (0.07) | 9.27 (0.07) | 18.68 (0.04) |
| Set membership | 25.40 (0.05) | 16.45 (0.08) | 17.38 (0.17) | 13.64 (0.08) |

A wider probe helped misses much more than construction. On 524,288
keys the hit median went from 21.67 (0.78) to 23.43 (2.34) at width 16.
Widths 16 and 32 each favored a different distribution. Keep the scalar
default. At 32,768 keys the scalar map accounted for 2,097,192 bytes at
capacity 65,536. Width 16 used 1,638,479 bytes at the same capacity,
including the controls. Boost used 1,048,624 bytes at capacity 61,439.
These figures cover container and requested backing storage, excluding
allocator rounding and temporary allocations during resize.

Two additional checks compared changes within Kiln. On eight-key misses,
padding the controls to support a full 32-byte probe reduced the median
from 21.32 to 8.85 ns versus the trial that fell back to scalar search.
Separately, four alternating processes per version compared scalar code
with the pre-wave `c600d78` on the same panel, seven retained samples
per process. The median of the 35 new/old median ratios was 1.033
(range 0.992–1.103). Outputs and scalar storage matched. The observed
scalar overhead remains worth checking on other machines.

### Duplicate values and default hashing

[hash_multimap.mojo](../../benchmarks/hash_multimap.mojo) builds 512
or 32,768 groups with 1, 4 or 16 values each, without pre-reserving.
Key i·2017 modulo the group count receives value i+1. Use 32,768 seeded
queries over twice the group count for counting and summing all values.
Time whole-group erase separately. Test widths 1, 8, 16 and 32.
Kiln owns one list per key. Boost.Unordered stores separate entries.
Compare counts and sums independent of the order among equivalent keys.

| 32,768 groups of 16 | Scalar | 16 | Boost |
|---|---:|---:|---:|
| Build per pair | 32.45 (1.12) | 32.47 (1.24) | 65.93 (2.45) |
| Count per query | 26.39 (0.17) | 17.52 (0.71) | 139.06 (8.02) |
| Sum per query | 33.41 (0.87) | 24.46 (0.48) | 192.53 (7.31) |
| Erase per key | 48.09 (2.32) | 53.73 (3.80) | 801.40 (35.35) |

Reading a list length avoids traversing every duplicate. The storage
layout and the search width both matter here. Erase still destroys each
stored value. No allocator byte totals were collected for the nested
lists or for Boost nodes.

[hash_stdlib.mojo](../../benchmarks/hash_stdlib.mojo) separately checks
default hashing and automatic growth on 8, 512 and 32,768 keys. Each
uses 131,072 seeded queries over twice the key count, 4n list appends
and a hit-only pass over groups. At 32,768, mixed map queries cost
24.64 (0.04) for Dict, 39.64 (0.07) for scalar Kiln and 26.21 (0.04)
at width 16. A hit reading all four values cost 22.44 (0.32) for Dict
of List, 34.70 (0.19) for scalar Kiln and 29.87 (0.37) at width 16.

### Bulk MT19937

[mt19937_bulk.mojo](../../benchmarks/mt19937_bulk.mojo) seeds with 20261223,
allocates a guarded buffer and writes from offset one in chunks of
1, 7, 32, 623, 624, 625 or 65,537 words. Each process generates the
largest whole number of chunks fitting 262,144 words per sample. Time
generation only. Check both the sum and the next scalar output. The
Boost operation is `generate`. Widths 1, 4, 8 and 16 use `fill`.
The temper-only trial retained a scalar twist.

| Chunk, ns per word | next_word | fill 1 | fill 8 | Temper only 8 | Boost |
|---|---:|---:|---:|---:|---:|
| 1 | 1.798 (0.003) | 2.079 (0.016) | 2.988 (0.105) | 3.228 (0.026) | 1.752 (0.006) |
| 32 | 0.983 (0.005) | 0.902 (0.004) | 0.194 (0.015) | 0.525 (0.001) | 1.285 (0.002) |
| 624 | 0.975 (0.007) | 0.860 (0.005) | 0.155 (0.009) | 0.486 (0.000) | 1.276 (0.002) |

The single-word method remains useful for small requests. Vectorizing
both the independent twist regions and the tempering loop gave the
lowest observed cost on the 624-word row. The state still has 624 words.

### Checksums across records

[crc.mojo](../../benchmarks/crc.mojo) consumes 262,147 bytes starting
at offset one. Each byte comes from the high eight bits after advancing
the same seeded recurrence. Check CRC-32 and CRC-64/ECMA on the entire
stream, then on independent records of 4, 16, 63, 512 and 4,096 bytes
including a final short record. Time creation and summation of the owned
results on both sides. Each contains one UInt64 per record. Stream mode
uses a single accumulator. Compare the same record partition at widths
1, 2, 4, 8 and 16 with a Boost `process_bytes` call per record.

| Record, ns per byte | Scalar | 2 | 8 | 16 | Boost |
|---|---:|---:|---:|---:|---:|
| CRC-32, 4 | 0.563 (0.013) | 0.856 (0.003) | 0.455 (0.003) | 0.418 (0.001) | 1.038 (0.018) |
| CRC-32, 63 | 0.747 (0.001) | 2.372 (0.001) | 0.668 (0.000) | 0.379 (0.000) | 2.341 (0.003) |
| CRC-64, 63 | 1.014 (0.006) | 1.861 (0.003) | 0.846 (0.001) | 0.401 (0.001) | 2.777 (0.040) |

Width two paid more per byte than the scalar record loop here. Wide
groups amortized the indexed table loads. Whole-stream costs of
1.180 (0.000) and 1.455 (0.000) ns per byte in Kiln refer to a different
operation, with a dependency from every byte to the next.

## Integration

The source snapshot checked out away from the ignored experiments and
comparisons used Pixi 0.85.0 with `--offline --locked`. The format pass
left all 979 files unchanged. Build produced a 3,960,705-byte package.
All 300 test tasks completed, including 1,487 tests across 297 runners
with no failures or skips and three standalone checks. All 298 example
tasks passed. The source manifest SHA-256 was
`f878ac531dd6035e9e301e963ac535cc588370b0c0332de505047e5abd467b0c`.
The Intel evidence covers this worktree only. Native verification on
the assigned AMD machine remains pending.

The shared probe implementation serves both tables and the multimap.
The grouped layout remains opt-in, and existing scalar map and set
specializations retain their allocation model. Bulk MT uses the same
engine state and discard boundary as scalar draws. CRC keeps its table
and model in compile-time parameters. The next group covers hexadecimal
bytes, integer conversion and ASCII trimming.
