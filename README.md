# mojo-datastructures

A CPU-first, pure Mojo **1.1.0** library of data structures and algorithms that
supplement the standard library. Inspired by Boost, with two tracks: dependable
common structures with documented complexity, and measured SIMD implementations.
Boost C++ is the sole external design and comparison target for now.

This is an initial foundation, not a complete Boost equivalent. The first
implementation is `DisjointSet`: union by size with iterative path compression,
O(n) storage, and O(α(n)) amortized merge/connectivity/size operations. Invalid
IDs raise errors; connectivity queries mutate storage to compress paths.

```sh
pixi install --locked
pixi run test
pixi run example
pixi run build
```

```mojo
from datastructures import DisjointSet

def main() raises:
    var sets = DisjointSet(5)
    _ = sets.merge(0, 4)
    print(sets.same(0, 4))
```

Run consumers with `pixi run mojo run -I src your_program.mojo`. The build task
precompiles `build/datastructures.mojoc` for this compiler version. The initial
Pixi environment targets Linux x86-64; other platforms have not been validated.

See the [research and roadmap](docs/roadmap.md) for stdlib gaps, common structures,
SIMD candidates, and complexity targets; [references](docs/references.md) for
pinned comparison sources; and [AGENTS.md](AGENTS.md) for development rules.

Upstream sources live in `sources/`, scratch work in `experiments/`, and profiling
outputs in `profiling/`. These directories are gitignored and unnecessary for
building or testing the library. The library has no Python, C++, or Rust runtime
dependency. Pixi manages the compiler/toolchain.
