# Verification of E233–E393

This report covers the source, tests, examples, benchmarks and Pixi files
at `751ddd4f49d53855a609eb010b17417ce1572100` on December 30, 2026.
The baseline is `b6f412cf86bf6ab33c590f20bffb8dac081c6ccf`. The
[combined checks](../combined-checks.md) cover the earlier E232 and F204
integration. This run covers the independent numerical branch. Combining
it with later F work remains open.

The [roadmap](../roadmap.md#remaining-work) links the 40 complete waves
from E233 through E392 and their individual measurements. The first
operation of wave 99, [rectangular opening](../gray-morphology.md),
has separate correctness checks and [initial AMD measurements](../gray-morphology.md#opening-measurements-on-amd).
Continue with [E394, rectangular closing](../../prompts/e-persistent.md#wave-99--grayscale-morphology).
Wave 99 still needs three operations and cross-vendor benchmarks.
The queue extends to E424.

Two choices reflect existing coverage. E277–E280 provide
[exact minor, cofactor, adjugate and inverse operations](../exact-matrix.md)
for small integer matrices. Deletion views and floating inverses
already existed. E375 [consumes and permutes a mixed histogram](../mixed-transforms.md#e375--transfer-a-permuted-table)
so the cell allocation can be reused. E296 already handles permutations
through projection.

## Native results

Both Linux x86-64 hosts built the same source independently using the
pinned Mojo 1.3.0 (`421b1046`) and Pixi 0.85.0. The processors were
an AMD Ryzen Threadripper PRO 9955WX and an Intel Core Ultra 7 255H.

| Check | Result on each host |
|---|---|
| Source manifest | 2,698 matching Mojo files |
| Package | 8,744,313 bytes, matching digest |
| Source suite | 861 runners and 859 examples passed |
| Reported cases | 3,773 passed with identical names, none failed or skipped |
| Standalone runners included in the 861 | B-tree, owned B-tree and ball-tree invariants passed |
| New package clients | 161 test runners with 747 cases and 161 examples passed |

All new examples produced identical bytes on both CPUs. Among the
859 source examples only the [live wall timer](../../examples/wall_timer.mojo)
printed different results, 30 and 22 ns. It measures the time between
two clock reads.

Formatting left all 2,698 files unchanged on both hosts. The Intel
formatter initially skipped its archive because an enclosing directory
was ignored. A fresh archive outside that directory passed the full
format check and produced the same package digest. Independent file
manifests agreed before and after formatting.

The [public initializer](../../src/datastructures/__init__.mojo) exports
1,595 names exactly once. All 1,419 previous names keep their original
module and symbol. The new code adds 176 names and 48 public modules.
Each earlier test and example task keeps its command. Each new pair
is reachable once from the respective aggregate task. See the
[example index](../examples.md) for individual commands.

A generated client explicitly importing all 1,595 names ran against
both the source tree and package on AMD. The compiler rejected the
[13 intentionally invalid consumers](../../tests/compile_fail) for
writes to immutable views, use of invalidated references and negative
capacity. The record fixture supplies a type for the negative tests.

## Additional targets

All checks below used the same frozen revision on the AMD host.

* Generic x86-64 and AddressSanitizer builds each ran the 161 new
  test runners and 161 new examples. Both runs reported the same
  747 passing cases. Compile with `mojo build -j 2 -O3 --fp-mode
  contract=off -I src` and add either `--target-triple
  x86_64-unknown-linux-gnu --target-cpu x86-64` or `--sanitize address`.
* For compatibility, select earlier runners and examples whose
  direct imports from `datastructures` name symbols defined by
  modified modules. All 154 runners and 64 examples passed against
  the new package. The 754 case names and all 64 example outputs
  matched the source run. The same 154 runners passed a separate
  source build with AddressSanitizer and the tasks’ floating-point
  settings. Indirect consumers are covered by the full native suite.
* The 40 new benchmark drivers built with the same optimization
  and floating-point flags and `-I build`. Timing results come from
  the separate, single-host runs in the wave reviews.
* Each new test runner, example and benchmark driver compiled to
  an object for both `aarch64-unknown-linux-gnu` and
  `arm64-apple-macosx14.0.0`. Use the source build above with
  `--target-triple` set to the target, plus `--target-cpu generic
  --emit object`. All 362 ELF and 362 Mach-O headers indicated
  relocatable Arm64 objects. Linking and execution on these
  targets remain unverified.

## Reproduction

Start from a fresh archive of the revision above. The full parallel
checks traversed the `test` and `example` dependency lists in
[Pixi](../../pixi.toml) and ran the registered commands in the locked
environment with `mojo run -j 2`. The AMD run used 12 workers and the
Intel run used eight. For package checks, substitute `-I build` for
`-I src` and retain each task's floating-point options. On AMD both aggregate
tasks also passed under Pixi’s own scheduler. Their command lists
matched the parallel runs, as did the reported test names.

```sh
pixi install --locked
pixi run --locked fmt
pixi run --locked build
pixi run --locked test
pixi run --locked example
pixi run --locked mojo run --fp-mode contract=off -I build tests/test_gray_opening.mojo
pixi run --locked mojo run --fp-mode contract=off -I build examples/gray_opening.mojo
find src tests examples benchmarks -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum
sha256sum pixi.toml pixi.lock build/datastructures.mojoc
```

| Artifact | SHA-256 |
|---|---|
| Source manifest in bytewise path order | `0d446f0a3b5d2c05c123142c0351a539d438cd098c57042bd045caa06e6f8cd9` |
| `pixi.toml` | `2a5ea40f1b1b7bb07fd074b3ab0f958ab94d2e1164aef399504adbad9435a80c` |
| Unchanged `pixi.lock` | `0ae459070d51a45477a99c4139bfee34b8b9108f7417c0814664321f84b04aa0` |
| Package | `7ed462688545d2350488011c816b5a45dfb1cea850e7e69e36303fbb17a060de` |

## Interpreting the reference checks

The [comparison procedures](../references.md) give exact revisions,
adapters, inputs and tolerances. The notes below identify cases where
substituting Boost behavior can change results.

| Operation | Comparison boundary |
|---|---|
| [Histogram equalization](review-wave71.md#evidence) | Matching and interpolation used guarded GIL adapters. A clipping threshold differed on a diagnostic input. At 302 pixels GIL produced one less than the exact blend. |
| [Elementary](review-wave73.md#evidence) and [hyperbolic intervals](review-wave88.md#evidence) | The tested Boost.Interval policies missed some enclosures. The independent checks use high-precision brackets and analytic bounds. |
| [128-bit parsing](review-wave75.md#evidence) | GCC's strict C++17 configuration accepted 605 out-of-range nondecimal strings. GNU C++17 and the BigInt model agreed with all 72,800 native results. |
| [Decimal special values](review-wave76.md#evidence) | NaN order and fused-operation diagnostics follow explicit native rules. The Boost results differed on 5,360 comparisons and 108 diagnostics. |
| [Adaptive Rosenbrock steps](review-wave79.md#evidence) | The comparison uses the E192 time-derivative policy for forced systems. |
| [Growing axes](review-wave84.md#evidence) | The half-open model agreed at every tested edge. Boost rounded 4,560 internal edges to the preceding bin and included 512 top endpoints. |
| [Hexadecimal floats](review-wave86.md#evidence) | Compare subnormal magnitudes separately from signs. Kiln interprets `1p+1` as 2. The tested Boost parser returns 10. Exact integer midpoint checks cover binary exponents. |
| [Affine image sampling](review-wave89.md#evidence) | Two neighbors of half-integers rounded differently in GIL. Kiln uses the mathematical sampling footprint. |

Measurements use the [individual wave protocols](review-wave59.md#reproduction).
When only a transformed or composed reference is available, the reviews
describe its extra work and omissions. Results depend on inputs, width
and processor. For example, the [image derivatives](review-wave87.md)
improved on AMD and slowed on Intel for the measured radius-three,
width-eight responses.
