# Kiln

Kiln is a CPU-first library of data structures and algorithms for **Mojo 1.3.0**.
Import `datastructures`. Boost C++ provides design references and independent
comparisons. Kiln builds and runs without Boost.

[Quick start](#quick-start) · [Examples by topic](docs/examples.md) ·
[Public API](src/datastructures/__init__.mojo) · [Roadmap](docs/roadmap.md) ·
[CPU measurements](docs/algorithm-benchmarks.md)

## Boost and Kiln at a glance

Each row shows how many Boost modules in that family have at least one core
operation implemented in Kiln. The [inventory](docs/references.md#boost-module-inventory)
counts each module once. Follow a family for APIs and gaps, or see
[Boost’s overlapping categories](docs/boost-categories.md).

| Boost family | Modules implemented |
|---|---:|
| [Algorithms, iterators and ranges](docs/boost.md#algorithms-iterators-and-ranges) | 4/4 |
| [Containers and data structures](docs/boost.md#containers-and-data-structures) | 15/18 |
| [Graphs and property maps](docs/boost.md#graphs-and-property-maps) | 2/4 |
| [Geometry and images](docs/boost.md#geometry-and-images) | 3/3 |
| [Statistics, random numbers and mathematics](docs/boost.md#statistics-random-numbers-and-mathematics) | 4/4 |
| [Arrays and numerical methods](docs/boost.md#arrays-and-numerical-methods) | 4/4 |
| [Numbers and conversions](docs/boost.md#numbers-and-conversions) | 11/11 |
| [Strings and parsing](docs/boost.md#strings-and-parsing) | 8/12 |
| [Data formats, dates and checksums](docs/boost.md#data-formats-dates-and-checksums) | 9/9 |
| [Concurrency and parallelism](docs/boost.md#concurrency-and-parallelism) | 2/9 |
| [Networking and services](docs/boost.md#networking-and-services) | 1/6 |
| [System and application support](docs/boost.md#system-and-application-support) | 7/13 |
| [Memory and value types](docs/boost.md#memory-and-value-types) | 1/7 |
| [Functions and expressions](docs/boost.md#functions-and-expressions) | 1/13 |
| [Generic programming](docs/boost.md#generic-programming) | 1/19 |
| [Language support and testing](docs/boost.md#language-support-and-testing) | 2/20 |
| [Accelerators and bindings](docs/boost.md#accelerators-and-bindings) | 0/3 |
| **Total** | **75/159** |

## Quick start

```sh
pixi install --locked
pixi run example-dsu
pixi run test-dsu
```

```mojo
from datastructures import DisjointSet

def main() raises:
    var sets = DisjointSet(5)
    _ = sets.merge(0, 4)
    print(sets.same(0, 4))  # True
```

### Import one structure

Each structure lives in a module named after it, and importing that module
brings in only what it needs. The package root exports the same names.

```mojo
from datastructures.binomial_heap import BinomialHeap

def main() raises:
    var heap = BinomialHeap[Int]()
    for key in [7, 2, 9]:
        _ = heap.insert(key)
    print(heap.minimum())  # 2
    print(heap.extract_min())  # 2
```

Operations carry their textbook names: `insert`, `search`, `delete`,
`minimum`, `maximum`, `successor` and `predecessor` on ordered sets,
`extract_min`, `decrease_key` and `union` on heaps, `enqueue` and `dequeue`
on queues, and `make_set`, `find_set` and `union` on disjoint sets. Shorter
names such as `push`, `pop` and `merge` do the same work.

Run a file with `pixi run mojo run -I src your_program.mojo`.
For a precompiled package, run `pixi run build` and use `-I build`.
The lockfile targets Linux x86-64 and macOS on Apple silicon. Tests and examples
pass on both (AMD Ryzen 9 5950X and Apple M2 Pro). Run one test with its named task
in [pixi.toml](pixi.toml), or use `pixi run test` for the whole suite.

See the [project map](docs/kiln.md), [development guide](AGENTS.md)
and [other Kiln algorithms](docs/boost.md#other-kiln-algorithms).

## License

Kiln is licensed under [Apache-2.0](LICENSE).
