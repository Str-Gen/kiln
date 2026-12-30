# Coverage by Boost category

Choose the [README families](../README.md#boost-and-kiln-at-a-glance)
to count each module once. Use this table to look up Boost's own category
names. For example, [Graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/meta/libraries.json)
appears under Algorithms, Containers and Iterators. Its Kiln operations
count once in each of those rows and once in the README's
[Graphs and property maps](boost.md#graphs-and-property-maps) family.

Each fraction counts modules with a [core operation in Kiln](boost.md)
among the modules carrying the tag. A module only needs a subset of its
API to qualify. The same module can appear in several rows.

| Boost category | Modules implemented | Modules with Kiln operations |
|---|---:|---|
| `Algorithms` | 9/11 | `algorithm`, `geometry`, `gil`, `graph`, `histogram`, `polygon`, `qvm`, `range`, `sort` |
| `Asynchronous` | 0/1 | — |
| `Awaitables` | 0/1 | — |
| `Concurrent` | 3/16 | `asio`, `atomic`, `lockfree` |
| `Containers` | 18/24 | `bimap`, `bloom`, `circular_buffer`, `container`, `gil`, `graph`, `icl`, `intrusive`, `json`, `multi_array`, `multi_index`, `poly_collection`, `property_map`, `property_tree`, `ptr_container`, `static_string`, `unordered`, `url` |
| `Coroutines` | 0/1 | — |
| `Correctness` | 1/7 | `safe_numerics` |
| `Data` | 14/22 | `bimap`, `container`, `fusion`, `geometry`, `heap`, `histogram`, `icl`, `json`, `multi_index`, `polygon`, `property_tree`, `ptr_container`, `url`, `uuid` |
| `Data structures` | 1/1 | `dynamic_bitset` |
| `Domain` | 5/5 | `chrono`, `crc`, `date_time`, `units`, `uuid` |
| `Emulation` | 1/14 | `scope` |
| `Error-handling` | 0/5 | — |
| `Function-objects` | 2/13 | `hof`, `signals2` |
| `Generic` | 3/13 | `gil`, `property_map`, `qvm` |
| `IO` | 10/14 | `asio`, `assign`, `endian`, `format`, `io`, `iostreams`, `json`, `program_options`, `serialization`, `url` |
| `Image-processing` | 1/1 | `gil` |
| `Inter-language` | 0/1 | — |
| `Iterators` | 4/6 | `gil`, `graph`, `iterator`, `tokenizer` |
| `Math` | 20/21 | `accumulators`, `decimal`, `endian`, `geometry`, `histogram`, `int128`, `integer`, `math`, `multi_array`, `multiprecision`, `numeric/conversion`, `numeric/interval`, `numeric/odeint`, `numeric/ublas`, `polygon`, `qvm`, `random`, `ratio`, `rational`, `safe_numerics` |
| `Memory` | 2/3 | `align`, `pool` |
| `Metaprogramming` | 2/15 | `fusion`, `hof` |
| `Miscellaneous` | 8/15 | `charconv`, `convert`, `endian`, `lexical_cast`, `logic`, `numeric/conversion`, `program_options`, `timer` |
| `Parsing` | 1/2 | `parser` |
| `Patterns` | 3/5 | `flyweight`, `scope`, `signals2` |
| `Preprocessor` | 0/3 | — |
| `Programming` | 0/7 | — |
| `State` | 1/2 | `statechart` |
| `String` | 9/14 | `algorithm`, `charconv`, `convert`, `format`, `iostreams`, `lexical_cast`, `regex`, `static_string`, `tokenizer` |
| `System` | 4/11 | `chrono`, `date_time`, `filesystem`, `nowide` |
| `Workarounds` | 0/1 | — |

## Reproducing the counts

1. Take the 159 gitlinks under `libs/` in the
   [inventory revision](references.md#boost-module-inventory).
   Read `meta/libraries.json` at each module's pinned commit. Use
   [`.gitmodules`](https://github.com/boostorg/boost/blob/0a88d6c4156283adb7e9333321bae8c9824a443c/.gitmodules)
   for repository names, including the nested numerical libraries.
2. Collect the union of `category` values in each file. Some modules
   supply an array of records, as in
   [Algorithm](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/meta/libraries.json).
   Collapse repeated tags within a module. Preserve spelling and case.
3. For each category, count distinct modules with that tag. Intersect
   them with the entries marked `Implemented` in the [module tables](boost.md).

The 158 metadata files contain 175 records and 30 distinct category names.
Of those modules, 71 have more than one tag. The
[Headers build target](https://github.com/boostorg/headers/tree/95930ca8f5d144fe345a2ad7a2a7728b8c3e5cd5)
has no category file. It still counts in the README. Adding these rows
would yield 122 of 255 module and category pairs, including repeated
modules. The distinct module count is **75/159**.

A second reading at the
[December 27 reference revision](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
found the same module paths. Six gitlinks changed. Context, Coroutine2,
Fiber, Filesystem, Interval and URL kept identical category metadata.
