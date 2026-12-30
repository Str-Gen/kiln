# Verification from F205

The [roadmap](../roadmap.md#blue0-after-horizon) links the individual
reviews. A full wave contains four operations. See the
[F205–F431 verification record](checks-f205-f431.md) for the
latest partial wave, checks across components and resume point.
The [earlier combined checks](../combined-checks.md) cover a different
source snapshot.

## Frozen builds

Use Mojo 1.3.0 (421b1046) and `pixi.lock` SHA-256
`0ae459070d51a45477a99c4139bfee34b8b9108f7417c0814664321f84b04aa0`.
Use a fresh archive of the commit named in each review. Run
`pixi install --locked --offline` with the packages cached.
For a serial reproduction use the following commands at the project root.

```sh
pixi run --locked fmt
pixi run --locked build
pixi run --locked test
pixi run --locked example
pixi run --locked mojo run -I build examples/connecting_edges.mojo
pixi run --locked mojo run -I build tests/test_connecting_edges.mojo
```

Replace the example and test with each new pair. Check that the input
hashes have not changed. For the AMD wave checks expand the test and
example dependency lists once, run the exact leaf commands with one
compiler thread each inside the locked environment and require success
from every runner. Compare their paths against all top-level native
entry points. Check top-level exports for duplicate names and compile
a consumer importing them all with both `-I src` and `-I build`. Build
all maintained benchmark entry points with `mojo build -j 1 -O3 -I src`.
Each wave also checks the affected pairs against the precompiled package.

For portability checks compile the new native pairs with `-O3 -I src`
and `--emit object`. Use `--target-triple aarch64-unknown-linux-gnu`
or `--target-triple arm64-apple-macosx14.0.0`, both with
`--target-cpu generic`. Check the object headers. Neither ARM target
ran. Separately run new tests on AMD with generic x86-64 code and with
`--sanitize address`. Require the negative probes under
`tests/compile_fail/` with entry points to fail and check the new
diagnostics. Intel checks use the
[serialized archive runner](../../prompts/intel-check.sh) with the
four pairs, build and packaged examples. Individual review counts
refer to the F branch. Combining two branches requires separate checks.

## Timings and storage

The default uses one application thread on Linux CPU 3,
either an AMD Ryzen Threadripper PRO 9955WX core with AVX2 and
AVX-512 or an Intel Core Ultra 7 255H performance core with AVX2.
The parallel sorting drivers in [wave 75](review-wave75.md)
and [wave 91](review-wave91.md) use CPUs 0 through 3 with
explicit worker budgets. Run timings in isolation, separately
from validation. Use the same source revision, inputs and warmup
schedule on each machine.

```sh
mkdir -p build
pixi run --locked mojo build -j 1 -O3 -I src benchmarks/bounded_selection.mojo -o build/native
taskset -c 3 build/native
```

Substitute the linked driver in each review. Use the
[reference procedures](../references.md#boostgraph-augmentation-and-clustering)
for the Boost programs. Compile those with GCC 13.3.0 on AMD or
16.2.1 on Intel and `-std=c++20 -O3 -march=native -DNDEBUG`. Check
the include dependencies against the recorded module revisions. Use
three fresh processes per binary, alternating which binary runs first.
Discard two warmup samples and retain seven samples per process.
Compare consumed checksums before timing analysis. Tables report the
median and median absolute deviation (MAD) over 21 per-sample means.

Report executable text bytes from `size`, elapsed compile seconds
including the Pixi launcher for Mojo, and peak process RSS in KiB.
Compilation measurements describe a single build. Binary sizes include
all specializations, driver and validation code. RSS includes runtime
and input buffers. For separate allocation checks, count
`KGEN_CompilerRT_AlignedAlloc` entries with a debugger breakpoint
and a large ignore count. This counts Mojo aligned allocation requests.
Generic libc heap profiles missed these allocations. Exclude instrumented
runs from timing. Raw local data stays under `profiling/`. No comparison
checkout, remote host or profiler is required for library use.
