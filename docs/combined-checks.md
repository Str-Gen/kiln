# Combined checks through E232 and F204

The December 27, 2026 run used the code, tests, examples, benchmarks and
Pixi files at [`40e1f8f`](https://github.com/Str-Gen/kiln/commit/40e1f8f2b5fbbdb9ff7f8651578036836a7192c0).
Each of two Linux x86-64 hosts built its own package from a fresh archive.
Both had an AMD Ryzen Threadripper PRO 9955WX, Pixi 0.85.0 and
Mojo 1.3.0 (`421b1046`).

## Fast iteration

Use the task matching the operation. For example, a change to the
[triangular solver](banded-triangular.md) starts with two commands.

```sh
pixi run --locked test-triangular-solve
pixi run --locked example-triangular-solve
```

These commands read `src` directly. A package rebuild is unnecessary for
this loop. Choose another example from the [topic index](examples.md)
and look up its corresponding test in [Pixi](../pixi.toml). Use the
named command to retain its floating-point options.

For a package check, build once and run the same client with `-I build`.

```sh
pixi run --locked build
pixi run --locked mojo run --fp-mode contract=off -I build tests/test_triangular_solve.mojo
pixi run --locked mojo run --fp-mode contract=off -I build examples/triangular_solve.mojo
```

## Combined coverage

The [earlier combined tree](https://github.com/Str-Gen/kiln/commit/9f0a100f67d5045d46952e14fb3e970b7023cf2a)
had 412 test runners and 410 examples through E092 and F056. Since
then the two development branches added 288 pairs of tests and examples.

| Group | Assignments | New runners | New cases | New examples |
|---|---|---:|---:|---:|
| Numerical methods | E093–E232 | 140 | 433 | 140 |
| Algorithms and data structures | F057–F204 | 148 | 450 | 148 |
| **Total** | | **288** | **883** | **288** |

Each runner and example is reachable once from its top-level task. The
[public imports](../src/datastructures/__init__.mojo) cover all 1,419
names from the two branches. Each name appears once. The existing
708 imports in [the previous main branch](https://github.com/Str-Gen/kiln/commit/69fe87a6c5b3bf64e37d154dca2143e6401a2915)
still refer to the same module and symbol. A client importing all 1,419
names ran from both `src` and the built package.

| Check | Result per host |
|---|---|
| Locked install and format | 2,266 Mojo files unchanged |
| Package build | 7,625,693 bytes, identical digest on both hosts |
| Test runners | 700 passed |
| Cases with a TestSuite summary | 3,026 passed, none failed or skipped |
| Standalone runners included in the 700 | B-tree, owned B-tree and ball-tree invariants passed |
| Examples | 698 passed |
| Focused package clients | 28 tests and 28 examples passed |
| Expected compilation failures | All [13 invalid clients](../tests/compile_fail) rejected for invalidated references, immutable writes or negative capacity |
| Benchmark drivers | 266 optimized builds succeeded |

The parallel check resolved the `test` and `example` dependency lists in
`pixi.toml`, ran the registered commands with seven workers and recorded
an exit code per task. The two 1,398-task runs took 531.6 and 531.2
seconds. Those times exclude setup, package compilation and package
clients. Use these commands for the package build and full native suite
with Pixi’s own scheduling.

```sh
pixi install --locked
pixi run --locked fmt
pixi run --locked build
pixi run --locked test
pixi run --locked example
```

Both top-level tasks also passed directly through Pixi on each host.
The task lists matched the parallel runs. One host then repeated all
1,398 tasks with `-I build`. Test case names agreed across these runs.
All 698 example outputs matched byte for byte between source builds.
The [wall timer](../examples/wall_timer.mojo) was the only example with
different output in the package run. It printed 20 and 40 nanoseconds
in two live measurements. The [timer tests](../tests/test_wall_timer.mojo)
use fixed readings to check exact results.

For [benchmark drivers](../benchmarks), we ran
`mojo build -O3 --fp-mode contract=off` with `-I src` on one host and
`-I build` on the other. For comparison timings and differences from Boost, see
the [per-wave reviews](roadmap.md#remaining-work). Compilation checks
alone provide no performance evidence.

## Additional checks across the pair

- **Generic x86-64.** All 700 test runners compiled and ran on one host
  with `-O3 --target-triple x86_64-unknown-linux-gnu --target-cpu x86-64`.
  Each retained its registered import path and floating-point options.
  The same 3,026 cases and three standalone checks passed.
- **AddressSanitizer.** The hosts split the 700 runners. Each compiled
  with `mojo build -O3 --sanitize address` and its usual task options.
  Every runner passed on its first launch, with the same cases as in
  the native suite. No address errors were reported.
- **ThreadSanitizer.** Four [handoff](handoff.md) runners covered 14
  cases. Each completed three times with no race report. Startup was
  unreliable on this host. In the diagnostic run, ThreadSanitizer
  rejected 14 memory mappings and faulted once during initialization,
  before any test ran. These starts are excluded from the 12 completed
  invocations. We used `-O3 --sanitize thread -Xlinker -no-pie` and
  checked failures under GDB with address randomization enabled.
  A control program that only printed a message also ran into mapping
  errors before reaching its entry point.
- **Arm64 objects.** The hosts produced 1,664 objects for `aarch64-unknown-linux-gnu`
  and 1,664 for `arm64-apple-macosx14.0.0`. Both sets include every
  test runner, example and benchmark driver. Each build used `-I src`,
  `-O3 --fp-mode contract=off --target-cpu generic --emit object` and
  the indicated `--target-triple`. We inspected every ELF or Mach-O
  header. Linking and execution on either Arm target remain unverified.

## Where Boost and Kiln differ

An [implemented module](boost.md) has at least one core operation.
For callers depending on edge behavior, the following differences are
especially useful to check.

| Operation | Kiln behavior | Evidence |
|---|---|---|
| Exact fraction to binary64 | Round directly on the subnormal grid. The last bit differed in 386 tiny cases. | [Fraction conversion](e-series/review-wave39.md) |
| Decimal64 adjacency | Step to the nearest representable decimal. The reference skipped a nearer value in 218 subnormal cases. | [Decimal arithmetic](e-series/review-wave43.md) |
| Log-space sums | Adding negative infinity to a finite log value preserves the finite value. A reduction over negative infinities returns negative infinity. | [Log transforms](e-series/review-wave53.md) |
| Lexical POSIX paths | Treat any run of leading slashes as one root. For `../a/..`, return `..` immediately. The reference returns `../` on the first pass. | [Path policy](f-series/review-wave31.md) |
| Progress display | Print the first star when completion reaches 2%. For one unit out of 100 the pinned display already prints a star. | [Writer thresholds](f-series/review-wave51.md) |

Use the [reference procedures](references.md) for seeds, domains,
precision and revision pins. Matching a finite panel only covers those
inputs and the specified comparison rules.

## Source identity

The locked dependency graph was unchanged. Each host checked the
source manifest before and after formatting. To reproduce the hashes,
start with an unmodified checkout of the revision above.

```sh
find src tests examples benchmarks -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum
sha256sum pixi.toml pixi.lock build/datastructures.mojoc
```

| Artifact | SHA-256 |
|---|---|
| File manifest in bytewise path order | `740da836f9ac22f6793e93b834cedce7465c4756514bf1e96b5fdc2998cf3290` |
| `pixi.toml` | `6467301f1856f84220517a6ae28d0dfdc33ec796188a0e04b89c60723c5221e5` |
| `pixi.lock` | `0ae459070d51a45477a99c4139bfee34b8b9108f7417c0814664321f84b04aa0` |
| Built package on these hosts | `4e31b056096424745d984cfb3a0be11c8f07437c7c19810b75900e610f300aa3` |
