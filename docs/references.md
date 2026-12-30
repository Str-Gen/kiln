# Boost comparison references

CLRS, [*Introduction to Algorithms*](https://mitpress.mit.edu/9780262046305/introduction-to-algorithms/),
guides topic selection, algorithmic invariants, correctness, and complexity.
Record the edition and section for specific claims; textbook guidance does not
constitute an executable comparison or measured performance evidence.

Boost C++ is the sole external implementation design and comparison target for now, including
SIMD work. Independent native correctness models remain appropriate. If no
suitable Boost counterpart is identified, record the gap and defer comparison.
Reference sources and harnesses live in gitignored `sources/` and are never
runtime dependencies of the Mojo library.

## Boost module inventory

The [README totals](../README.md#boost-and-kiln-at-a-glance) and
[module inventory](boost.md) use the
[Boost superproject](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c/libs)
at `0a88d6c4156283adb7e9333321bae8c9824a443c` under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/0a88d6c4156283adb7e9333321bae8c9824a443c/LICENSE_1_0.txt).
Count one Git submodule under `libs/` per entry, including each nested
`numeric/*` module and infrastructure such as `headers`. The entries name
repository paths, so the total can differ from a count of published libraries.

An implemented subset has a public Kiln API for an operation central to
that module. A related API solves a narrower problem or has a different
ownership model. For example, an owning AVL set cannot act as an intrusive
index over the caller's nodes. A comparison helper, a private implementation
detail or a Mojo standard library facility alone earns no entry in either
group. [Decimal text conversion](decimal.md) corresponds to Charconv.
[Decimal arithmetic](decimal64.md) supplies a separate Decimal subset.
Likewise, [interval sets](interval-algebra.md) and [interval arithmetic](real-intervals.md)
cover ICL and Numeric.Interval respectively.

From the project root, check the paths against a local copy of that tree.
Keep duplicates in the comparison so a repeated entry also fails the check.
Each table uses inline code for module paths. No Boost build is needed.

```bash
export LC_ALL=C
rev=0a88d6c4156283adb7e9333321bae8c9824a443c
diff -u \
  <(git -C sources/boost ls-tree -r "$rev" libs |
    awk '$1 == "160000" {sub(/^libs\//, "", $4); print $4}' | sort) \
  <(awk -F'|' '/^\| `/ {print $2}' docs/boost.md |
    grep -oE '`[a-z0-9_/]+`' | tr -d '`' | sort)
```

To reproduce the numerator and denominator for each family, count module
paths in the first column and restrict the numerator to implemented rows.

```sh
awk -F'|' '
  function row() {
    if (total) printf "%s %d/%d\n", family, implemented, total
  }
  /^## / { row(); family = substr($0, 4); implemented = total = 0 }
  /^\| `/ {
    n = gsub(/`[a-z0-9_\/]+`/, "", $2)
    total += n
    if ($3 == " Implemented ") implemented += n
  }
  END { row() }
' docs/boost.md
```

This checks names and multiplicities only. Review each row against
[exports](../src/datastructures/__init__.mojo), examples and the linked
contracts when adding an API. The comparison notes below identify the
revisions actually tested, including older releases.

## Boost.Container: flat ordered containers

- Repository: https://github.com/boostorg/container
- Boost **1.85.0**, exact Container module revision:
  `6e697d796897b32b471b4f0740dcaa03d8ee57cc`.
- Inspected files:
  [flat_set.hpp](https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/flat_set.hpp),
  [flat_map.hpp](https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/flat_map.hpp),
  [detail/flat_tree.hpp](https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/detail/flat_tree.hpp).
- Complete dependency distribution:
  https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Use the archive recreation procedure below; preserve Boost Software License
  1.0 and notices under `sources/boost_1_85_0/`. No system Boost headers.
- Stdlib: Modular tag `mojo/v1.1.0`, exact revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, repository
  https://github.com/modular/modular. Inspected
  `Mojo/stdlib/std/collections/__init__.mojo` and `collections/list.mojo`;
  inspection copies and Apache 2.0 with LLVM Exceptions notices remain in
  `sources/mojo-stdlib/`. The installed package contains `std.mojoc`; compiler
  validation uses Mojo **1.1.0 (8189361e)**.

The [native contract](flat-containers.md) records CLRS fourth-edition
§§2.1, 2.3 (exercise 2.3-6), 10.1 and 16.4, invariants, bounds, ownership,
stdlib overlap and durable native tests. The publisher's
[selected solutions](https://mitp-content-server.mit.edu/books/content/sectbyfn/books_pres_0/11599/selected_solutions.pdf)
and [table of contents](https://mitp-content-server.mit.edu/books/content/sectbyfn/books_pres_0/11599/4e_toc.pdf)
verify exercise/section numbering. No textbook code is copied.

### Matching semantics and deterministic trace

Compare `FlatSet[Key]`/`FlatMap[Key,Int]` against
`boost::container::flat_set<Key,Less>`/`flat_map<Key,int,Less>` using default
vector-backed storage. `Key` has integer `rank` and `stamp`; comparison uses
only rank while native equality compares both fields. Duplicate set insertions
and map replacements must preserve the first key's stamp. Compare operation
results, membership, bounds, mapped values, sorted snapshots and independent
copies, not capacity, iterator invalidation or allocator behavior.

Recreate ignored runners `sources/flat-containers/compare.cpp` and
`experiments/flat-containers/tests/boost_trace.mojo` using this protocol:

1. Start empty set/map and wrapping UInt64 state **20260930**. Emit an initial
   snapshot using the emission procedure below.
2. For `step=0..1999`, advance
   `state=state*6364136223846793005+1442695040888963407` modulo 2^64.
   Set `rank=Int((state>>32)%65)-32`, key `(rank,step)`, value `-step`.
   Emit step. If `state%3==0`, remove that key from both containers; otherwise
   insert into the set and insert-or-assign into the map. Emit the set then map
   operation result as 0/1 (Boost erase count or insertion Boolean).
3. If `step%233==0`, clear both containers. Emit a snapshot.
4. If `step%97==0`, copy both containers, clear the originals, emit the copies,
   then move the copies back into the originals.

Snapshot emission: emit set size then `(rank,stamp)` for each sorted key;
map size then `(rank,stamp,value)` for each sorted entry. For each query rank
`-33..33` and stamp `-1`, emit set membership, then map presence and its value
when present. Next emit set lower bound, set upper bound, map lower bound, map
upper bound: for each emit a presence flag followed, when present, by
`(rank,stamp)` for set results or `(rank,stamp,value)` for map results. All
integers are decimal, one per line with a final newline; no headings.
Native missing optionals correspond to Boost end iterators. Full byte streams
must agree. Native tests separately cover numeric limits, strings and owning
nested values outside this trace.

```sh
mkdir -p profiling/flat-containers
c++ -std=c++17 -O2 -fno-strict-aliasing -Wall -Wextra -pedantic \
  -I sources/boost_1_85_0 -MD -MF profiling/flat-containers/boost.d \
  sources/flat-containers/compare.cpp -o profiling/flat-containers/compare
pixi run mojo build -O3 -I src \
  experiments/flat-containers/tests/boost_trace.mojo \
  -o profiling/flat-containers/mojo-trace
profiling/flat-containers/compare > profiling/flat-containers/boost.out
profiling/flat-containers/mojo-trace > profiling/flat-containers/mojo.out
cmp profiling/flat-containers/boost.out profiling/flat-containers/mojo.out
sha256sum profiling/flat-containers/boost.out profiling/flat-containers/mojo.out
```

Validation on 2026-09-30: both **2,472,305-line** streams matched with SHA-256
`cb8bebbf9a4b627b4b124b090a8cdfdc967f4b3b9b05952e943836c3b46393dc`.
The archive checksum was verified and all **110 Boost dependency headers** in
the C++ dependency manifest were byte-compared against it; none were system
Boost headers. GCC **16.2.1 20260810** requires the recorded
`-fno-strict-aliasing` configuration for this comparison: ordinary `-O2` produced
inconsistent flat-map iteration even in a single-entry reproducer. The complete
trace also matched at `-O0`. This observation does not identify a root cause in
GCC or Boost and is not a Mojo performance result. All raw outputs, binaries
and the reproducer remain ignored under `profiling/` and `sources/`.

## Boost.Graph disjoint sets

- Repository: https://github.com/boostorg/graph
- Local checkout: `sources/boost-graph/`
- Pinned revision: `e50c95a1ea8221e5f9c5ec14ab9b979b1d79d14a`
- Source: [`include/boost/pending/disjoint_sets.hpp`](https://github.com/boostorg/graph/blob/e50c95a1ea8221e5f9c5ec14ab9b979b1d79d14a/include/boost/pending/disjoint_sets.hpp)
- Supporting source: `include/boost/pending/detail/disjoint_sets.hpp`
- License: Boost Software License 1.0; retain `LICENSE` and source notices.

Recreate the source checkout:

```sh
mkdir -p sources
git clone https://github.com/boostorg/graph.git sources/boost-graph
git -C sources/boost-graph checkout --detach e50c95a1ea8221e5f9c5ec14ab9b979b1d79d14a
```

This module checkout supports source inspection. Compiling a C++ harness also
requires compatible Boost dependencies; record their versions when adding it.

Mojo currently uses union by size and iterative full path compression. Boost
uses union by rank, configurable compression, and property-map storage, with a
storage-owning variant available. Compare connectivity over identical traces,
not arbitrary representative IDs. If component sizes/counts enter a timed
workload, include equivalent accounting in the Boost implementation.

Native tests use an independent label-replacement partition model and cover
empty/invalid inputs, duplicate/self merges, and independent copies. No Boost
differential test or comparative benchmark has been run yet.

## Additional targets

### Boost.Intrusive: binary search tree

`boost::intrusive::bstree` is explicitly unbalanced. Its intrusive node ownership
differs from the Mojo tree's owning buffer; it is a semantic comparison target,
not evidence of equal allocation costs. The local 3,335-operation comparison
passed; [protocol and results](binary-search-tree.md) document reproduction.

| Repository | Local directory | Pinned revision |
|---|---|---|
| https://github.com/boostorg/intrusive | `sources/boost-intrusive/` | `cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5` |
| https://github.com/boostorg/config | `sources/boost-config/` | `1a75a3e2ed18a49b3257fa0ce93cde590d1efac4` |
| https://github.com/boostorg/move | `sources/boost-move/` | `de5bd73ac4779aba2ef616917d7476f6970a66af` |
| https://github.com/boostorg/assert | `sources/boost-assert/` | `612d35df55376c6412f0477ed62d4d241f8861b7` |

Clone each repository into the listed directory and check out its revision with
`git -C <directory> checkout --detach <revision>`. All use the Boost Software
License 1.0; preserve their notices. Primary sources:
[bstree.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/bstree.hpp)
and [bstree_algorithms.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/bstree_algorithms.hpp).

### Boost.Intrusive: red-black tree

The red-black tree comparison uses the same Intrusive/Config/Move/Assert
revisions listed above, with `boost::intrusive::rbtree` and `set_base_hook<>`.
Sources: [rbtree.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/rbtree.hpp)
and [rbtree_algorithms.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/rbtree_algorithms.hpp).
The 3,335-operation semantic comparison passed; [protocol and validation](red-black-tree.md)
also document native invariant and memory-safety checks. This is not a timing
comparison: Boost's intrusive ownership differs from the Mojo owning container.

### Boost.Geometry: spatial-query comparison

BallTree uses Boost.Geometry's **R-tree** as an external semantic spatial-query
oracle, not as a ball-tree implementation or performance-equivalent index. No
ball-tree counterpart was established by searches for `ball.?tree` over Boost
1.85.0 public headers/Geometry sources and the spatial-index documentation.

| Repository / distribution | Exact revision |
|---|---|
| https://github.com/boostorg/boost | `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf` (1.85.0) |
| https://github.com/boostorg/geometry | `f82eb32da79641697583a43be9988d7517d8553c` (1.85.0) |
| All Boost header dependencies | Complete 1.85.0 release archive; no system Boost headers mixed in |

Relevant Geometry files under `include/boost/geometry/index/`:
[`rtree.hpp`](https://github.com/boostorg/geometry/blob/f82eb32da79641697583a43be9988d7517d8553c/include/boost/geometry/index/rtree.hpp),
`predicates.hpp`, `detail/rtree/visitors/distance_query.hpp`, and
`detail/rtree/visitors/spatial_query.hpp`. The release archive's `rtree.hpp` was
byte-compared with the pinned source. Verified query semantics are described in
[Boost 1.85 query documentation](https://www.boost.org/doc/libs/1_85_0/libs/geometry/doc/html/geometry/spatial_indexes/queries.html).

Recreate the ignored reference source tree:

```sh
mkdir -p sources
curl -fL https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2 \
  -o sources/boost_1_85_0.tar.bz2
sha256sum sources/boost_1_85_0.tar.bz2
tar -xjf sources/boost_1_85_0.tar.bz2 -C sources
```

Verify SHA-256 before extracting:
`7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
All Boost code uses Boost Software License 1.0. Retain `LICENSE_1_0.txt` and
header notices. No upstream implementation is copied into the Mojo library.

The local C++ adapter is `sources/ball-tree/compare.cpp`. Its native trace producer
is `experiments/ball-tree/tests/production_trace.mojo`; both are deliberately
ignored. Reconstruct them from this protocol when needed after a clean checkout:

1. For i=0..128, append `(x,y)=((17*i)%31-15,(11*i)%23-11)` with ID i.
   Append `(3,4)`, `(-3,-4)`, `(3,4)` with IDs 129,130,131. Mojo constructs
   `BallTree[2,3]`; Boost bulk-constructs
   `bgi::rtree<pair<Point,int>, bgi::quadratic<16>>` using Cartesian double points.
2. For q=0..39, query `((7*q)%19-9,(13*q)%17-8)`, except q=0 uses `(0,0)`.
   Query k values `[0,1,2,7,50,132,150]`, followed by radius values `[0,5,10,15,U(query,(3,4))]`.
3. U is exactly the outward-rounded binary64 recurrence in
   [the ball-tree numeric contract](ball-tree.md#exactness-and-floating-point-boundary-contract).
   C++ implements outward steps with `std::nextafter` and sqrt with `std::sqrt`,
   using contraction-disabled double arithmetic and no fast math.
4. Boost nearest output is not guaranteed sorted or stable at equal distances.
   For k>0, clamp k to n and obtain k seed records with `bgi::nearest(query,k)`.
   Recompute U for them; let tau be their maximum. Any global kth U is <=tau.
   Requery an axis-aligned box with endpoints `nextafter(q-tau,-inf)` and
   `nextafter(q+tau,+inf)` using `bgi::intersects(box)`. **Filter every candidate
   by U<=tau**, sort by `(U,ID)`, then truncate to k. k=0 directly returns empty.
5. Radius queries retrieve the corresponding outward box, **filter by U<=radius**,
   and sort by `(U,ID)`. Box membership alone is not a radius query. This protocol
   intentionally tests small finite inputs; Boost extreme-coordinate behavior is
   not assumed equivalent. Native tests separately exercise extreme inputs.
6. Emit each request header as four space-separated integers: q, kind (0 kNN,
   1 radius), argument (k or radius-list index), result count. Emit each hit as
   `ID unsigned-binary64-bit-pattern`, one per line. Compare all text exactly.

Commands after reconstructing those local runners:

```sh
mkdir -p profiling/ball-tree
c++ -std=c++17 -O2 -ffp-contract=off -I sources/boost_1_85_0 \
  sources/ball-tree/compare.cpp -o profiling/ball-tree/boost-compare
profiling/ball-tree/boost-compare > profiling/ball-tree/boost.out
pixi run mojo run --fp-mode contract=off -I src \
  experiments/ball-tree/tests/production_trace.mojo > profiling/ball-tree/production-mojo.out
diff -u profiling/ball-tree/boost.out profiling/ball-tree/production-mojo.out
```

The 480-request, 21,113-line comparison passed on Linux x86-64 Ryzen 9 5950X,
Mojo 1.1.0 (`8189361e`) and GCC 16.2.1 (20260810), on 2026-09-30. The adapter is
correctness machinery, not a fair performance benchmark; no speed claim is made.
Native tests, builds, and examples do not require these ignored reference files.

### Future components

The [roadmap](roadmap.md) identifies Boost.Container, Boost.DynamicBitset,
Boost.Graph, and Boost.Unordered candidates. Pin module revisions and build
dependencies before reporting comparisons; moving links are discovery aids.

Experiment tests belong in `experiments/<experiment>/tests/`; profiling tests
belong in `profiling/<profile>/tests/`. Only durable library-contract tests
enter global `tests/`. Raw results stay under `profiling/`, with reproducible
methodology and conclusions in tracked documentation.

Preserve applicable Boost notices when adapting source. The project's own
license has not yet been selected.

## Boost.Container: B-tree ordered-set semantics

The Boost.Container inventory and its `options.hpp` list red-black, AVL,
scapegoat and splay tree choices; no direct B-tree counterpart was established.
Discovery reference:
https://www.boost.org/doc/libs/latest/doc/html/container/configurable_containers.html .
The pinned source below establishes the actual configuration used.

The oracle is `boost::container::set<int>` with default comparator/allocator and
**default red-black-tree structure**, using `set.hpp`, `options.hpp` and
`detail/tree.hpp`. This is an ordered-set semantic comparison, **not a B-tree
performance comparison**. Neither timing nor memory usage is compared.

All modules below come from https://github.com/boostorg/NAME at release tag
`boost-1.90.0`, with the following exact revisions. Each checkout resides at
`sources/boost-NAME/`; licenses/notices remain in the checkouts (Boost Software
License 1.0, https://www.boost.org/LICENSE_1_0.txt). The table includes the complete
local dependency checkout set, even modules not selected by Linux preprocessing.

| Module | Revision |
|---|---|
| assert | `e107bd7b556d72ef5273c17f4099198a28edaa4d` |
| config | `a7d5a9b05d70c9cfea980dc3539ca3d3461411b3` |
| container | `29323399657194e8968656ab85b47139ca722ec2` |
| container_hash | `060d4aea6b5b59d2c9146b7d8e994735b2c0a582` |
| core | `239953da9f0f11883f96548032b13ff0fd6453bb` |
| describe | `ee215421cb33a915620855cd892377e6d16c0fad` |
| intrusive | `c5f99d6890974c18f847756d52bf9c51e2da572f` |
| move | `754ef1f5ba347603cd2edd2d4659bc7bf978ff31` |
| predef | `e1211a4ca467bb6512e99025772ca25afa8d6159` |
| static_assert | `9a6a86efc8dea37083ed1a78fb0998673517cf4e` |
| throw_exception | `74bea78a391ccbba61d5287925c31a4ead1114d1` |
| type_traits | `67a6c32499866ea4485e249e8e406fb1348eb5d2` |
| winapi | `094612ee33a8dce960cd075537266fdb4788d059` |

Recreate each checkout with `git clone https://github.com/boostorg/NAME.git
sources/boost-NAME` followed by `git -C sources/boost-NAME checkout --detach SHA`.
The exact manifest is also at `sources/b-tree-comparison/revisions.tsv`.
The harness builds with GCC 16.2.1, `-std=c++17 -O2`, and explicit include paths
for these checkouts; no system Boost is used. This source/harness is external
comparison material only, never a Mojo runtime dependency.

Both native and C++ trace producers use unsigned 64-bit wraparound LCG state:
seed `20260930`, multiplier `6364136223846793005`, increment
`1442695040888963407`. After each update, key is `((state >> 32) % 384)-192`.
`(state >> 16) % 5` selects insert for 0/1, remove for 2/3, membership for 4.
For 12,000 operations, emit step, Boolean result as 0/1, unique size, and every
ascending key. `cmp` checks the entire traces byte-for-byte, not a hash. All keys
fit C++ int and Mojo Int. Native tests independently cover empty extrema,
ordering equivalence with unequal payloads, copies and ownership; these are not
inferred from the integer-only external trace.

Pinned primary sources: [set.hpp](https://github.com/boostorg/container/blob/29323399657194e8968656ab85b47139ca722ec2/include/boost/container/set.hpp),
[options.hpp](https://github.com/boostorg/container/blob/29323399657194e8968656ab85b47139ca722ec2/include/boost/container/options.hpp), and
[detail/tree.hpp](https://github.com/boostorg/container/blob/29323399657194e8968656ab85b47139ca722ec2/include/boost/container/detail/tree.hpp).

The production BTree contract and native validation commands are in [b-tree.md](b-tree.md).

## Fenwick tree

The native [FenwickTree contract and validation](fenwick-tree.md) records the
Mojo 1.1.0 stdlib source revision, relevant files, license, invariant proof,
and independent model procedure. No suitable Boost Fenwick counterpart has
been identified; external semantic and performance comparisons remain deferred.
No additional foreign implementation or runtime dependency is introduced.


## Boost.DynamicBitset: runtime-sized dense membership

- Repository: https://github.com/boostorg/dynamic_bitset
- Release: Boost 1.85.0; exact module revision:
  `8e20aa1462bf6dcadc338835df529a6d568431b1`.
- Relevant source:
  [`include/boost/dynamic_bitset/dynamic_bitset.hpp`](https://github.com/boostorg/dynamic_bitset/blob/8e20aa1462bf6dcadc338835df529a6d568431b1/include/boost/dynamic_bitset/dynamic_bitset.hpp),
  `include/boost/dynamic_bitset/detail/dynamic_bitset.hpp`,
  `include/boost/dynamic_bitset/detail/lowest_bit.hpp`.
- License: Boost Software License 1.0; preserve header notices and
  `LICENSE_1_0.txt`. Inspected header and license are under ignored
  `sources/boost-dynamic-bitset/`. No upstream code is copied into the library.
- All dependency headers come from the complete Boost 1.85.0 release archive
  specified above in the Geometry reference (same URL and SHA-256).
  Extract its `boost/` directory and `LICENSE_1_0.txt` into
  `sources/boost_1_85_0/`. The inspected module header was byte-compared with
  the archive header; no system Boost headers were mixed in.

Compare `boost::dynamic_bitset<std::uint64_t>` with `DynamicBitSet`.
Both use low-index-first membership, equal-size Boolean operations,
zero-filled shifts with counts >= size clearing the universe, prefix-preserving
resize with a supplied fill value, and vacuous `all()` on empty input. Boost
may retain capacity on shrink; Mojo rebuilds. The trace compares logical
semantics only. Invalid inputs are checked by native tests; Boost assertion
behavior is not used as an error-handling oracle.

Reconstruct ignored native/C++ runners from this protocol:

1. Start empty. Use unsigned 64-bit wraparound state, seed `20260930`,
   multiplier `6364136223846793005`, increment `1442695040888963407`.
2. For steps 0 through 5999 update state, then compute
   `op=(state>>32)%10`, `arg=(state>>16)%300`, `value=(state&1)!=0`.
3. op=0 resizes to arg with value. For op=1/2/3 and a nonempty bitset,
   choose i=arg%size and respectively set(i,value), reset(i), flip(i).
   op=4 complements all bits; op=5 shifts left by arg; op=6 shifts right.
4. Otherwise create an equal-size other bitset with bit i set iff
   `(i+step)%7 < 3`. op=7 takes AND, op=8 OR, all other cases XOR
   (including op=1/2/3 on an empty bitset).
5. After every step emit one line: step, size, count, any as 0/1, all as 0/1,
   then a bit string from index 0 upward. Separate fields with one space;
   an empty bitset ends with the space before the empty string, then newline.
   Compare full text byte-for-byte. The native sequence in
   `tests/test_dynamic_bitset.mojo` also provides the exact operation protocol.

```sh
mkdir -p profiling/dynamic-bitset
c++ -std=c++17 -O2 -I sources/boost_1_85_0 \
  sources/dynamic-bitset-comparison/compare.cpp \
  -o profiling/dynamic-bitset/boost-compare
profiling/dynamic-bitset/boost-compare > profiling/dynamic-bitset/boost.out
pixi run mojo run -I src experiments/dynamic-bitset/tests/boost_trace.mojo \
  > profiling/dynamic-bitset/mojo.out
cmp profiling/dynamic-bitset/boost.out profiling/dynamic-bitset/mojo.out
```

All 6,000 lines matched on 2026-09-30 with Mojo 1.1.0 (`8189361e`) and
GCC 16.2.1 (20260810), Linux x86-64. This is a semantic comparison, with no
performance or memory-efficiency claim. See [the contract](dynamic-bitset.md).

### SIMD kernels and fused intersection count

The SIMD work reuses the same Boost 1.85.0 module revision, archive, relevant
headers, and Boost Software License 1.0 above. Inspected the `count()`, Boolean
operators and block-storage implementation: this version has no public fused
intersection-count operation. Compare native fused count semantically with
`(a & b).count()`, while explicitly accounting for Boost's temporary allocation.
Also time native materialized AND+count to separate fusion from SIMD effects.

The SIMD semantic trace extends the original 6,000-step protocol by replacing
`arg=(state>>16)%300` with `%4099`. Run the same Boost operations; on the native
side use `bit_and[4]`, `bit_or[4]`, `bit_xor[4]` and `count[4]`, then repeat with
width 8. All other steps and the complete bit-string output remain unchanged.
Both 6,000-line native outputs matched Boost byte-for-byte on 2026-10-05.
Runners live in `experiments/simd-bitset/tests/` and `sources/simd-bitset/`;
outputs live in `profiling/simd-bitset/`.

The maintained native driver is `benchmarks/dynamic_bitset.mojo`; the external
C++ runner is reconstructed under `sources/simd-bitset/` from the complete
[benchmark protocol](dynamic-bitset-simd.md). Both use UInt64 blocks, equal
logical universes, identical seeded inputs, masked padding, owning Boolean
results, and consumed outputs. Width 1 is the native scalar baseline, with
compiler optimizations still enabled. No comparison treats SIMD width alone as
evidence of a faster container. Raw CSV, environment details and binaries stay
under `profiling/simd-bitset/`; native tests require none of them.

The pinned Mojo 1.1.0 stdlib inspection also covers `std/bit.mojo` (`pop_count`
uses `llvm.ctpop` for scalar or vector input), `std/collections/list.mojo`
(contiguous owning words), and `std/sys`'s compile-target `simd_width_of` API.
Only word alignment is assumed; no vector alignment promise is made for List
storage. All exercised widths compile with Mojo 1.1.0 (`8189361e`).

## Iterative segment tree

No suitable Boost segment-tree counterpart has been identified; external
comparison remains deferred. The [implemented contract](iterative-segment-tree.md)
records the CLRS fourth-edition foundation, inspected Mojo 1.1.0 stdlib revision
and files, ownership/monoid assumptions, native model procedure, and native
validation commands. It makes no external comparison or performance claim.

## Boost.Container: ordered map and multiset

- Repository: https://github.com/boostorg/container
- Release: Boost **1.85.0**, module revision
  `6e697d796897b32b471b4f0740dcaa03d8ee57cc`.
- Primary source files:
  [map.hpp](https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/map.hpp),
  [set.hpp](https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/set.hpp),
  [detail/tree.hpp](https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/detail/tree.hpp),
  [options.hpp](https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/options.hpp).
- License: Boost Software License 1.0. Preserve header notices and
  `LICENSE_1_0.txt` under ignored `sources/boost_1_85_0/`.
- **All header dependencies** come from the complete Boost 1.85.0 archive
  already pinned above (URL and SHA-256 in the Geometry section). No system
  Boost headers or mixed module releases are used. The archive map header was
  byte-compared against the exact module revision. Module source and release
  headers were inspected for insert-or-assign, duplicate insertion, bounds and
  default red-black-tree configuration.

Use `boost::container::map<Key,int,Less>` and
`boost::container::multiset<Key,Less>` with default allocator/tree options.
Key has integer `rank` and `payload`; Less compares **rank only**. The Mojo Key's
`==` compares both fields; its `<` compares rank only. Matching semantics:
map `insert_or_assign` preserves the original key and overwrites only the mapped
value; multiset unhinted insertion places a new value after existing equivalents.
To match `remove_one`, erase the `lower_bound` iterator if its rank matches;
do not erase all equivalents or select an arbitrary `find` result. `remove_all`
corresponds to erase-by-key. Boost exposes references/iterators while the Mojo
API copies query results; this comparison checks logical contents, not iterator
stability, allocation costs, error behavior or performance.

Reconstruct ignored runners `sources/ordered-collections/compare.cpp` and
`experiments/ordered-collections/tests/trace.mojo` using this exact protocol:

1. Start with an empty map and multiset. Unsigned 64-bit wraparound LCG seed
   `20260930`, multiplier `6364136223846793005`, increment `1442695040888963407`.
2. For step=0..5999 update state; q is Key(rank=`((state>>32)%33)-16`,
   payload=step); op=`(state>>16)%6`. The mapped value on insertion is step*7.
3. For op=0/1/2: map insert-or-assign; mr=1 if inserted, 0 if replaced;
   multiset insert q and br=1. For op=3: map erase q (mr=0/1); multiset
   remove oldest equivalent (br=0/1). For op=4: map erase q (mr=0/1);
   multiset remove all equivalents (br=removed count). For op=5: mr is map
   membership (0/1), br is multiset count; do not mutate.
4. Emit `step mr br map_size multiset_size`. Next emit
   `Q map_membership mapped_value multiset_membership multiset_count` for q,
   using -1 for a missing mapped value (stored values are nonnegative).
5. Emit map lower/upper bounds as `ML rank payload value` and `MU rank payload value`;
   emit multiset bounds as `BL rank payload` and `BU rank payload`.
   An absent bound emits only its tag and -1.
6. Emit every sorted map entry as `M rank payload value`, then every sorted
   multiset occurrence as `B rank payload`, including all equivalent payloads
   in insertion order. All fields are separated by one ASCII space, no trailing
   space; every record ends in newline. Then proceed to the next step.

```sh
mkdir -p profiling/ordered-collections
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  sources/ordered-collections/compare.cpp -o profiling/ordered-collections/boost-compare
profiling/ordered-collections/boost-compare > profiling/ordered-collections/boost.out
pixi run mojo run -I src experiments/ordered-collections/tests/trace.mojo \
  > profiling/ordered-collections/mojo.out
cmp profiling/ordered-collections/boost.out profiling/ordered-collections/mojo.out
```

On 2026-09-30, all **597,956 lines** for 6,000 operations matched with Mojo
1.1.0 (`8189361e`), GCC 16.2.1 (20260810), Linux x86-64. Both SHA-256 hashes:
`30d6c83e22929a9670053c885ecb23e65c948760e278bb3bf99d0e4d5036c632`.
The [native contract and tests](ordered-map-multiset.md) separately check owned
String/List payloads, missing errors, copies and structural invariants. All
external files are ignored and are unnecessary for default build/test/example.

## Boost.Graph: traversal algorithms

Foundation: CLRS, *Introduction to Algorithms*, **fourth edition §§20.2–20.4**.
The [native contract](graph-algorithms.md) records the shared graph interface,
invariants, complexity proofs, ordering, result ownership and native tests.

- Repository: https://github.com/boostorg/graph
- Boost **1.85.0**, exact graph module revision
  `a649be53bd90ab3365c6c0c44414c80907cfd8a1`.
- Inspected algorithm files:
  [breadth_first_search.hpp](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/breadth_first_search.hpp),
  [depth_first_search.hpp](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/depth_first_search.hpp),
  [topological_sort.hpp](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/topological_sort.hpp).
  Also `adjacency_list.hpp`, `compressed_sparse_row_graph.hpp`, `visitors.hpp`,
  and `exception.hpp` under the same `include/boost/graph/` prefix.
- All dependencies: complete release archive
  https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Recreate as documented in the spatial reference; preserve Boost Software
  License 1.0 and notices under `sources/boost_1_85_0/`. No system Boost headers.
- Stdlib source: Modular tag `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, https://github.com/modular/modular.
  `Mojo/stdlib/std/collections/__init__.mojo` and `collections/list.mojo`
  supply the inspected export inventory and preallocated List operations.
  Copies and Apache 2.0 with LLVM Exceptions notices remain under
  `sources/mojo-stdlib/`. Validation uses installed Mojo **1.1.0 (8189361e)**.

### Matched configuration and trace

Use `boost::adjacency_list<vecS,vecS,directedS>` and
`boost::compressed_sparse_row_graph<directedS>` with default properties and
allocators. Feed both representations identical edges sorted by source then
destination, preserving duplicates; construct Boost CSR with `edges_are_sorted`.
Native CSR is copied from native adjacency storage. Canonicalizing input order
aligns tie-breaking for exact parent/discovery/finish comparisons; native tests
separately check arbitrary insertion order. Vertex iteration is ascending ID.

Boost BFS visitors record discovery order and tree-edge parents/distances;
initialize distance/parent to -1 and source distance to zero. Boost DFS visitors
record start vertices, tree-edge parents, discovery, finish and back-edge
presence. No recursive-DFS macro is enabled. Boost topological sort writes reverse
topological order to a back inserter; reverse it before comparison. A caught
`boost::not_a_dag` corresponds to native cycle `Error`; discard any Boost partial
output. For an empty Boost graph, emit empty DFS/topological results directly.

Recreate `sources/graph-algorithms/compare.cpp` and
`experiments/graph-algorithms/tests/boost_trace.mojo` with this protocol:

1. Initialize wrapping UInt64 state **20261001** once. For trials `0..99`, create
   a fresh graph with `V=trial%13`. For V=0 generate no edges or state advances.
2. For V>0, perform `3*V+7` draws. Advance
   `state=state*6364136223846793005+1442695040888963407` modulo 2^64;
   source=`(state>>32)%V`, destination=`(state>>16)%V`. For even trials, discard
   edges with source >= destination to produce DAGs; retain every draw in odd
   trials. Sort retained edges by source/destination, retaining multiplicity.
3. Emit trial then V. Emit adjacency results, then CSR results, as follows.
4. For each source `0..V-1`, emit BFS distances, parents and discovery order.
   Then emit DFS parents, roots, discovery order and finish order, followed by
   cycle presence as 0/1. Emit topological success as 0/1; on success emit its
   order. Each list emits its length then its elements. All integers are decimal,
   one per line, with final newline and no headings.
5. Compare the entire byte streams. Results/binaries live only under
   `profiling/graph-algorithms/`; default native tests do not need these runners.

```sh
mkdir -p profiling/graph-algorithms
c++ -std=c++17 -O2 -fno-strict-aliasing -Wall -Wextra -pedantic \
  -I sources/boost_1_85_0 -MD -MF profiling/graph-algorithms/boost.d \
  sources/graph-algorithms/compare.cpp -o profiling/graph-algorithms/compare
pixi run mojo build -O3 -I src \
  experiments/graph-algorithms/tests/boost_trace.mojo \
  -o profiling/graph-algorithms/mojo-trace
profiling/graph-algorithms/compare > profiling/graph-algorithms/boost.out
profiling/graph-algorithms/mojo-trace > profiling/graph-algorithms/mojo.out
cmp profiling/graph-algorithms/boost.out profiling/graph-algorithms/mojo.out
sha256sum profiling/graph-algorithms/boost.out profiling/graph-algorithms/mojo.out
pixi run mojo build -O3 --sanitize address -I src tests/test_graph_algorithms.mojo \
  -o profiling/graph-algorithms/tests-asan
profiling/graph-algorithms/tests-asan
```

Validation on 2026-09-30: both **34,546-line** streams matched with SHA-256
`80d0cf7b525410d6d4dc7d1e7a9b6cbb342039d4755adb87cdd005ca5eb64ef8`.
The source archive checksum and all **1,378 Boost dependency headers** were
verified against the archive, without system Boost includes. C++ compiler:
GCC **16.2.1 20260810**, using the explicit conservative aliasing flag above.
All five native test groups also pass at `-O3 --sanitize address`. These are
semantic/memory-safety checks; no performance comparison or speedup is claimed.

## Boost.Graph: directed graph storage

Foundation: CLRS, *Introduction to Algorithms*, fourth edition §20.1.
The [native graph contract](graph-storage.md) records the representation proof,
Mojo 1.1.0 stdlib inspection, API differences, and native validation.

- Repository: https://github.com/boostorg/graph
- Release: Boost 1.85.0; exact graph revision
  `a649be53bd90ab3365c6c0c44414c80907cfd8a1`.
- Primary sources:
  [adjacency_list.hpp](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/adjacency_list.hpp),
  `include/boost/graph/detail/adjacency_list.hpp`,
  [compressed_sparse_row_graph.hpp](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/compressed_sparse_row_graph.hpp),
  `include/boost/graph/detail/compressed_sparse_row_struct.hpp`.
- All Boost headers/dependencies come from the complete 1.85.0 release archive
  pinned in the Geometry section above: SHA-256
  `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Both public graph headers were byte-compared against the pinned module source.
  No system Boost headers are used. Sources and `LICENSE_1_0.txt` are retained
  under ignored `sources/boost_1_85_0/`; the license is Boost Software License 1.0.
- Versioned API documentation:
  [adjacency list](https://www.boost.org/doc/libs/1_85_0/libs/graph/doc/adjacency_list.html)
  and [CSR](https://www.boost.org/doc/libs/1_85_0/libs/graph/doc/compressed_sparse_row.html).

Configurations are `boost::adjacency_list<boost::vecS, boost::vecS,
boost::directedS>` and `boost::compressed_sparse_row_graph<boost::directedS>`,
with default property, allocator, and index types. IDs in the trace fit both
Boost's unsigned descriptors and Mojo Int. Keep the vertex set fixed, allow
parallel edges and loops, and use outgoing neighbors only. Construct Boost CSR
with `edges_are_unsorted_multi_pass` from the global edge insertion log. Boost's
broader mutation/property surface is not part of the native scope. Mojo checks
invalid endpoints explicitly; Boost assertion behavior is not an error oracle.

Compare per-source destination **multisets**, sorted ascending with duplicates
retained, for both adjacency and CSR. This normalization makes the comparison
independent of any Boost row-order behavior; it does not certify insertion
order. Native edge-list-model tests separately require exact insertion order
and exact adjacency-to-CSR equivalence.

Reconstruct ignored adapters from this protocol:

1. Iterate vertex counts `[0,1,2,7,31,65]`, starting a new empty graph each time.
   Initialize one UInt64 state to `20260930` before the outer loop; do not reset
   it between sizes. Emit the initial empty snapshot for every size.
2. For nonzero V, perform steps `0..1024`. Update unsigned wrapping state with
   `state = state * 6364136223846793005 + 1442695040888963407`.
   Choose `source=(state>>32)%V`, `destination=(state>>16)%V`, overriding source
   with zero when `step%4 != 0`. Append the edge to the adjacency graph and log.
3. After insertion, snapshot when `step<10`, `step%127==0`, or `step==1024`.
   Construct native CSR from adjacency and Boost CSR from the edge log.
   There are 101 snapshots total (including the empty graphs).
4. For each snapshot emit the adjacency representation, then CSR. Emit a header
   `kind V E`, kind=0 for adjacency and 1 for CSR. For vertices in increasing
   ID order, emit `vertex outdegree`, then each sorted destination on its own
   line. Separate fields with one space; terminate every line with newline.
   Native normalization counts neighbors in a V-cell histogram; C++ sorts a
   copied row. This is correctness machinery, not a measured storage operation.
5. Compare all output bytes. Keep C++ at `sources/graph-storage/compare.cpp`,
   native trace at `experiments/graph-storage/tests/boost_trace.mojo`, and
   outputs/binaries in `profiling/graph-storage/`.

```sh
mkdir -p profiling/graph-storage
c++ -std=c++17 -O2 -I sources/boost_1_85_0 \
  sources/graph-storage/compare.cpp -o profiling/graph-storage/boost-compare
profiling/graph-storage/boost-compare > profiling/graph-storage/boost.out
pixi run mojo run -I src experiments/graph-storage/tests/boost_trace.mojo \
  > profiling/graph-storage/mojo.out
cmp profiling/graph-storage/boost.out profiling/graph-storage/mojo.out
```

All 61,042 lines matched on 2026-09-30, Linux x86-64, Mojo 1.1.0 (`8189361e`),
GCC 16.2.1 (20260810). There is no performance or memory-efficiency claim.
Default tests do not depend on these ignored adapters or Boost.

## Boost.MultiIndex: order-statistic tree

Sole external target: Boost.MultiIndex `ranked_unique<identity<int>>`.
Boost superproject URL: https://github.com/boostorg/boost

- Release: Boost 1.90.0.
- Superproject commit: `1bed2b0712b2119f20d66c5053def9173c8462a5`.
- MultiIndex commit: `90697ee83e4a1c144dc54da891a0a4be61c4f8b9`.
- All 25 fetched module revisions are recorded in the table below, also
  pinned by that superproject's gitlinks. Module repository URLs are
  `https://github.com/boostorg/<module>`. No system Boost fallback is permitted
  by the comparison runner; its dependency output records included headers.
- License: Boost Software License 1.0, retained at the superproject's
  `LICENSE_1_0.txt` along with upstream source notices. Mojo augmentation follows
  CLRS and existing project code; Boost implementation text was not copied.

APIs were verified in the pinned
[ranked-index reference](https://github.com/boostorg/multi_index/blob/90697ee83e4a1c144dc54da891a0a4be61c4f8b9/doc/reference/rnk_indices.html)
and [ranked_index.hpp](https://github.com/boostorg/multi_index/blob/90697ee83e4a1c144dc54da891a0a4be61c4f8b9/include/boost/multi_index/ranked_index.hpp).
Relevant implementation files also include `detail/ord_index_impl.hpp`,
`detail/rnk_index_ops.hpp`, and `detail/ord_index_node.hpp`; the size policy
itself is defined in `ranked_index.hpp`.
`nth(k)` returns the zero-based element or end at/beyond size;
`lower_bound_rank(key)` counts strictly smaller keys even when absent.
The latter, not `find_rank` or iterator `rank`, matches the Mojo contract.
Mojo returns owned copies and raises on invalid selection, whereas Boost returns
iterators/end. Negative indices are explicitly rejected on the Mojo side and
normalized to rejection by the comparison adapter; Boost's index is unsigned.


| Module | Exact revision |
|---|---|
| assert | `e107bd7b556d72ef5273c17f4099198a28edaa4d` |
| bind | `a541a8d5c16920e1836d09299915890d687efe36` |
| concept_check | `0ef7f2b5daeaa125a53d98affba8f40091d24b17` |
| config | `a7d5a9b05d70c9cfea980dc3539ca3d3461411b3` |
| container_hash | `060d4aea6b5b59d2c9146b7d8e994735b2c0a582` |
| conversion | `6632ca93098d80d8c42715481e9aa47512e8d32b` |
| core | `239953da9f0f11883f96548032b13ff0fd6453bb` |
| describe | `ee215421cb33a915620855cd892377e6d16c0fad` |
| detail | `43238b75cee1a010d6ef6dc48dfc21c365d3796f` |
| function_types | `6fba35ace59e9e7b1c3007ca6246a42ed6ead145` |
| fusion | `53da4e0b2c8cd4969b09fa646d314ac0c414c1ff` |
| integer | `4d702c79a45c1b204de864a5d11efa711e8713cf` |
| iterator | `2a4dbd1d8df5cd516c2ac8dbd42a0e7cfd87430c` |
| move | `754ef1f5ba347603cd2edd2d4659bc7bf978ff31` |
| mp11 | `fe7447470d96b80eefed91b6206a4a240b664b73` |
| mpl | `2358570f2d801dfd5a1b06701696f42b0d2e390a` |
| multi_index | `90697ee83e4a1c144dc54da891a0a4be61c4f8b9` |
| predef | `e1211a4ca467bb6512e99025772ca25afa8d6159` |
| preprocessor | `cd1b1bd03900b68505822cfa25cb16851bd6caf1` |
| smart_ptr | `2fcaa8818bf87c3c1c11fb86cb836cff1b127dd4` |
| static_assert | `9a6a86efc8dea37083ed1a78fb0998673517cf4e` |
| throw_exception | `74bea78a391ccbba61d5287925c31a4ead1114d1` |
| tuple | `d04e4a692fda32f939edede89d67e4b2234f0da9` |
| type_traits | `67a6c32499866ea4485e249e8e406fb1348eb5d2` |
| utility | `dda83c5b60bfaa77d4d777a047197ae5e5922c49` |

Recreate `sources/boost-order-statistic/` by cloning the superproject and
checking out the pinned superproject commit. Initialize only the modules in
the table using `git submodule update --init --depth 1 libs/MODULE`; verify
each HEAD against the table. Preserve licenses and reject dirty checkouts.
Build with explicit `-I sources/boost-order-statistic/libs/MODULE/include`
for each module. GCC `-M` dependency output must contain no system Boost headers.

Reconstruct the ignored C++ adapter at
`sources/order-statistic-tree-comparison/compare.cpp` and native trace at
`experiments/order-statistic-tree/tests/production_trace.mojo` from this protocol:

1. Start with an empty unique integer set. Use UInt64 wraparound LCG seed
   `0x12345678`, multiplier 6364136223846793005, increment 1442695040888963407.
   For 3,000 steps, update state; operation is `(state >> 16) % 3`, key is
   `(state >> 32) % 67`. Operations 0/1/2 mean insert/remove/membership.
2. Follow with five 67-step phases: remove ascending, insert ascending,
   remove descending, insert descending, remove ascending, all over 0..66.
3. After each operation emit the Boolean result as 0/1, count, minimum and
   maximum if nonempty, every ascending key, then -999. Emit lower-bound
   ranks for queries -2..68, then every valid zero-based selection. Finally
   emit rejection as 0/1 for indices -1, count, count+5, followed by -999.
   Every emitted value occupies its own decimal line, including the final
   newline. Compare all output bytes, not just a hash.
4. Native calls use the public `datastructures.OrderStatisticTree` export.
   C++ uses `ranked_unique<identity<int>>`, insert/erase/find, ordinary ascending
   iteration, `lower_bound_rank` and `nth`. For negative selection the adapter
   emits rejection without passing a negative integer to unsigned `nth`;
   native tests independently require Error. No iterator/ownership equivalence
   is inferred from this integer trace.

After reconstructing the adapters, compile C++ with GCC
`-std=c++17 -O2 -Wall -Wextra -pedantic` and the explicit include paths above,
then run it to `profiling/order-statistic-tree/boost.txt`. Run:

```sh
pixi run mojo run -I src experiments/order-statistic-tree/tests/production_trace.mojo \
  > profiling/order-statistic-tree/production-mojo.txt
cmp profiling/order-statistic-tree/boost.txt profiling/order-statistic-tree/production-mojo.txt
sha256sum profiling/order-statistic-tree/boost.txt profiling/order-statistic-tree/production-mojo.txt
```

The [native contract and validation](order-statistic-tree.md) describes CLRS
fourth edition §§17.1–17.2, stdlib overlap, ownership, and complexity.

On 2026-09-30 the integration worktree freshly matched all 3,335 operations with
Mojo 1.1.0 (`8189361e`) and GCC 16.2.1 (20260810), Linux x86-64. Both output
files have SHA-256 `ffa3ff69074bea2468c2a0123dd7288f85109cc92decda1f115e86990435e081`.
This verifies semantics only; it provides no timing or memory-efficiency claim.

## Scalar hash containers

Foundation: CLRS, *Introduction to Algorithms*, **fourth edition, Chapter 11**,
especially §11.4 open addressing. Native algorithms, invariant proofs, ownership,
load assumptions, and worst/expected/amortized bounds are documented in
[scalar-hash-containers.md](scalar-hash-containers.md).

### Mojo 1.1.0 implementation inspection

Installed compiler: **1.1.0 (`8189361e`)**; the distribution contains
`lib/mojo/std.mojoc`, not its source. Inspected matching `mojo/v1.1.0` tag in
https://github.com/modular/modular at exact commit
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Relevant files under `Mojo/stdlib/std/`:

- [`collections/dict.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/dict.mojo): Dict, KeyElement, ownership, insertion-order tracking, growth/cleanup.
- [`collections/set.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/set.mojo): Set wrapper around Dict.
- [`collections/_swisstable.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/_swisstable.mojo): 16-byte SIMD groups, metadata and probing.
- `collections/__init__.mojo`, `collections/list.mojo`, and
  `collections/optional.mojo`: exports, owning buffers, Optional.take/value.
- `hashlib/hash.mojo` and `builtin/comparable.mojo`: Hashable/hash/Equatable and
  their laws; `memory/arc_pointer.mojo`: test-only shared lifecycle counters.

Inspection files remain under ignored `sources/mojo-stdlib/`, with upstream
notices and LICENSE (Apache 2.0 with LLVM Exceptions for Mojo stdlib). No upstream
implementation text is copied into the library. Compiler-run tests validate
the installed APIs. The [current metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) informed
compile-time function customization; the pinned compiler determines syntax.

### Boost sources and dependencies

- Repository: https://github.com/boostorg/unordered
- Release: Boost **1.85.0**; module commit
  **`5e6b9291deb55567d41416af1e77c2516dc1250f`**.
- Relevant files:
  [`include/boost/unordered/unordered_flat_map.hpp`](https://github.com/boostorg/unordered/blob/5e6b9291deb55567d41416af1e77c2516dc1250f/include/boost/unordered/unordered_flat_map.hpp),
  [`include/boost/unordered/unordered_flat_set.hpp`](https://github.com/boostorg/unordered/blob/5e6b9291deb55567d41416af1e77c2516dc1250f/include/boost/unordered/unordered_flat_set.hpp),
  `include/boost/unordered/detail/foa/core.hpp`, `flat_map_types.hpp`, and
  `flat_set_types.hpp`. The inspected flat-map header was byte-compared against
  the release archive.
- All transitive Boost dependency headers are pinned together by the complete
  release archive: https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2
  with SHA-256 **`7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`**.
  Use this archive for the entire header tree; do not mix system Boost headers.
- License: Boost Software License 1.0; retain `LICENSE_1_0.txt` and all header
  notices under `sources/boost_1_85_0/`. No foreign runtime dependency is added.

Recreate using the archive download/check/extract commands in the Geometry
reference above. The archive pin covers **all dependencies**, rather than
leaving compatible module versions implicit. The local C++ compilation emits
`profiling/scalar-hash/boost.d`; each referenced Boost header is checked against
that archive, and no system Boost include is allowed.

### Reproducible semantic protocol

Reconstruct the ignored C++ runner at `sources/scalar-hash-comparison/compare.cpp`
and native runner at `experiments/scalar-hash/tests/boost_trace.mojo` as follows.
They are correctness adapters, not maintained benchmark drivers.

1. Run twice with fresh empty integer map/set and seed `20260930`: first with
   identity hashing (key converted to unsigned 64-bit), then constant hash 7.
   Mojo types are `HashMap[Int,Int,h]` and `HashSet[Int,h]`; Boost types are
   `unordered_flat_map<int,int,H>` and `unordered_flat_set<int,H>` with default
   equality and allocators. All keys/values fit both integer representations.
2. For steps 0..5999, update unsigned 64-bit wrapping state
   `s = s*6364136223846793005 + 1442695040888963407`.
   Set `key=((s>>32)%129)-64`, `op=(s>>16)%10`, and initialize a=b=False.
3. op<4: map insert-or-replace `(key,step)` and set insert key; assign their
   new-entry Boolean results to a,b. For Boost use `insert_or_assign(...).second`
   and `insert(...).second` (plain map insert would not match replacement).
4. op=4/5: remove key and set a,b to whether removed (`erase != 0` in Boost).
   op=6: set a,b to map/set membership.
5. op=7: independently copy both containers; insert `(999,-1)` / key 999 into
   copies and remove key from copies. Set a,b to absence of 999 in the original
   containers, then destroy copies. op=8: reserve `s%400` total entries in both;
   leave a=b=False. op=9: clear both only if `step%29==0`; leave a=b=False.
6. Emit a header line of five decimal integers: `step int(a) int(b) map_size
   set_size`, separated by single spaces. Enumerate query keys q=-64..64 in
   numeric order; whenever map q exists, emit `q value int(set_contains(q))`.
   Emit a line containing -999. End every line with a newline. Concatenate the
   identity run and then constant run without any additional header text.
7. Compare **all bytes**, not a checksum alone. Enumerating the complete finite
   key domain plus sizes and matching Boolean results validates logical contents
   without comparing iteration order. Native tests separately check ownership,
   invalid requests, full snapshots, and structural invariants.

```sh
mkdir -p profiling/scalar-hash
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/scalar-hash/boost.d \
  sources/scalar-hash-comparison/compare.cpp -o profiling/scalar-hash/boost-compare
profiling/scalar-hash/boost-compare > profiling/scalar-hash/boost.out
pixi run mojo run -I src experiments/scalar-hash/tests/boost_trace.mojo \
  > profiling/scalar-hash/mojo.out
cmp profiling/scalar-hash/boost.out profiling/scalar-hash/mojo.out
sha256sum profiling/scalar-hash/boost.out profiling/scalar-hash/mojo.out
```

On 2026-09-30, **12,000 operations / 665,680 output lines matched** with Mojo
1.1.0 (`8189361e`) and GCC 16.2.1 (20260810), Linux x86-64. Both output files:
`4cfb719d5d80a9226cddb8b1de61d4cc4bc9772e99b062fb3cced6eea51572f7`.
Boost group probing, erasure metadata, load management, iterators/references,
capacity, and layout are not equivalent to this scalar table. This result is
semantic evidence only; no timing, memory-use comparison, or speedup is claimed.

## Hash and bulk data panels

F001–F004 use the
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
The local [inventory checkout](#boost-module-inventory) has the same
gitlinks for all used modules. Only Context changed among its 159 library
gitlinks. Check the gitlinks and clean include directories before building.
Use the [1.3 protocol](#kiln-comparison-protocol-on-mojo-13) for separate
optimized processes. C++ includes come from the pinned modules. Audit the
compiler dependency output with `-MD -MF` to exclude system Boost headers.

Mojo 1.3.0 source inspection used [the matching Modular checkout](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
under Apache 2.0 with LLVM exceptions. Inspect `collections/dict.mojo`,
`collections/set.mojo`, `collections/_swisstable.mojo`, `collections/list.mojo`,
`collections/optional.mojo`, `collections/span.mojo`, `memory/pointer.mojo`,
`bit/bit.mojo` and `random/random.mojo`. The native suite exercises the
common Dict and Set operations, including Dict.setdefault and Dict of
Lists. No matching CRC or MT19937 stream was identified in the pinned
stdlib. Independent bitwise and recurrence models cover those algorithms.

### Recreate the discrete comparisons

All indices start at zero. Use UInt64 state s initialized to 20261223.
Each advance computes 6364136223846793005s + 1442695040888963407 modulo
2⁶⁴. Use decimal output with single spaces between fields and one LF per
record. The [wave report](f-series/review-wave01.md) gives record counts
and measurement settings.

1. [Grouped tables](hash-probing.md) target
   [Boost.Unordered](https://github.com/boostorg/unordered/tree/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered),
   specifically `unordered_flat_map.hpp`, `unordered_flat_set.hpp` and the
   group layout in `detail/foa/core.hpp`. Repeat independently at widths
   1, 8, 16, 32 and 64. Use unsigned keys and values with hash
   ((k mod 7) << 32) OR 0xffffffff. Declare it avalanching to disable Boost post-mixing for this stress case. For i in 0 through 8191 advance s,
   let k = (s >> 32) mod 257 and op = (s >> 17) mod 16. Clear both
   structures every 1021 steps including step zero. Otherwise every 251
   steps erase entries for which (k XOR value) mod 4 is zero, including
   the corresponding set keys. Otherwise op below 8 inserts or assigns s
   and inserts the key into the set, 8–11 erases both and 12 reserves 4k.
   Other operations only query. Emit width, i, k, change count, map size,
   set presence as 0 or 1 and mapped value or zero. Count only new inserts,
   successful erases or entries removed by retention. Clear and reserve
   report zero. Finish by querying every key 0 through 256 at i = 8192+k.
2. [Grouped values](hash-multimap.md) use the same generator, keys, widths
   and hash with `boost::unordered_multimap` from
   [unordered_map.hpp](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_map.hpp).
   Clear every 2053 steps including zero. Otherwise op below 11 inserts
   (k, (s >> 40) mod 9), 11–13 erase the entire group and 14–15 query.
   Op 13 transfers out the values in Kiln and reports their length.
   Emit width, i, k, total size, group count, removed count and nine
   multiplicities for values 0 through 8. Count over equal_range to avoid
   relying on a particular order. Finish with all 257 keys at i = 8192.
3. [MT19937](mt19937-bulk.md) uses [Boost.Random mersenne_twister.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/mersenne_twister.hpp)
   and [detail/seed_impl.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/detail/seed_impl.hpp).
   Iterate seeds 0, 1, 5489, 4294967295, then widths 1, 2, 4, 8, 16,
   then skips 0, 1, 226, 227, 396, 397, 622, 623, 624, 625, 1247, 6241.
   Reseed and discard for each triple. On that same engine fill chunks
   of 0, 1, 33, 615, 624, 625, 1271 UInt32 words at offset one. Print
   each word and one additional scalar draw after each chunk. Call
   `mt19937.generate` only for positive lengths. Its pinned helper checks
   the end after writing. For zero length perform no Boost draws before
   the additional scalar draw. Kiln accepts the empty span directly.
4. [CRC](crc.md) targets [Boost.CRC crc.hpp](https://github.com/boostorg/crc/blob/d547322aa734b37901fa79e7b5e71040d698ce69/include/boost/crc.hpp).
   Advance s 4098 times and use the highest byte each time. Skip the first
   byte. In the model order below check every prefix of lengths 0 to 4097
   with both crc_basic and crc_optimal. Emit model index, prefix length,
   interim remainder and checksum. Then split the 4097 bytes into records
   at sizes 1, 3, 7, 31, 64, 127, 512, 1025, 4096, 4097 and 4098.
   For each size and each lane count 1, 2, 4, 8, 16 use a fresh crc_optimal
   per record, including the final partial record. Emit model index,
   record size, lane count, record index and checksum.

The following parameters use hexadecimal numbers except for the bit count.
The last two columns give input and output reflection.

| Bits | Polynomial | Initial | Final XOR | In | Out |
|---:|---|---|---|---|---|
| 8 | 07 | 0 | 0 | No | No |
| 13 | 1CF5 | 159A | 11B | Yes | No |
| 16 | 1021 | FFFF | 0 | No | No |
| 16 | 8005 | 0 | 0 | Yes | Yes |
| 16 | 1021 | 7 | 63 | No | Yes |
| 32 | 04C11DB7 | FFFFFFFF | FFFFFFFF | Yes | Yes |
| 32 | 1EDC6F41 | FFFFFFFF | FFFFFFFF | Yes | Yes |
| 40 | 0004820009 | A010000100 | 67240 | No | No |
| 64 | 42F0E1EBA9EA3693 | 0 | 0 | No | No |
| 64 | 42F0E1EBA9EA3693 | FFFFFFFFFFFFFFFF | 0 | Yes | Yes |

## Byte text panels

F005–F008 use [Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
from 2026-12-23 under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use the same module gitlinks from the [local inventory](#boost-module-inventory)
and the [1.3 comparison protocol](#kiln-comparison-protocol-on-mojo-13).
Include only checked-out module headers for Boost and inspect compiler
dependencies. Keep all C++ outside the package. Standalone Mojo test
models compare overlapping behavior from the [pinned stdlib](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
in `builtin/format_int.mojo`, `collections/string/string.mojo` and
`collections/string/string_span.mojo`. See the [wave review](f-series/review-wave02.md)
for raw counts, digests and timing configurations.

Use zero-based indices, one space between fields, decimal numbers and
a single LF after each record. Where a state is used, initialize a UInt64
to 20261223 and advance by multiplying by 6364136223846793005 and adding
1442695040888963407 modulo 2⁶⁴. Require exact agreement on all common
outputs, including prefix lengths and error classes.

### Hexadecimal bytes

F005 uses [Boost.Algorithm hex.hpp](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/hex.hpp)
with iterator pairs, unsigned byte payloads and `hex_lower`, `hex` and
`unhex`. For every i from 0 to 65,535, encode the two bytes of i in
big-endian order in both cases. Decode the four digits using uppercase
positions 1 and 2, lowercase elsewhere. Print i, both spellings in
lowercase-first order and the reconstructed integer.

Next use 134 lowercase f bytes at offset one. Set byte i to 255 for each
i from 0 to 130 in isolation and print i and `invalid` on non-hex input.
Use odd lengths 1 through 133 of valid f digits, printing the length and
`odd` on insufficient input. The Boost exceptions carry no matching
absolute offset. Require Kiln to report the injected offset or the last
unpaired digit independently. Finally fill 4,100 bytes with the high
eight bits after successive advances. At offset one take prefixes of
length 0, 1, 7, 8, 9, 15, 16, 17, 31, 32, 33, 63, 64, 65, 257 and 4,097.
Print length and lowercase encoding, checking the decoded bytes as well.

### Arbitrary-base integers

Use [Boost.Charconv](https://github.com/boostorg/charconv/tree/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv)
with [from_chars.hpp](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/from_chars.hpp)
and [to_chars.hpp](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/to_chars.hpp).
The integer kernels are in `detail/from_chars_integer_impl.hpp` and
`detail/to_chars_integer_impl.hpp`. Use signed then unsigned at each of
8, 16, 32 and 64 bits, with tags 0 through 7 in that order. Reset the
state at each type. For each base 2 through 36 advance it once per
i = 0 through 255. Use the low bits interpreted in the selected type
with two's-complement signed values. Override i = 0, 1 and 2 with the
type minimum, maximum and zero.

- F006 starts with lowercase minimal spelling from the independent
  [Mojo model](../tests/integer_text_model.mojo) or Boost `to_chars`.
  Uppercase on i divisible by three. For nonnegative values with
  i mod 5 equal to one, prepend 29 zeros. Append 80 zeros on i divisible
  by four and always append `?tail`. Then take 15 literal fields for
  indices 256 through 270, in order. The empty string is followed by
  `-`, `+1`, `--2`, ` 12`, `0xFF`, `0X`, `-0`, `123.45`, `-123Z`,
  `xyz`, `_1`, `- 1`, `1 2` and `1234567890123456789012345678901234567890`.
  Print tag, base, index, status (`ok`, `range` or `syntax`), consumed
  bytes and, only on success, the parsed value. Syntax consumes zero.
- F007 uses a 65-byte buffer at offset i modulo 16. Require success,
  then repeat with one byte less than the written length. Require
  insufficient space on both sides and print tag, base, index, length,
  lowercase spelling and `short`. Kiln additionally checks exact space
  needed and that a failed write preserves every byte. Never read a
  failed Boost output as a string.

### Whitespace and custom predicates

F008 uses [Boost.Algorithm trim.hpp](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/trim.hpp)
with [Boost.Range iterator_range.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/iterator_range.hpp).
Pass an iterator range over const char and `std::locale::classic()` to
`trim_left_copy`, `trim_right_copy` and `trim_copy`. Each returns a range
of iterators. Print the input ID, three lengths and the first and last
remaining unsigned byte of the two-sided result, or −1 twice when empty.

First use 133 spaces at offset one, injecting each byte 0 through 255
as the ID and at both field positions 33 and 97. Then for j = 0 through
4,095 set ID to 256+j, length n to j mod 513 and offset to j mod 31.
Generate each byte c from the high eight state bits after an advance.
If j is divisible by five, i < j mod 127 or n−i ≤ j mod 113, replace
odd c by 32 and even c by 9 + c mod 5. This covers full matches,
empty fields, high bytes and small and large outside runs.

## Searching and splitting panels

F009–F012 use the [2026-12-23 Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
The [inventory checkout](#boost-module-inventory) supplies identical
gitlinks for Algorithm, Tokenizer and Range. Follow the [Mojo 1.3
protocol](#kiln-comparison-protocol-on-mojo-13) for separate build and
dependency checks. Compare [stdlib StringSpan](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/collections/string/string_span.mojo)
on the shared text cases. The [wave review](f-series/review-wave03.md)
gives hashes and benchmark details. Use decimal, zero-based indices,
comma separation, lowercase hex for bytes, LF per record, no headings.
Require byte-identical output. Check widths 1, 8, 16, 32 and 64 against
one reference before timing.

### Split ranges and escaped fields

For F009 use [split.hpp](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/split.hpp)
and [iterator_range.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/iterator_range.hpp).
Pass an explicit pointer range so NULs survive. Enumerate lengths
0 through 137 then 255, 256, 257, 511 and 1,025, offsets 0 through 7
and modes 0 through 3. Start x at 20261224 + offset per input. For each
byte multiply by 6364136223846793005 and add 1442695040888963407 modulo
2⁶⁴. Mode 0 fills with 44. Mode 1 gives 44 if bits 60–61 are nonzero,
120 otherwise. Mode 2 takes the high byte. Mode 3 gives 120 every 73
bytes from zero, elsewhere selecting 0, 44 or 255 by index modulo three.
Nest delimiter options 44 then {0, 44, 255}, compression off then on.
Emit length, offset, mode, mixed flag, compression flag, number of
fields and every start and exclusive end. The default yields a range
even for zero bytes.

For F010 use [tokenizer.hpp](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/tokenizer.hpp)
with [escaped_list_separator](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp)
and string iterators. Test (delimiter, quote, escape) = (44, 34, 92)
then (1, 7, 0). For each, nest prefix length 0 then 61, suffix length
0 through 5, and codes 0 through 7^length − 1. Prefix with byte 120 and
decode the suffix least significant digit first over [120, delimiter,
quote, escape, 110, 90, 255]. Start at offset code modulo 11. Emit
dialect index, prefix length, suffix length and code, followed by
field count and hex fields or D for dangling escape or U for unknown
escape. Check both ownership layouts. Strict quoting, marker validation
and error offsets have separate Mojo tests.

### Replacement and Boyer–Moore

Use the following ordered pairs for F011 and F012. For each length
0 through 5 enumerate all patterns, then for each length 0 through 7
enumerate all inputs. Codes increase from zero and each low-to-high
bit represents byte 0 or 255. Next for m in 8, 9, 15, 16, 19, 31, 32,
33, 63, 64, 65, 123 and 271 set pattern byte j to (41j + 33) modulo
239. Concatenate pattern, byte 255 and pattern again. For each i from
0 to m − 1 independently toggle bit 7 in input byte i.

- F011 uses [replace_all_copy](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/replace.hpp)
  with replacements empty, byte 17 and the pattern twice in that order.
  Emit record index, length and entire output in hex. Compare compiled
  and one-shot calls. An empty pattern leaves the input unchanged.
- F012 uses [boyer_moore](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/searching/boyer_moore.hpp)
  over constant string iterators with live pattern storage. Emit pair
  index and first offset (−1 for a miss) from every valid start on the
  binary panel and from zero on the long panel. Append a literal
  semicolon and comma-prefixed overlapping offsets. Restart the
  reference search one byte after each hit through the end boundary.
  An empty pattern matches every boundary. Compare KMP as well.

## Sequence rearrangement panels

F013–F016 compare the [native sequence operations](sequence-rearrangement.md)
to the [2026-12-23 Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
The two submodules have the same gitlinks in the inventory checkout at
`0a88d6c4156283adb7e9333321bae8c9824a443c`. Use the
[Algorithm](https://github.com/boostorg/algorithm/tree/b2ce2859f938e076e39bd35b22cab10c24d9a235)
and [Range](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
headers at these revisions, including their pinned dependencies. Compile
the separate C++17 programs against the module include directories.
Reject installed Boost headers in compiler depfiles. See the [wave
review](f-series/review-wave04.md) for flags, exact counts and timings.

Use signed 64-bit values. S denotes the lengths 0 through 137 followed
by 255, 256, 257, 511, 1025. Where a random word is needed, start at
20261224 plus the indicated offset. Before each use replace the state u
by 6364136223846793005u + 1442695040888963407 modulo 2⁶⁴. Compare
complete output lines, ASCII with LF. Lists use square brackets and
comma-space separators. Within each panel run loops in the stated order
and require exact native agreement for widths 1, 2, 4, 8 and 16.

- F013 uses [apply_permutation.hpp](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/apply_permutation.hpp).
  Generate every lexicographic permutation at lengths 0 through 7.
  Then for each positive n in S use identity, reversal, a left rotation
  by floor(n/3)+1, even indices followed by odd indices and a shuffle.
  Shuffle the identity by exchanging i with u modulo (i+1) for i from
  n−1 to 1, with offset zero. On fresh copies of `3−71i` use
  `boost::algorithm::apply_permutation` and `apply_reverse_permutation`,
  each with a fresh order. Print the two lists separated by a space.
  Boost consumes the order and assumes validity. Check Kiln's validation
  errors, unchanged inputs and swap counts separately.
- F014 uses [stable_partition.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/stable_partition.hpp).
  Use `boost::stable_partition` on `2i + bit` with even values selected.
  For lengths 0 through 12 enumerate masks in increasing order, taking
  bit i at position i. Then take n in S, offset 0 through 7 and five
  bit streams. They are all zero, all one, the low bit of the high
  nibble of u, a nonzero high nibble and `i < floor(n/2)`. Restart the
  stream at each case. Offset the native span by the seed offset.
  Print the split and resulting list separated by one space.
- F015 uses [merge.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/merge.hpp).
  Use all pairs (n,m) with n and m independently 0 through 40, then
  (n,1027) and (1027,n) for n in S. For each pair enumerate the six
  keys below. For the latter pairs alternate the two shapes within each
  key. In a span of length L and side s (0 left, 1 right), encode the
  record as `2²⁰ key + 2i + s`. The keys, rounding down, are
  `i/(2+s)`, `2`, `i+100000s`, `2i+s`, `(L−1−i)/(2+s)`,
  `i(i+3s)/107`. Merge by key ascending except for the fifth case,
  which is descending. Print all encoded records from `boost::merge`.
  Compare numeric native merging to the projected keys, negated for
  descending order. Use span offsets 1 and 3.
- F016 uses [unique_copy.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/unique_copy.hpp).
  For n from 0 to 8, enumerate codes 0 through 3ⁿ−1, taking ternary
  digits from least significant to most significant. Follow with the
  five bit streams for each length and offset from F014. Encode the
  record as `4i + digit`. Pass equality modulo four to `boost::unique_copy`
  and print the ordered representatives. Check lengths independently by
  reconstruction. For the benchmark adapter run `unique_copy` on
  positions from [irange.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/irange.hpp)
  comparing indexed values. Walk the resulting starts backwards to form
  counts by differencing and copy the original values. Check this
  adapter on every projected input before timing. The counts come from
  the adapter. Boost's operation alone produces representatives.


## Ordering and index panels

F017–F020 use [Boost HEAD on 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Sort, Range and Container have the same gitlinks in the inventory at
`0a88d6c4156283adb7e9333321bae8c9824a443c`. Use the module revisions in
the header links below, including their pinned dependencies. Compile
the C++17 programs separately and verify compiler dependencies resolve
within the pinned checkout. See the [wave review](f-series/review-wave05.md)
for flags, output digests and timing details.

For F017–F019 use [these generators](../benchmarks/radix_inputs.mojo).
Loop over lengths n = 0, 1, 2, 7, 16, 17, 31, 33, 255, 257, 999, 1000,
1001, 4099 and then modes 0 through 4. Use signed 64-bit indices and
arithmetic modulo 2⁶⁴ for the random state, starting afresh at 20261224.
Take each new word u by replacing the state with
6364136223846793005u + 1442695040888963407. Use ASCII decimal fields
unless otherwise stated, comma separated, LF terminated. Require a
byte-for-byte match of all rows in the order specified.

- F017 uses [string_sort.hpp](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/string_sort.hpp)
  and its [implementation](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/detail/string_sort.hpp)
  with indices, an unsigned byte accessor, length and string comparator.
  Include variable lengths, a shared 257-byte prefix, repeated keys,
  zero-byte strings of different lengths and fixed length 79. Print n,
  mode and result length, then the length and lower-case hex of each
  sorted key. Equal keys can exchange indices in Boost. Require
  [Kiln](radix-ordering.md) to agree with pinned stable sorting of
  **indices** at widths 1, 8, 16, 32 and 64.
- F018 uses [float_sort.hpp](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/float_sort.hpp)
  and its [implementation](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/detail/float_sort.hpp)
  on finite Float32 then Float64, normalizing negative zero in the
  generated input. Use binary fractions, decreasing integers, repeated
  small integers, finite bit patterns and increasing integers. Print
  n, mode, bit width, result length, then one unsigned bit pattern per
  line. Also check widths 1, 2, 4, 8, 16 against the pinned native sort.
  NaN, infinity, signed-zero stability and record projection have
  separate native tests.
- F019 uses [partial_sort_copy.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/partial_sort_copy.hpp)
  on an [iterator range](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/iterator_range.hpp) with a counting
  input iterator. Use k in 0, 1, 7, 33, floor(n/2), n, n+3 in order,
  retaining duplicates. First sort ascending then descending on the
  readings. Use earlier encounter as the second comparison in Boost.
  Give [Kiln](single-pass-selection.md) only the first comparison.
  Print n, mode, k, descending flag, input increments and output size,
  then one reading and ordinal per selected record. For ascending data
  also require the native span widths 1, 2, 4, 8 and 16 to give the same
  readings. A zero capacity must leave the stream unread.
- F020 uses [slist.hpp](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/slist.hpp)
  and the [checked list](forward-list.md) on common valid operations.
  For each mode 0 through 4, start empty at seed 20261224 + mode.
  Use one word per step t from 0 through 2047. Set op, a, b to u shifted
  right by 60, 32, 8 respectively. Let n be the current length and
  position zero denote before-begin, with position j reached by j
  increments. If empty or (n < 64 and op < 7), insert t after
  a mod (n+1). Otherwise for op < 11 erase after i = a mod n.
  For 11 ≤ op < 14, move the successor of i after j = b mod (n+1),
  skipping j = i and j = i+1. Reverse on 14. On 15 pop the head then
  push t. Print mode, t, length and all live values after every step.
  Reserve 64 slots for odd native modes. Check stale positions,
  no-op transfers and lifetime errors in the native tests.

## Streaming summary panels

F021–F024 use [Boost HEAD on 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
[Boost.Accumulators](https://github.com/boostorg/accumulators/tree/6bd97b3843f3488af28c18aa9d0f06275b6c6c75)
has the same gitlink in the inventory checkout at
`0a88d6c4156283adb7e9333321bae8c9824a443c`. Start from the
[streaming moments setup](#boostaccumulators-streaming-moments)
using only the pinned headers. Add the files below and
`statistics/variates/covariate.hpp`, `statistics/weighted_mean.hpp` and
`statistics/rolling_mean.hpp`. Compile the comparison with C++17,
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG` on Intel. Use
`mojo build -I build -O3 --fp-mode contract=off` with the locked environment.

Use [summary_inputs](../benchmarks/summary_inputs.mojo) and independent
C++ generators with zero-based row i, column j and t = i+13j+7. Four
distributions in order are ((4231t+97(t² mod 1009)+311j) mod 2047−1023)/64,
(t(j+3) mod 5)−2, i/64+j/8 and j−3. Use Float64 division and the displayed
integer remainders. Feed each panel from empty. Write each result as
a round-tripping decimal. Check counts, index labels and row coverage
exactly. Compare finite numeric fields using absolute difference divided
by max(1, |Boost|), with a budget of 2×10⁻¹⁰.

- F021 uses [covariance.hpp](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/covariance.hpp)
  and [variance.hpp](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/variance.hpp). For 4,099 rows pass columns zero and one as
  sample and `covariate1` to an accumulator set of doubles with
  `tag::covariance<double, tag::covariate1>` and `tag::variance`. Maintain
  a second variance accumulator for column one. Print distribution,
  i, count, population covariance, both population variances and
  covariance divided by the product of their square roots after every
  row. Use a zero placeholder for an undefined correlation in the trace.
  Check the native error separately.
- F022 uses [weighted_variance.hpp](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_variance.hpp).
  Feed column zero over 4,099 rows to
  `accumulator_set<double, stats<tag::weighted_variance>, double>`.
  Supply weight (1+(37i+7) mod 29)/8, except for zero weight at
  i mod 11 = 7 in distribution one. Omit those updates in Boost.
  Print distribution, i, positive count, total weight, immediate
  weighted mean and population variance after every row.
- F023 uses [rolling_variance.hpp](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/rolling_variance.hpp).
  For each distribution and window length 2, 17, 257 create eight
  independent `tag::immediate_rolling_variance` accumulators with the
  chosen `window_size`. Feed columns 0 through 7 for 1,027 rows.
  Compare `rolling_variance` with width-eight sample variance from
  i = 1. The denominator is live count minus one. Print distribution,
  window index, i, j and the result in that order.
- F024 uses [p_square_quantile.hpp](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/p_square_quantile.hpp).
  Use the same dimensions and output order for eight independent
  `tag::p_square_quantile` accumulators. Set `quantile_probability`
  to 0.125, 0.5 or 0.9. Compare the third marker from i = 4 onwards.
  Compare estimates at each step, including ties and the initial median.

The [wave review](f-series/review-wave06.md) covers the costs of these
updates, SIMD batching, native merges and an additional replay of
[the forward-list edits](#ordering-and-index-panels) with borrowed
successor access.

## Checked values and packed mask panels

F025–F028 use [Boost HEAD on 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
All five modules below have identical gitlinks in the inventory tree
at `0a88d6c4156283adb7e9333321bae8c9824a443c`. Initialize the matching
source submodules under `sources/` including `libs/logic`. Include only
pinned module headers. Check compiler dependencies for system Boost
headers. Compile the C++17 adapters with `-O3 -march=x86-64-v3 -DNDEBUG
-ffp-contract=off` on Intel. Build the locked package and use
`mojo build -I build -I benchmarks -O3 --fp-mode contract=off` for
independent native traces. Keep the adapters and traces outside the package.

Use [value_inputs](../benchmarks/value_inputs.mojo) and a separate C++
implementation. For each sequence advance s before use by
s ← 6364136223846793005s + 1442695040888963407 modulo 2⁶⁴. Index from
zero. Number bits from the least significant. Serialize space-separated
decimal integers with one newline per record. Compare all fields exactly
and keep both files on a difference.

- **F025** uses [Boost.Rational](https://github.com/boostorg/rational/blob/421b19c3eaa3fc8019b435faeb02666ad929493b/include/boost/rational.hpp)
  with `int64_t`. From seed 17497 draw 65,539 words. Subtract 32768 from
  each of bits 0–15 and 32–47 to get a and c. For b and d use one plus
  bits 16–28 and 48–60, negated for set bits 31 and 63 respectively.
  Emit normalized numerator-denominator pairs for x = a/b, y = c/d,
  x+y, x−y, xy, x/y (0 0 if y is zero) and then sign(x−y). The bounds
  keep Boost intermediates in range. Compare reduction and errors on
  wider inputs separately using unbounded integers. Replay the existing
  [Boost.Integer factor comparison](e-series/integer-factors.md#reference-procedure-and-status)
  at [8754638478](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/common_factor_rt.hpp)
  after changing the shared gcd.
- **F026** uses [Boost.SafeNumerics](https://github.com/boostorg/safe_numerics/blob/be8f6473d3bbb5c546b0a031a9e78f9ba91579c9/include/boost/safe_numerics/checked_integer.hpp),
  `checked_default.hpp` and `checked_result.hpp`. Use signed then unsigned
  for widths 8, 16, 32, 64. Use both byte patterns in nested ascending
  order for 8 bits. Otherwise use every ordered pair from [min, min+1,
  −17, −2, −1, 0, 1, 2, 17, max−1, max] converted to that type,
  followed by 8,192 pairs of successive words from seed 437 per type.
  Emit signed width (negative for signed), operands, then status and
  value for `checked::add`, `subtract`, `multiply`, `divide` and `modulus`.
  Status 0 means success, 1 overflow and 2 zero divisor. Emit value 0
  for errors. Compare truncating semantics and use a separate floor
  model in native tests. At (signed minimum, signed minimum) the pinned
  `modulus_impl_detail` returns the dividend when `checked::minus` on
  the divisor fails. Record this specific difference at each signed
  width. The quotient is one, so Kiln's remainder is zero.
- **F027** uses [Boost.Logic](https://github.com/boostorg/logic/blob/9b8703a2d6623405323b892f1d126a6b17ca1651/include/boost/logic/tribool.hpp).
  Map false, true and indeterminate to 0, 1 and 2. Draw 65,539 words
  from seed 109. For i < 9 use (floor(i/3), i mod 3), then use
  (s mod 3, (s >> 32) mod 3). Emit both states, logical negation of
  the first, AND, OR, logical equality and inequality. Map equality
  to `logical_equal` and inequality to XOR. Check packed results at
  every index and width against the same scalar states.
- **F028** uses [Boost.Bloom](https://github.com/boostorg/bloom/blob/0909b9955e2dc02a0356351a2dfb567d4d5af772/include/boost/bloom/filter.hpp),
  `block.hpp`, `detail/block_base.hpp`, `detail/core.hpp` and
  `detail/mulx64.hpp`. Use `filter<U,1,block<U,k>,0,SeedHash>` with
  U = `uint64_t`, k in [1,4,9] and a hasher returning key XOR seed
  without an avalanching declaration. In nested order request bits
  [1,64,65,191,1024,3333,65537] and n in [0,1,7,65,521,4099]. Draw n
  words from seed `0x76543210fedcba98`. Replace every index divisible
  by seven with key 3. Draw n+127 queries by that rule from seed+7 and
  replace each odd index below n with its corresponding inserted key.
  Insert the data twice. Emit `h k bits n capacity`, then `w value`
  per logical word read by copying eight bytes, then `q key hit` per
  query. Require identical words, queries and grouped replays. Use
  exact membership to classify false positives separately.

See [wave 7](f-series/review-wave07.md) for counts, raw digests,
throughput workloads and the checked discrepancy.

## Array and matrix panels

F029–F032 use [Boost HEAD on 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
All three module pins below are identical at the inventory revision.
Initialize required submodules below `sources/`, including the
[Boost.Functional header](https://github.com/boostorg/functional/blob/3c468dd0246577c20c3d6f88b2d42be92adaafa6/include/boost/functional.hpp)
used by MultiArray. Use only pinned include trees and inspect `-MD`
output for accidental use of system headers. Build separate C++17
adapters with `-O3 -march=x86-64-v3 -DNDEBUG -ffp-contract=off` for
Intel. After the locked package build, use `mojo build -O3 --fp-mode
contract=off -I build -I benchmarks` for the separate Mojo consumers.
Keep these harnesses and their outputs under ignored directories.
Use the [native generators](../benchmarks/array_inputs.mojo) and a
separate C++ implementation. Count from zero, iterate in increasing
order, emit decimal integers separated by commas with LF terminators
and no header. Compare every field exactly.

### MultiArray addresses

Use [multi_array.hpp](https://github.com/boostorg/multi_array/blob/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array.hpp),
[multi_array_ref.hpp](https://github.com/boostorg/multi_array/blob/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array/multi_array_ref.hpp)
and [view.hpp](https://github.com/boostorg/multi_array/blob/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array/view.hpp)
at `a31951fd81aaf02530f3819681b0b79250cde79f`.

- **F029** uses an owning Int64 array with logical shape (3,5,n)
  and three padding elements per row. Allocate physical extents
  (3,5,n+3) for Boost. For n = 1…257 and i = 0…n−1 form coordinates
  ((17i+2) mod 3, (13i+1) mod 5, (97i+4) mod n). Assign i+1. Emit
  n, i, offset from the storage start in elements, value at that offset.
- **F030** uses n = 1…67, modes 0…2 and a binary64 buffer with
  cell p set to 1 + p mod 1021. Start one element into the buffer.
  In mode 0 use F029's padded layout. Mode 1 selects final-axis indices
  1,4,7,… below n. Skip the empty case when emitting rows. Mode 2
  uses (3,n,5) with three cells of row padding and exchanges the last
  two axes. Use `multi_array_ref` with the fastest-to-slowest axes
  (1,2,0) on physical extents (3,8,n) for this last mapping. Use
  positive index ranges for all slicing. In logical row-major order
  emit n, mode, logical ordinal, absolute storage offset, packed value.
  Check width 1 against 2, 4, 8 and 16 before emission.

### uBLAS products

Use [matrix_sparse.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_sparse.hpp),
[operation_sparse.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_sparse.hpp)
and [operation.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation.hpp)
at `212d9b43ad02080bb5a5d8729fcbc2e281516708`. Use n = 1…67 then
127, 257, 1027, followed by modes 0, 1, 2 at each size. Use row-major
`compressed_matrix<double>` with index base zero. Insert nonzeros in
row order and complete the row offsets. A is 11 by 17, B is 17 by n.
A[i,k] is zero if i = 3 or 3 does not divide k+2i+n. Otherwise use
(5k+i+n) mod 11 minus five. Set B[k,j] to (3j+7k+n) mod 17 minus eight
before sparsification. The integers and all intermediate sums fit in
binary64 exactly. Use width 1 and check 2, 4, 8 and 16 for identical
results. Fractional, nonfinite and rounding cases use native tests.

- **F031** uses `sparse_prod(A,B,C,true)`. Keep all B entries in mode
  0. In mode 1 keep (7j+5k) mod 11 below four. In mode 2 keep columns
  0 and n−1 plus entries where max(1,⌊n/3⌋) divides j+7k. Discard zeros.
  For each output row i emit n, mode, i, −1, row start, exclusive stop.
  Then for each stored position p in the row emit n, mode, i, p, column,
  value. Use native-only checks for zero columns and enormous logical
  dimensions. The reference allocates a dense temporary for a full row.
- **F032** uses `axpy_prod(A,B,C,true)` with a fresh row-major
  `matrix<double>`. Use all B values. Start one scalar into storage
  with row and column strides (n+3,1), (2n+3,2) and (1,20) respectively.
  Use a matrix slice for the first two layouts and a transposed range
  for the third. Emit n, mode, row-major ordinal, value.

See [wave eight](f-series/review-wave08.md) for digests and the timing
procedure.

## Graph layout panels

F033–F036 use [Boost HEAD on 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
The three module revisions linked here also match the inventory tree.
Use the C++17 and Mojo builds, flags, dependency checks and ignored
directories of the [array protocol](#array-and-matrix-panels). Generate
[these inputs](../benchmarks/layout_inputs.mojo) independently on each
side. Start indices at zero. Emit space-separated fields, no header,
one line per record. Require equal key order, field count and integer
values. Use binary64 round-trip precision for means and RMS with a
limit of 10⁻¹³(1+|reference|) on absolute differences.

### F033 · Vertex maps

Use [property_map.hpp](https://github.com/boostorg/property_map/blob/e50f16089854fe0a987f8b10d65c19e69021ff78/include/boost/property_map/property_map.hpp)
and [unordered_flat_map.hpp](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_flat_map.hpp).
For n = 1…257, build an iterator property map over n signed 64-bit
values initialized to −505 and an associative property map over an
empty flat map of the same key and value type. Use initial state
329+n. Before each draw update s = 6364136223846793005s +
1442695040888963407 modulo 2⁶⁴ and take r = ⌊s/2²⁹⌋. Generate n+3
requests with vertex r mod n. Write (37i+19) mod 1009 − 504 at
request i into both maps. Keep the last value on duplicates.

1. For each vertex v output n, 0, v, dense value, sparse presence
   (0 or 1) and sparse value, using −505 for a hole. Check presence
   before calling the Boost read operation so a hole stays absent.
2. In request order output n, 1, i, dense value, ID and sparse value.
   Check the dense gather at widths 1, 2, 4, 8, 16 and the sparse
   table at probe widths 1, 8, 16, 32, 64. Also check groups of eight
   requests for each wider probe policy.

### F034–F036 · Orders and active rows

Use Boost.Graph at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd` and
[adjacency_list.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/adjacency_list.hpp) with `vecS` adjacency and vertices,
`undirectedS`, and all n vertices present before inserting edges.
Match the order of edge insertion. Use n = 0…48, then 63, 64, 65,
127, 129, 257 and 513. For each n run the following modes in order.

| Mode | Edges in encounter order |
|---|---|
| 0 | Form a path through 0, n−1, 1, n−2, …, stopping after n IDs |
| 1 | Join zero to n−1 down to 1 |
| 2 | For each consecutive block of 18, take its first 17 vertices or the remaining prefix. In lexicographic i < j order join consecutive IDs or those with (i+j) mod 3 ≠ 0 |
| 3 | For each i ascending, take j from min(n−1,i+64) down to i+1. Join consecutive IDs or those with (3i+5j) mod 7 < 2 |

For F034 and F036 start with the identity order. Use the same draw
as F033 from initial state 329+mode. For each i ascending swap i
with r mod (i+1). Supply the inverse as an iterator property map.
Compare native widths 2, 4, 8, 16 to scalar before emitting rows.
Prefix each row with n and mode.

- **F034** uses [bandwidth.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bandwidth.hpp) and [profile.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/profile.hpp).
  Emit −1, bandwidth and profile. Then for each vertex v emit v,
  `ith_bandwidth` at v and its position.
- **F035** uses [connected_components.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/connected_components.hpp),
  [detail/sparse_ordering.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/detail/sparse_ordering.hpp) and
  [cuthill_mckee_ordering.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/cuthill_mckee_ordering.hpp). Visit the least vertex in
  each component in increasing ID order, using `find_starting_node`
  with ordinary degree. Give that deque of starts to the explicit
  ordering overload with a reverse output iterator. Only for sorting
  children use degree × (n+1) + ID to break ties. Emit −1, start
  count, identity bandwidth and result bandwidth. For each i emit i,
  start i or −1 if unavailable, order at i and inverse at i. Empty
  uses the empty result without a BFS.
- **F036** uses [wavefront.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/wavefront.hpp). Skip the empty case where
  the reference average is undefined. Emit −1, `max_wavefront`,
  `aver_wavefront` and `rms_wavefront`. For each i emit i and
  `ith_wavefront` of the vertex at position i. In native tests check
  empty results separately.

The [graph layout contracts](graph-layout.md) and
[wave review](f-series/review-wave09.md) describe independent
models, timing adaptations and verification limits.

## Lazy range panels

F037–F040 use [Boost HEAD on 2026-12-24](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use the build flags, dependency checks and ignored locations of the
[array protocol](#array-and-matrix-panels), including the matching
[Functional headers](https://github.com/boostorg/functional/tree/3c468dd0246577c20c3d6f88b2d42be92adaafa6/include).
The [native input generator](../benchmarks/view_inputs.mojo) and the
C++17 adapter generate signed 64-bit values independently.

Use n = 0…66, 127, 128, 129, 255, 257, 1027, 4099 in order and j = 0…7
within each n. For side d = 0 (left) or 1 (right), start at physical
index b = 1 + (n+j+d) mod 3. Use steps (1,1,1,1,2,3,7,17) on the left
and (1,1,1,1,3,2,5,7) on the right, indexed by j. The left has n logical
values. The right has n, n+3 or n−⌊n/4⌋ for j modulo 3 equal to 0, 1
or 2 respectively. For k logical values allocate b cells if k is zero,
otherwise b + (k−1)step + 1. Start s = 13457 + 37n + 527d and for each
physical cell update s = 6364136223846793005s + 1442695040888963407
modulo 2⁶⁴. Use ⌊s/2³²⌋ mod 257 − 128.

Emit CSV without a header. Begin each panel with n,j,−1,result-length.
For each result in order emit n,j,i followed by the fields below, with
zero-based output index i. Compare all fields exactly. Use Boost.Range
[stride](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/strided.hpp)
over the suffix beginning at b throughout.

- **F037** writes physical index, original value and value after subtracting
  i mod 7 through the borrowed position. Start fresh for each adapter.
- **F038** uses [filtered](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/filtered.hpp)
  and [filter_iterator](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/filter_iterator.hpp).
  Write each x ≥ threshold. Thresholds for j = 1, 2, 3 are 125, −128,
  129, otherwise zero. Compare selected values. The Boost iterator may
  seek a match at construction. Kiln tests delayed pulls separately.
- **F039** uses [transformed](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/transformed.hpp)
  and [transform_iterator](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/transform_iterator.hpp).
  Write 3x+j and the sum before and after adding that value, starting
  at 7. Use a scalar running sum over Boost and both iterator scans
  over Kiln.
- **F040** uses [zip_iterator](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/zip_iterator.hpp).
  Advance both end iterators from their starts by the smaller logical
  length. Write x, y and (j+1)x−y. Kiln's checked equal-length policy,
  move-only positions, origin checks and exhaustion are native contracts.

The [review](f-series/review-wave10.md) describes the separate timing
panels. No reference implementation ships with the library.

## Conversion and wire panels

F041–F044 use [Boost HEAD on 2026-12-24](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Apply the [array protocol](#array-and-matrix-panels) for C++17 flags,
include roots and dependency checks. Keep the independent C++ and
Mojo emitters in ignored work areas. For each F identifier preserve
`boost.raw` and `mojo.raw` under `profiling/F0NN/intel/` or the
assigned machine's directory. Emit decimal integers separated by spaces,
one row per line. Require exact agreement on values, statuses and input
identity. Preserve discrepancies with a separate exact model. See the
[review](f-series/review-wave11.md) for results and timing drivers.

Use width 8 for native groups. Start with state 437 unless specified
and advance once per input before use, even for overwritten fixtures.
The [generator](../benchmarks/value_inputs.mojo) multiplies the state by
6364136223846793005 then adds 1442695040888963407 modulo 2⁶⁴.
Number integer types 0 through 7 in order of increasing bits 8, 16,
32, 64 with signed before unsigned. In both conversion panels write
integer values modulo 2⁶⁴, zero on failure. Status 1 denotes negative
overflow, 2 positive overflow and 0 success.

- **F041** uses [numeric_cast](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/cast.hpp).
  Reset for each source and target pair. Generate q = 0…4095. Use q for
  q < 256 and 255−q for 256…511. For 512…639 form four groups of 32
  around target minimum, target maximum, source minimum and source
  maximum in order. Add (q mod 32)−16. Otherwise take the current state.
  Reduce all patterns to the source width, interpreting signed patterns
  in two's complement. Catch the two Boost overflow exceptions. Emit
  source ID, target ID, q, input, status and output. Independently
  compare sign-extended mathematical integers to exact target bounds.
- **F042** uses [converter](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/converter.hpp),
  [rounding policies](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/converter_policies.hpp) and
  [range checks](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/detail/converter.hpp). Number Float32 and
  Float64 as 0 and 1. For each integer destination and policy Trunc,
  Floor, Ceil and RoundEven (0…3), start with q = 0…4095 and
  x = (q−2048)/8. Add q = 4096…4223 with g = ⌊(q−4096)/8⌋.
  Write L and U for the exact inclusive lower and exclusive upper
  bounds. For g = 0…3 start at L+(g−2)/2, for 4…7 at U+(g−7)/2,
  for 8…11 at (g−10)/2, otherwise at 2^(62+g−12). Round to the
  source type and step (q mod 8)−4 times with `nextafter` toward
  larger values for positive steps and smaller values for negative
  steps. Emit source ID, target ID, policy ID, q, x widened to Float64
  and bitcast to UInt64, status and output. Keep Boost's `out_of_range`
  status. Call `convert` only when that status is zero **and** the
  policy's `nearbyint` lies in [L,U). Emit a zero placeholder otherwise.
  Decode the binary significand and exponent as an exact integer
  fraction. Divide with remainder, resolve sign and ties under the
  stated policy and check the rounded integer against [L,U).
- **F043** uses [clamp_range](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/clamp.hpp)
  and [is_clamped](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/is_clamped.hpp). For k = 0…1023 use
  n = k mod 137 and state 437+k. Let l = (37k+9) mod 2048−1024
  and h = l+(29k mod 512). With u the upper 32 state bits, use
  x = (u mod 4096)−2048. Replace x by l or h when (i+k) mod 7
  is 0 or 1. Finally, if k is divisible by four and i < n−1 use
  l+u mod (h−l+1), taking the remainder before adding l.
  Compare natural order and greater-than with reversed bounds. Emit
  k,n,l,h and both first outside indices (n for none), then one row
  per i with index, x, membership, clipped copy, in-place value and
  reversed-order copy. Check against two independent strict comparisons.
- **F044** uses [endian_load](https://github.com/boostorg/endian/blob/4bffdf3defc2836409e72622066a40d8396088ae/include/boost/endian/detail/endian_load.hpp)
  and [endian_store](https://github.com/boostorg/endian/blob/4bffdf3defc2836409e72622066a40d8396088ae/include/boost/endian/detail/endian_store.hpp). For n = 2…8 bytes,
  unsigned then signed, big then little, reset the state. Pack 4,099n
  successive high bytes after one guard byte. Decode an n-byte field
  using the smallest compatible type. Complement its low 8n bits and
  encode at the same width, with sign extension for signed values.
  Encode the original value in the other byte order to check in-place
  reversal. Emit n, signed flag, little flag, index, input bytes,
  decoded integer, changed bytes and reversed bytes. Interpret each
  byte string as a big-endian unsigned number for reporting. Check
  independently by positional arithmetic and byte reversal.

## Early exit panels

F045–F048 use [Boost.Algorithm](https://github.com/boostorg/algorithm/tree/b2ce2859f938e076e39bd35b22cab10c24d9a235)
at `b2ce2859f938e076e39bd35b22cab10c24d9a235`, selected by
[Boost HEAD on 2026-12-24](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the inventory revision under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use the [array protocol](#array-and-matrix-panels) for C++17 flags,
include roots and dependency checks and the [conversion protocol](#conversion-and-wire-panels)
for the recurrence, ignored directories and raw format.

Use all n from 0 to 130, then 159, 191, 192, 193, 201, 255, 256,
257, 511, 512, 513, 1,027, 4,099 and 65,539. For each of ten modes
test offsets 0, 1 and 7 into allocated storage with a final guard.
Start state 641 for every array and advance before each element.
Generate the inputs independently in C++ following
[sequence_inputs](../benchmarks/sequence_inputs.mojo).

For F045–F047 a hit is a byte ≥ 128. Use 128 plus the high seven
state bits for a hit and zero otherwise. The guards are 91.
The modes are specified by hit position i as follows.

| Mode | Marked indices | Mode | Marked indices |
|---:|---|---:|---|
| 0 | None | 5 | All except ⌊n/2⌋ |
| 1 | All | 6 | High state bit set |
| 2 | Last | 7 | i < ⌊2n/3⌋ |
| 3 | First | 8 | i ≥ ⌊n/2⌋ |
| 4 | First or last | 9 | Top ten state bits zero |

For F048 start with Int32 2i plus the top bit. Negate in modes 5, 7
and 8. Mode 6 uses the signed high 32 state bits instead. Mode 9
uses ⌊i/5⌋. When n ≥ 2 replace index 1, ⌊n/2⌋ or n−1 with −1 in
modes 1, 2 and 3 respectively. Tie the last two keys by copying
the penultimate key in modes 4 and 8. Replace the last key with 1
in mode 7. Use −57 for the guard elements.

Write n, mode, offset, native width if applicable, the input
fingerprint, then the following results in order. The fingerprint
starts at zero and takes 257 times the previous value plus the new
element modulo 2⁶⁴. Use width zero for the generic callback path
and 1, 2, 4, 8, 16, 32, 64 for lane paths. Report Boolean values
as 0 or 1. Convert iterators to distances from the span start.

- F045 compares [all_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/all_of.hpp), [any_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/any_of.hpp),
  [none_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/none_of.hpp) and [one_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/one_of.hpp) on the marked predicate.
- F046 uses [find_backward](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/find_backward.hpp) for the last zero, nonzero,
  marked byte and unmarked byte.
- F047 reports [partition_point](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/partition_point.hpp) on the maximal valid
  prefix, followed by [is_partitioned_until](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/is_partitioned_until.hpp) on the whole
  range. Obtain the prefix length before performing lookup.
- F048 uses [is_sorted](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/is_sorted.hpp) with `is_sorted_until` and
  `less`, `greater`, `less_equal` and `greater_equal` on integers.
  The last two test for the first failing strict step.

Require each field to match Boost and a separate model counting and
listing marked positions, locating a mark after the first missing
position and enumerating adjacent inequalities. No floating-point
tolerances apply. The [review](f-series/review-wave12.md) specifies
the timed subsets.

## Tokenization panels

F049–F052 use [Boost.Algorithm](https://github.com/boostorg/algorithm/tree/b2ce2859f938e076e39bd35b22cab10c24d9a235)
at `b2ce2859f938e076e39bd35b22cab10c24d9a235` and
[Boost.Tokenizer](https://github.com/boostorg/tokenizer/tree/743082f58e964e7cef353a9678edaae055691ca0)
at `743082f58e964e7cef353a9678edaae055691ca0`.
[Boost HEAD on 2026-12-24](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the inventory both select these revisions under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use the [array protocol](#array-and-matrix-panels) for C++17
flags, include roots and dependency checks. Keep C++ drivers in
`sources/F049` through `sources/F052` and raw files in
`profiling/F0NN/<machine>`. See the [API guide](tokenization.md)
and [wave review](f-series/review-wave13.md).

Generate inputs independently following [token_inputs](../benchmarks/token_inputs.mojo).
Use n = 0…130, 159, 191, 192, 193, 201, 255, 256, 257, 511, 512,
513, 1,027 and 4,099 at starting offsets 0, 1 and 7 plus 65,521
at offset 1. Keep one guard byte at the end. Use all twelve groups
g and all modes below at every length and offset. Start state s
at 379 for each input and advance before each byte by
`s = 6364136223846793005*s + 1442695040888963407` modulo 2⁶⁴.
In this table i is the zero-based byte position. Repeat strings
cyclically and truncate at n. Unspecified bytes are `a`.

| g | Input | Literal for F049 |
|---:|---|---|
| 0 | All `a` | Empty |
| 1 | Commas | Comma |
| 2 | Plus signs | `x` |
| 3 | `"a,,++o,+ "` | `",+"` |
| 4 | Index [255,0,97,97] by the top two bits of s | `"a\0a"` |
| 5 | Dot at i mod 18 = 0 | Seven `a` bytes |
| 6 | `"a::b=+c!"` | The same eight bytes |
| 7 | `"blah:boo+"` then 214 `z` bytes | `"blah:boo+"` |
| 8 | `"ab"` | 16 copies of `"ab"` then `a` |
| 9 | One `b` at n−64 if n ≥ 65 | `"ab"` then 63 `a` bytes |
| 10 | Alternate space and tab from i=0, overriding residues 66 and 67 modulo 71 with `x` and `y` | Space then tab |
| 11 | High byte of s | 17 bytes (79j+19) mod 256 starting at j=0 |

- F049 uses [first_finder](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/finder.hpp)
  with [find_iterator and split_iterator](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/find_iterator.hpp)
  on pointer pairs in modes 0 and 1. Use the complete byte string
  for the pattern, including embedded zeros. Record iterator range
  ends relative to the beginning of the span.
- F050 uses [char_separator](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp)
  with comma plus bytes 9 through 13 and 32 as dropped, `+=:`
  as kept. Use drop and keep empty tokens in modes 0 and 1.
  For both tokenizer panels instantiate [token_iterator](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_iterator.hpp)
  on `const char*` with a two-pointer token whose `assign` stores
  both iterators. This avoids copying any field contents. The
  compared separator sets are disjoint and exclude NUL because
  Boost's constructor receives null-terminated lists.
- F051 uses [offset_separator](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp#L380-L404).
  Use wrapping in modes 0 and 2, one pass in 1 and 3. Allow a
  partial last field only in 0 and 1. For g mod 6 use [1], [3],
  [0,2,3,0,1,0,5], [64,33,17,1,0,8,2,4,32], [257] or the sequence
  (11j+3) mod 23 starting at zero, with 17 terms for g=5 and
  129 for g=11. Keep raw Boost results. In a separate matched run
  track the index into the schedule, rejecting any short field
  before emitting it in strict mode. Do not send an empty schedule,
  negative lengths or repeating all-zero lengths to Boost.
- F052 uses [trim_all_copy_if and trim_fill_copy_if](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/trim_all.hpp)
  on strings with a predicate accepting only bytes 9 through 13
  and 32. Mode 0 retains the first byte per internal run. In modes
  1, 2 and 3 use the empty string, `"#"` and the five bytes
  `"::\0++"` respectively.

Write one record per n, g, offset and mode. Append width for
native results. Use 1, 8, 16, 32, 64 for bytes and 1, 2, 4, 8
for lengths. Include the input fingerprint starting from zero and
updating by `h = 257*h + byte` modulo 2⁶⁴. Finish with `x` and
hexadecimal data. For F049–F051 encode each start and exclusive
stop in order as unsigned little-endian 16-bit integers. For
F052 encode the result bytes. Require all keys exactly once.
Compare every byte to an independent scan and to matched Boost,
including empty outputs. No tolerances apply.

## Range composition panels

F053–F056 use [Boost.Algorithm](https://github.com/boostorg/algorithm/tree/b2ce2859f938e076e39bd35b22cab10c24d9a235)
at `b2ce2859f938e076e39bd35b22cab10c24d9a235` and
[Boost.Range](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
at `7481e429b023655a6e77799d5f2cf4788145d494`.
[Boost HEAD on 2026-12-24](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the inventory both select these revisions under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use the [array protocol](#array-and-matrix-panels) for C++17
flags, include roots and dependency checks. Keep C++ drivers in
`sources/F053` through `sources/F056` and raw files in
`profiling/F0NN/<machine>`. See the [API guide](range-composition.md)
and [wave review](f-series/review-wave14.md).

Generate unsigned byte inputs independently following
[composition_inputs](../benchmarks/composition_inputs.mojo).
Use the lengths and starting offsets of the [tokenization panels](#tokenization-panels).
Fill unused bytes with 238. Use ten groups g and every mode below.
Start s at 617 and update before each byte by
`s = 6364136223846793005*s + 1442695040888963407` modulo 2⁶⁴.
At zero-based index i select the entry at g in this list.

| g | Input byte |
|---:|---|
| 0 | 7 |
| 1 | i mod 251 |
| 2 | 250 − (i mod 251) |
| 3 | i mod 2 |
| 4 | Top byte of s |
| 5 | Top two bits of s |
| 6 | ⌊i/8⌋ mod 19 |
| 7 | ⌊i/65⌋ mod 3 |
| 8 | 255 if i mod 127 = 64, otherwise 0 |
| 9 | 0 if i mod 23 < 11, otherwise the top byte of s |

Wrap a pointer pair in `make_iterator_range`. For a backwards
sequence use [reversed](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/reversed.hpp)
on the entire input, **then** apply [strided](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/strided.hpp)
if a step k > 1 is specified. The physical indices are n−1−jk
for nonnegative j while the index stays nonnegative.

- F053 uses [transform_inclusive_scan](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx17/transform_inclusive_scan.hpp)
  and [transform_exclusive_scan](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx17/transform_exclusive_scan.hpp).
  Seed every scan with 19 and use signed 64-bit results. Map x to
  3x+7 in modes 0, 1, 2 and 4. Use inclusive sum, exclusive sum,
  exclusive maximum and inclusive sum on the backwards sequence
  with step two, respectively. In mode 3 map x to x when
  x mod 4 = 1, otherwise zero, and retain the rightmost nonzero
  value in each inclusive prefix.
- F054 reverses the input. Mode 0 uses [indexed](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/indexed.hpp)
  from 17 and XORs each byte with the low byte of its label. Modes
  1, 2 and 3 copy the backwards sequence with steps 1, 2 and 5.
  In mode 4 label the backwards sequence of step two from 17 and
  apply the XOR in place. Record the entire source in original
  physical order after mutation. Start afresh on each invocation.
- F055 uses [adjacent_filtered](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/adjacent_filtered.hpp)
  with the ordered test previous < current. Mode 0 keeps the first
  item. Mode 1 omits it. Keep raw `adjacent_filtered_excl` results,
  then for the matched run advance this iterator once on nonempty
  input before reading values. Mode 2 takes at most three results
  of mode 0. Mode 3 applies mode 0 to the backwards sequence with
  step two.
- F056 uses [uniqued](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/uniqued.hpp)
  under byte equality. Modes 0 and 1 return all run heads. Mode 2
  reads at most three. Mode 3 returns all run heads of the backwards
  sequence with step two.

Write one record per n, g, offset and mode. Append width for native
results. Use 1, 2, 4, 8 and 16 for F053–F054 and 1, 4, 8, 16, 32
and 64 for F055–F056. Include the input fingerprint starting from
zero and updating by `h = 257*h + byte` modulo 2⁶⁴. Finish with `x`
and the hexadecimal result bytes. F053 values fit unsigned 32-bit
words, encoded little-endian. Require every key exactly once.
Compare all result bytes with an independent model and matched
Boost, including the empty cases. No numerical tolerances apply.


## Fixed-rank histogram panels

F057–F060 use [Boost.Histogram](https://github.com/boostorg/histogram/tree/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram)
at `f9017f94684583eeef80eb230768c932a8a6e76c` from
[Boost](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
at `6934358351116f9308d3893b63a2f1512dd74613` under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Inspect `axis/regular.hpp`, `histogram.hpp`, `detail/fill_n.hpp`,
`weight.hpp`, `algorithm/project.hpp`, `algorithm/reduce.hpp` and
`algorithm/sum.hpp`. The [wave report](f-series/review-wave15.md) gives
build flags and [the driver](../benchmarks/histogram_nd.mojo) the native
workloads. Keep external adapters in ignored `sources/`.

Use three regular axes [0, B) with B = 32, 16, 8 and both flows.
For each n in 0, 1, 13, 257, 4099 and 65521 and mode 0, 1, 2 reset
UInt64 state to 20261226. For each zero-based sample i, advance once
per axis with the recurrence s ← 6364136223846793005s +
1442695040888963407 modulo 2⁶⁴. Set coordinate d to
`(((s >> 32) % (4*B + 8)) - 4) / 4` using signed subtraction and real
division. Mode 1 sets all coordinates to one when i % 17 is nonzero.
Mode 2 sets coordinate d to NaN if 7 divides i+d and then to positive
infinity if 11 divides i+d. Use weight ((i % 13) − 6) / 8.

Compare Boost's UInt64 vector-backed scalar and three-row bulk fills
and `make_weighted_histogram` bulk fill. Then project the count table
onto axes 2 and 0 in that order. Separately reduce the same table with
`slice_and_rebin` for [1,30) by 3, [2,16) by 2 and [0,8) by 2, cropping
the middle axis and shrinking the others. Traverse each output in
lexicographic index order including every flow bin. Emit one line per
cell with n, mode, operation (0–4 in the order above), indices and the
integer count or the exact integers weight sum × 8 and squared sum × 64.
Finish each case with n, mode, 5 and n minus the reduced total including
flows. Use space-separated decimal fields and LF. Compare every field
exactly with Kiln widths 1, 2, 4, 8 and 16. Timings use only modes 0 and
1 for the last three sizes.

## Graph metric panels

F061–F064 use [Boost.Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph)
at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd` from
[Boost](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Keep comparison programs in ignored `sources/F061`. Use C++20,
`adjacency_list` with vector storage and dense vertex indices. Assign
edge indices in insertion order. Use the same input IDs as Kiln.

- `degree_centrality.hpp` on a bidirectional graph. Select all subsets
  of the nine ordered pairs over 0,1,2 plus a second copy of (0,1),
  (1,2) and (2,2). Include isolated vertex 3 and compare default
  centralities and prestige with masked CSR counts.
- `sloan_ordering.hpp` on connected simple graphs through five vertices.
  Insert pairs lexicographically. Supply endpoints 0 and n−1, signed
  priority storage and weights 1 and 2. Verify each maximum priority
  by scanning the current front, allowing any Boost tie. Check each
  permutation and count active rows independently.
- `edge_coloring.hpp` on all simple graphs of one through six vertices.
  Use an integer edge property map and the same insertion order.
  Verify distinct labels at every vertex and the Δ+1 palette bound.
- `howard_cycle_ratio.hpp` on all directed graphs through three vertices,
  including loops, and all loop-free directed graphs of four vertices.
  Use the weights and 163 additional multigraphs in the
  [native model](../tests/test_mean_cycle.mojo). Compare both extrema,
  validate the ordered edge witnesses and cross multiply exact integer
  sums and lengths. Keep the unmodified trace. Repeat with a detached
  weight-17 arc to test sensitivity to the internal ratio bound.

See [wave 16](f-series/review-wave16.md) for comparisons and timings.

## Polyline panels

F065–F068 use [Boost.Geometry](https://github.com/boostorg/geometry/tree/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms)
at `f39de8c30322067d0ed2c99b52ab9a140ea53c66` from
[Boost](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Use Cartesian `model::linestring<model::d2::point_xy<double>>` with
default strategies and no R-tree. Keep C++20 adapters in ignored
`sources/F065`. Use [the input generator](../benchmarks/polyline_inputs.mojo)
for groups 0 through 11 and n in 1, 2, 3, 7, 13, 16, 19, 32, 67, 128,
257. Discard the padding vertex on each. Pair `path(group,n,0)`
and `path(group,n+3,1)`.

* Call `simplify.hpp` on the first input with `tolerance(group)`.
  Compare coordinates, then check every retained index with a recursive
  integer model. Multiply squared segment distances by the common squared
  length or one and compare with the exact rational binary64 threshold
  squared in the same units. For differences replay the floating
  projection in `strategies/cartesian/distance_projected_point.hpp`.
* Call `densify.hpp` with `limit(group)`. Require equal count and
  coordinate differences within `8e−15 × max(1, abs(a), abs(b))`
  where a and b are the corresponding endpoint coordinates. Also form
  the independent integer-weighted numerator before dividing by the
  number of pieces.
* Use `discrete_frechet_distance.hpp` and `discrete_hausdorff_distance.hpp`.
  Run Hausdorff in both directions. Compare distance within 2e−15
  relative, zero exactly. Check both Fréchet orders against a full
  integer table and every Hausdorff witness against exhaustive pairs
  at widths 1, 2, 4, 8 and 16.

The [wave review](f-series/review-wave17.md) reports differences and timings.

## Property tree panels

F069–F072 use [Boost.PropertyTree](https://github.com/boostorg/property_tree/tree/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree)
at `7a7b02b09d38c542ff84d10c14eafdabc21105f1` from
[Boost](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Use `ptree.hpp`, `string_path.hpp`, `ini_parser.hpp` and `json_parser.hpp`.
Keep the C++20 adapter in ignored `sources/F069`. For each n from 0 to
96 compare key and data byte lengths, content and child counts in
preorder. Include these operations.

- Start with root data `root`. For i in [0,n) append key `k` followed
  by 71i mod 17, data 17i. Give it i mod 5 children with key `p`
  followed by j mod 2 and data i+j. Insert a first child, remove child
  1+floor(n/2) for positive n, copy and edit the first child. Compare
  both trees.
- On a fresh tree use `/` to separate `config`, `s.` followed by i mod
  19 and `value`. Put i and add `extra` for each i. Keep duplicate keys.
- Read the [generated INI](../benchmarks/property_inputs.mojo) and
  write it back. For JSON use an escaped Greek alpha title and repeated
  `name` keys suffixed with i mod 7. Their arrays contain i with an `e-3`
  exponent, both booleans, null and text with a tab and quote. Compare
  projected trees and `write_json` with pretty printing disabled.

For timing, use the same generator at 7, 67 and 509 sections. Prebuild
paths for lookups and inputs for conversions. Construct, copy, look up
all `section-i.value` paths, read or write INI, read or write JSON, and
measure projection from the parsed document separately in Kiln. Include
strings of n copies of `abcdefghijklmnop` and a variant replacing the
last letter in each copy by LF. Consume sizes or the sum of result
lengths. See [the review](f-series/review-wave18.md) for exclusions.

## URL editing panels

F073–F076 use [Boost.URL](https://github.com/boostorg/url/tree/7129f9c84d21c98bd158a0a08fac357e7f41876c)
at `7129f9c84d21c98bd158a0a08fac357e7f41876c` from
[Boost](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
This revision supersedes the URL gitlink in the original plan for this
panel. See `include/boost/url/impl/url_base.hpp`, `params_ref.hpp`,
`params_encoded_ref.hpp`, `segments_ref.hpp`, `segments_encoded_ref.hpp`
and `src/detail/normalize.cpp`. Compile each of the 19 sources below
`src` as C++20 with that module first in the include order, archive
the objects and link the ignored `sources/F073` adapter against them.

Use `url::normalize` and `url::resolve(url_view)`. Take every four-part
path over empty, `a`, `.`, `..`, `%2e`, `%2E.`, `%2f` and `b:c`.
Prefix with `./`, `/./`, `x:./` or `ScH://Us%65r@%45X%2fG:0/` and
append `?p=%3b%26#%41` for normalization. For resolution omit the
prefix and suffix, excluding empty and `b:c` first segments. Resolve
against `http://h/a/b?q#old`, `http://h`, `x:b:c/d` and `x:/a/b/`.
Include separate empty markers, authorities, absolute references,
different scheme case and punctuation. Check normalization idempotence
and parse each result.

For n=0 through 256 run both `address` spellings, `edit_query` on
`query_text`, `edit_path` on relative and root-prefixed `path_text`
and resolve `../next/%7e?q#` against `http://u@h/` plus `path_text`.
Use the [native input and edit definitions](../benchmarks/uri_inputs.mojo).
Use `params` with `space_as_plus=false`, `encoded_params`, `segments`
and `encoded_segments`. For an empty query start with no marker in the
Boost URL to represent zero fields. Add repeated delimiters, encoded
punctuation and leading dot examples. Compare full encoded bytes.
The [review](f-series/review-wave19.md) describes the scope and timing.

## Mutable storage panels

Use the [list](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/list.hpp),
[space-optimized ring](https://github.com/boostorg/circular_buffer/blob/6b36a49b8dd625c77501e71f20bc1bc1189a917d/include/boost/circular_buffer/space_optimized.hpp),
[Fibonacci heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/fibonacci_heap.hpp)
and [Dijkstra](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp)
headers. Keep a C++20 adapter in ignored `sources/F077`. Compare
list orders for n=1 through 9 and all nonempty ranges from [0,n)
before positions 0 through 3 in [10,11,12,13]. Use equal allocators.

Define `BOOST_CB_TEST` for the internal reservation observer. For
capacity n from 0 to 39 and all floors 0 through n, start empty. Push
2n+1 increasing integers, pushing at the back on multiples of three
and at the front otherwise. Drain n alternating ends starting with
the back. Push n integers at the back and pop the front after every
odd index. Clear. Compare size, reservation and both endpoint values
initially and after each operation, using −1 for absent endpoints.

Match the [native workloads](../benchmarks/addressable_storage.mojo)
with signed 64-bit values, a min-ordered Fibonacci heap, pairs
(distance, vertex) for queue-only work and a directed `vecS` adjacency
list for [path fixtures](../benchmarks/addressable_inputs.mojo).
Use the old default implementation at `ac56c5a` with the same graph
inputs and output checksums. See the [review](f-series/review-wave20.md).

## Boost.GIL color images

Use the F081–F084 [header revisions](../prompts/f-next.md#wave-21--color-images)
and local `sources/F081`. With [color_inputs](../benchmarks/color_inputs.mojo)
fill packed `rgb8_pixel_t` and `bgra8_pixel_t` buffers of width n+2
and height four. Require three and four bytes respectively. Keep the
central n columns via `subimage_view`. Copy the RGB crop and use
`flipped_up_down_view` for the rest. With `copy_and_convert_pixels`
convert RGB to gray, split RGB via `copy_pixels` and `planar_rgb_view`,
replicate red through `nth_channel_view`, reassemble RGB and add
alpha to RGB. Convert BGRA to RGB, RGBA and gray. For n from 1
through 129 compare each output byte including each separate plane.

For the [benchmark](../benchmarks/color_images.mojo) keep input
creation outside the timed region. Allocate each destination, convert,
consume the byte count plus bytes at start, middle and end weighted
1, 3 and 7, and release. Combine plane returns with weights 1, 3 and 5.
Keep the whole result live across consumption. See the [measurements
and limits](f-series/review-wave21.md).

## Boost.Interval enclosures

Use the F085–F088 [header revisions](../prompts/f-next.md#wave-22--real-interval-arithmetic)
and local `sources/F085`. Use `interval<double>` with
`policies<save_state<rounded_arith_std<double>>, checking_base<double>>`.
Keep the hardware rounding control enabled. Compile with
`-frounding-math -fno-fast-math -ffp-contract=off`. Pass the original
binary64 patterns. Canonicalize empty answers to (+∞,−∞). Ignore zero
sign and merge split pieces if the rounded bounds meet.

Compare hull, intersection, sum, difference, product, division,
both split components, absolute value, square, root and Horner on
[[0.1,0.2], [−0.5,0.25], [1.125,1.125]]. Compare `cer` and `pos`
predicates for all six relations. Independently evaluate finite
corners as exact rational numbers. For quotients use reciprocals of
the positive and negative pieces before multiplying. Round once per
operation and check roots by exact squaring. See the [review](f-series/review-wave22.md)
for test parameters and exceptions.

Use the [native timing inputs](../benchmarks/real_intervals.mojo)
and an additional C++ run using `rounded_arith_opp<double>` with its
unprotected operations under one saved rounding state per batch.
For comparable work include endpoint consumption, split components
and allocation of the polynomial results. Build the points, sides
and coefficients before timing.

## Boost.LexicalCast and Boost.Convert

Use the F089–F092 [header revisions](../prompts/f-next.md#wave-23--whole-field-conversion)
and local `sources/F089`. Feed a length-delimited `std::string_view`
to `boost::conversion::try_lexical_convert` for integers, bool and
double. Preserve internal NUL bytes. Compare Boolean success and
the entire result on success, including the bits of a real zero.
For an optional or a required value, use `boost::convert` with
`cnv::lexical_cast` and with `throw_on_failure` respectively. For
lazy recovery trim a copy in the C locale and count fallback calls.
Also run `cnv::charconv` on a string. It accepts a numeric prefix and
rejects an initial plus. Limit comparisons to shared syntax.
For the shortest scientific digits use `std::to_chars` with
`std::chars_format::scientific` and check the round trip independently.

Run the [native driver](../benchmarks/field_conversion.mojo) with
`pixi run --locked mojo run -I src benchmarks/field_conversion.mojo`.
For the C++ driver reuse each byte interval, reserving a vector of
optionals in the column case. See [Wave 23](f-series/review-wave23.md)
for workloads and differences in accepted fields.

## Boost.ProgramOptions

Use the F093–F096 [module revision](../prompts/f-next.md#wave-24--command-line-and-configuration-options)
and local `sources/F093`. Compile the module's `src` translation
units except `winmain.cpp` and link the resulting static archive.
Register `quiet,q`, `verbose,v` and `ui.dark` as `bool_switch`,
`count,c` as an integer defaulting to 13, `input,I` and `ui.font`
as composing vectors of strings and `files` as a composing vector
for all positional arguments. Use `command_line_parser` with
`unix_style` minus `allow_guessing`. Parse the text through
`parse_config_file`, call `store` for CLI then config and `notify`.

Use [option_inputs](../benchmarks/option_inputs.mojo) with n from
0 through 15 and g from 0 through 63. Normalize positional names
to empty strings and switches to `1` or `0`. Compare ordered names,
values, final cardinalities, values, default status and positionals.
For timing use `pixi run --locked mojo run -I src benchmarks/program_options.mojo`.
See [Wave 24](f-series/review-wave24.md) for boundaries and results.

## Boost.Iostreams byte devices

Use the F097–F100 [module revision](../prompts/f-next.md#wave-25--byte-streams-and-filters)
and local `sources/F097`. Wrap `array_source` and `array_sink`
in `boost::iostreams::stream`. Check a seek relative to the end,
a `copy` to a `tee` with two back inserters in blocks of seven
and a fixed output stream. Feed all bytes to `newline_filter::put`
and close the output for each of `posix`, `mac` and `dos`.
Count bytes and LF with `counter` and a null sink. Use
`newline_checker::get` through EOF and close the input to
recognize a final CR. Compare the three presence flags, mixed
and final-newline flags and every normalized output byte.

The [timing driver](../benchmarks/byte_streams.mojo) runs with
`pixi run --locked mojo run -I src benchmarks/byte_streams.mojo`.
Preallocate the C++ fixed windows too. Boost's tee expects
blocking devices. Compare full windows with Boost. Check
short output and resumability in the [native suite](../tests/test_stream_copy.mojo).
See [Wave 25](f-series/review-wave25.md) for the panel.

## Boost.Regex byte expressions

F101–F104 use [Boost.Regex](https://github.com/boostorg/regex/tree/a640597d6e118bf76ca2067b629fa1336f58409a)
at `a640597d6e118bf76ca2067b629fa1336f58409a` under the
[Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
See the [four headers](../prompts/f-next.md#wave-26--byte-regular-expressions)
and `include/boost/regex/v5/regex_iterator.hpp`. Compile the separate
`sources/F101` adapter against `boost/regex.hpp`. Use an explicit
byte range, the default grammar, `match_single_line` and `match_posix`.
Use `format_literal` with and without `format_first_only`. Spell
vertical tab as `\x0B` in Boost to exclude its broader character class.
Use the C locale. Compare the whole-span answer, first offsets,
iterator offsets and both replacement strings including embedded NULs.

Run `pixi run --locked mojo run -I src benchmarks/byte_regex.mojo`
for the [native timings](../benchmarks/byte_regex.mojo). Match
construction and query work separately as described in
[Wave 26](f-series/review-wave26.md).

## Boost.Chrono and Boost.DateTime

F105–F108 use [Chrono](https://github.com/boostorg/chrono/tree/1207f5b403459f3fa2900252edcde9051f904d22),
[DateTime](https://github.com/boostorg/date_time/tree/6248d64ed94916e446c83a038e8c8208ebb262ee)
and [Multiprecision](https://github.com/boostorg/multiprecision/tree/a585504efa59a27ab9c1a2d4f1daca6b152f6588)
at the linked commits under the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
See the [four primary headers](../prompts/f-next.md#wave-27--durations-and-timestamps)
and `boost/chrono/{floor,ceil,round}.hpp`,
`boost/date_time/posix_time/posix_time.hpp` and
`boost/multiprecision/cpp_int.hpp`.

Compile the separate `sources/F105` adapter with microsecond
resolution. Compare integer products and remainders with `cpp_int`
before a signed range check. Reset a 64-bit LCG to 20261227 per
group, multiply by 6364136223846793005 and add 1442695040888963407
with wraparound. Test 4,096 counts in each of 13 period pairs.
Use small counts through ±1,000,000, both signed endpoints and
full words. All 53,248 rows agreed on all four policies. Compare
`duration_cast`, `ceil`, `floor` and `round` directly on the
12,288 small rows where the six common periods and intermediate
counts fit Chrono. Include consecutive periods near `Int.max`,
huge conversions and reciprocal extremes in the integer oracle.

Generate 16,384 dates in years 1401…9998 with shifts of up to
180 days in either direction. Compare day carry, time, epoch
count, difference and both ISO renderings and parses to `ptime`.
All rows matched. Use native checks before 1400 and for grammar
rejections. Run `pixi run --locked mojo run -I src benchmarks/civil_time.mojo`
for the [measurements](f-series/review-wave27.md). Use the same
seed, dates, offsets, rounding and output ownership as the driver.

## Boost.Units

F109–F112 use [Units](https://github.com/boostorg/units/tree/f39b667d7803a6428d869c0087d92128b1212685)
at `f39b667d7803a6428d869c0087d92128b1212685` and
[Multiprecision](https://github.com/boostorg/multiprecision/tree/a585504efa59a27ab9c1a2d4f1daca6b152f6588)
at `a585504efa59a27ab9c1a2d4f1daca6b152f6588` under the
[Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
See the [four headers](../prompts/f-next.md#wave-28--dimensioned-values)
and `boost/units/{systems/si,pow,systems/temperature/celsius,systems/temperature/fahrenheit}.hpp`
and `boost/multiprecision/cpp_bin_float.hpp`.

Compile the ignored `sources/F109` adapter. For extreme scales
feed binary64 patterns, form the product and ratio with 180
binary digits and compare twice the magnitude to the sums of
adjacent representable values. Require exact agreement at
midpoints, including the zero and infinity boundaries. Test
65,536 finite triples with alternating sign, some factors equal
or one, and another 6,144 subnormal cases at ratios 3/2, 5/4 and
1/2. For the [8,192 ordinary rows](f-series/review-wave28.md),
use a = (1 + word mod 100000)/64, b = (1 + word mod 20000)/32
and c = ((word mod 160000) − 20000)/128, consuming three words
per row. Continue the [duration LCG](#boostchrono-and-boostdatetime)
after 196,608 words.

Check fourteen results per row. Require exact agreement on addition,
scaling, speed, force and cubing. For cube roots, inverse cubes and
three scale changes allow eight binary64 epsilons relative. For
absolute and difference temperatures allow sixteen epsilons times
the largest magnitude among the inputs, result, intermediate
Kelvin readings and one. All 114,688 values passed. Run
`pixi run --locked mojo run -I src benchmarks/si_units.mojo`
for the [timings](../benchmarks/si_units.mojo), resetting the
generator to seed 20261227 and using one word per row.

## Boost.Pool and Boost.Flyweight

Use [Pool at 740c807](https://github.com/boostorg/pool/tree/740c8076f9d02f0216e8f3dbb15d2fd80f67d7f4/include/boost/pool)
for `simple_segregated_storage.hpp`, `pool.hpp` and `object_pool.hpp`,
and [Flyweight at fcd6671](https://github.com/boostorg/flyweight/tree/fcd6671d978652a7debe9e2530021b047d50ae41/include/boost/flyweight)
for `flyweight.hpp`, `no_tracking.hpp` and `refcounted.hpp`. Use
`no_locking` in both factories. The [native API](block-pools.md)
adds explicit ownership, validity checks and manual reclamation.

The [comparison](f-series/review-wave29.md) used 97 active positions,
seed 20261227 and 32,768 deterministic replacements. Use ordered
allocation and release of 1–8 chunks of 16 bytes, fixed growth
of 64 slots, a matching object per occupied position and keys
from 53 integers. Release spare byte storage every 73 steps.
Compare the byte digest, slot and object counts, destruction,
live equality classes and retained and tracked distinct counts.
Boost sources and the external driver are separate from the
package and test dependencies.

## Boost.Signals2

Use [Signals2 at e9fc828](https://github.com/boostorg/signals2/tree/e9fc828dd873cc1939a976ad39a585fa57f6c0ff/include/boost/signals2)
with `signal.hpp`, `connection.hpp`, `shared_connection_block.hpp`
and `optional_last_value.hpp`. Use grouped extended slots and
`dummy_mutex` for the [single-threaded contract](event-signal.md).
The [external trace](f-series/review-wave30.md) starts from
41 connections, seed 20261227 and seven groups. Across 32,768
steps replace, disable, block or unblock one slot, including
callbacks which disconnect themselves. Include front and back
insertion, scoped registration every 107 steps and disconnection
of all slots every 211. Record the ordered result digest, final
value, live count and per-slot delivery eligibility. Finish with
a registration followed by nested emission during a callback.
The Boost driver is separate from the package.

## Boost.Filesystem lexical paths

Use [Filesystem at 3caed88](https://github.com/boostorg/filesystem/tree/3caed883713842f40299884e2940b61ee4f7b393)
under the Boost Software License with `include/boost/filesystem/path.hpp`
and `src/path.cpp`. Compile the separate C++20 driver with
`BOOST_FILESYSTEM_VERSION=4` and keep the POSIX spelling. Compare
[lexical paths](posix-path.md) without file operations. Record
absolute status, parent, filename, stem, extension, ordered
components, join, both replacement operations, normalization,
relative and proximate routes. An absent relative result maps to
an empty path in Boost.

The [panel](f-series/review-wave31.md) starts at seed 20261227.
Generate two paths for each of 65,536 rows. Pick 0 to 10 fields
from dot, parent, ordinary names, repeated dots, hidden files,
multi-dot names and UTF-8 letters. Include zero, one or three
leading slashes, one to three internal separators and an optional
trailing slash. Check first-pass normalization separately before
comparing the stable result. Keep the driver in ignored sources.

## Boost.Parser recognition

Use [Parser at b0d9537](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/parser.hpp)
under the Boost Software License. Compare `prefix_parse` and `parse`
without skipping or synthesizing attributes. Use `omit` for
attribute-bearing rules. Supply `char_` sets as explicit
`std::string_view` ranges so the C string terminator stays outside
the class. Check success, end offsets on success and full matches.
Record iterator movement on failure separately.

For i from 0 through 65,535, append its low-first base-six digits
to `_`, mapping 0 through 5 to `ab0.x7`. Use one digit for zero.
Append `ab1ab3` at multiples of 13 and overwrite byte 1 with NUL
at multiples of 17. Start at 1 except at multiples of 3, where
the start is i mod (length + 1). Let L be literal `ab`, D an ASCII
digit and C the set `ab`. Compare L, D, C, LD, LD or `a`, `a` or L,
two to five C-or-D, one or more LD and zero or more C followed by
`b`. The [review](f-series/review-wave32.md) gives the measured
iterator difference. Keep the adapters outside the package.

## Boost.Parser range operations

Use [the four view headers](../prompts/f-extensions.md#wave-33--scanning-and-rewriting)
from the same Parser revision. For [these checks](f-series/review-wave33.md)
use the parser `+char_('0','9')` and no skipper. Preserve embedded
zero bytes in `std::string_view`. Serialize `search` on an offset
suffix, all `search_all` and `split` offsets, then the full bytes
from `replace` with `ab!` and `transform_replace` with the decimal
length of each matched run. Ranges are relative to the original
input. Convert a miss to `None` on this nonempty grammar.

For rows i from 0 to 32,767 set n = i mod 65. For n bytes update
state s starting from 20261227 by 6364136223846793005s +
1442695040888963407 modulo 2⁶⁴. Use the high 32 bits mod 10
to index `a3b45.6;7` followed by NUL. At multiples of 13 set
all bytes to `1`, then at multiples of 17 set all to `X`. At
multiples of 7 set every 19th position starting at zero to NUL.
The first search starts at 7i mod (n+1). All other operations
start at zero. Keep the comparison adapters in ignored sources.

## Boost.Format and Boost.IO

Use [Format at 6607510](https://github.com/boostorg/format/blob/66075102416bc5d0f8e0bd151a19013dadbf94ce/include/boost/format.hpp)
with `format/format_class.hpp` and `format/parsing.hpp`. Use
[IO at 5c73807](https://github.com/boostorg/io/blob/5c738076aa9aafc7392b2004c6b6f268b076a9f0/include/boost/io/quoted.hpp)
with `io/ostream_joiner.hpp`. Both use the
[Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Keep the C++ driver in ignored sources. See the
[review](f-series/review-wave34.md) for settings and results.

For i from 0 to 16,383, start s at 20261227 and update once per row
by 6364136223846793005s + 1442695040888963407 modulo 2⁶⁴. Interpret
s as signed for n, overriding rows 0, 1 and 2 with signed minimum,
maximum and zero. Build text from i mod 13 symbols indexed by
(i+7j) mod 10 in the sequence empty, `abc`, apostrophe, backslash,
exclamation point, `é`, `a` followed by NUL and `b`, double quote,
vertical bar and `λ`. Compare the complete expansion of
`%2%:%1%/%%/%2%` with n and text.

Compare signed decimal n at width i mod 27 and hexadecimal s at
width i mod 21. Bits 0 to 3 of i select positive sign, decimal
zero padding, hexadecimal zero padding and uppercase. Compare
`boost::io::quoted` in both directions. Bits 0 and 1 choose
apostrophe over double quote and exclamation over backslash.
Finally join n shifted arithmetically right by positions from zero
through (i mod 7)−1 using `make_ostream_joiner` and `::`. Keep
malformed-field policy, arbitrary radices and UTF-8 marker rejection
in native tests.

## Boost.Intrusive record lists

Use [list.hpp](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/list.hpp),
`list_hook.hpp`, `slist.hpp` and `slist_hook.hpp` under the
[Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Use two `list_member_hook` fields and a separate array with one
`slist_member_hook` each. Select `safe_link` and `cache_last<true>`
on the queue. Keep C++ adapters in ignored sources. See the
[review](f-series/review-wave35.md) for timings.

Start with 37 records per array, two empty lists per hook and an
empty queue. For 32,768 steps update s from 20261227 by
6364136223846793005s + 1442695040888963407 modulo 2⁶⁴.
Write r(k,m) for (s shifted right by k) mod m.

- Use hook r(63,2), group g = r(21,2) and action r(24,8).
  At 0–4 detach record r(8,37) if linked. At 1–2 prepend it to
  g and at 3–4 append it. At 5–6 move the first r(32,8) members
  of g, capped by its length, to the other group's back or
  front respectively. At 7 clear g when r(41,17) is zero.
- For the queue select record r(16,37) and action r(35,8).
  At 0–4 insert a detached record, at the front for 0 and
  back otherwise. At 5 erase after the head if possible. At
  6 remove the head if possible. For the remaining cases, including
  a missing victim, clear when r(48,17) is zero.
- Compare each list and queue size and full payload order after
  every step. Test invalid iterators and overlap policies natively.

## Boost.Pointer Container

Use [ptr_vector.hpp](https://github.com/boostorg/ptr_container/blob/43d147a4bd1c05a0e669698e2f6137e94eccfe32/include/boost/ptr_container/ptr_vector.hpp),
`ptr_sequence_adapter.hpp`, `clone_allocator.hpp` and `ptr_map.hpp`
at the same revision under the [Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
See the [review](f-series/review-wave36.md). Keep C++ adapters in
ignored sources.

Start two empty vectors and a sorted map. For each of 16,384 steps
update s from 20261227 by 6364136223846793005s + 1442695040888963407
modulo 2⁶⁴. Use r(k,m) for (s shifted right by k) mod m and v for
s shifted right by 33.

- Target the first vector if the high bit is set and the second
  otherwise. Let p = r(9, target length + 1). For r(20,7) equal
  to 0 or 1, insert v at p if the combined length is below 44.
  For 2 replace at p and for 3 release at p if present. For all
  remaining cases through 5, transfer from the other vector before
  p, using start r(26, source length + 1) and count
  r(40, source length + 1 − start). For 6 copy the target and
  increment the first value of the copy if present.
- Choose key r(12,31) − 15. For r(48,4) equal to zero release
  if present. For 1 replace if present. In the remaining cases
  insert v and record any duplicate.
- Compare returned values, both vector orders and every sorted
  key-value pair after each step. Check duplicate owner recovery,
  clone failure, invalid positions and lifetimes natively.

## Boost.Align buffers and offsets

Use [align.hpp](https://github.com/boostorg/align/blob/440281d63d1c0b7c7fde63ded67b4860b57d5756/include/boost/align/align.hpp),
`align_up.hpp`, `align_down.hpp`, `is_aligned.hpp` and
`aligned_alloc.hpp` at the same revision under the
[Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Keep the C++ driver in ignored sources. See the
[review](f-series/review-wave37.md).

Allocate 8,192 bytes and a 4,095-byte arena at alignment 4,096.
Check both addresses. For 65,536 steps from i = 0 update s from
20261227 by 6364136223846793005s + 1442695040888963407 modulo
2⁶⁴. Use r(k,m) for (s shifted right by k) mod m. Round
s shifted right by 14 in both directions at a = 2 raised to
r(0,13). Compare both results and padding.

Start a byte span at r(7,4096) with length r(18,4097) and request
count r(33,4097), overridden to zero every seventh row. Call
`boost::alignment::align` with alignment a and compare the offset
or failure. For the arena use r(60,16) below 3 to rewind to
r(28, used + 1). Otherwise request count mod 109 bytes with the
same alignment and advance over padding and content on success.
Compare returned offsets and the new used length after each step.

## Boost.Scope actions and resources

Use [scope_exit.hpp](https://github.com/boostorg/scope/blob/ff93702e3cd823caee81e74798e6cbe0929462d7/include/boost/scope/scope_exit.hpp),
`scope_success.hpp`, `scope_fail.hpp` and `unique_resource.hpp`
at the same revision under the [Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Keep C++ adapters in ignored sources. See the [review](f-series/review-wave38.md).

For 32,768 steps update s from 20261227 by
6364136223846793005s + 1442695040888963407 modulo 2⁶⁴.
Nest an exit action moved from another guard, a success action
and an inner failure action. Each appends digit 1, 2 or 3
respectively. Disable these with bits 0, 1 and 2. Bit 3 raises
inside, bit 4 returns early and bit 5 raises after the inner
block, in that priority order. Append 4 on catching an error.

Start a resource with ((s shifted right by 12) mod 9) − 1
and move it. Use −1 as the invalid value. For j from 0 to 4
let x be s shifted right by 20 + 8j. For x mod 4 equal to 0
reset to empty. At 1 release without cleanup, retaining the last
released value. Otherwise adopt ((x shifted right by 2) mod 10)
+ 10(j+1), using −1 when x shifted right by 3 is a multiple of
11. Compare event order, last release, final held value and all
cleanup calls including destruction.

## Boost.Heap: indexed priority queue

- Repository: https://github.com/boostorg/heap
- Exact Boost 1.85.0 module revision: `dc2f19f8815cbe0654df61bfc5f31ad8b06fc883`.
- Source: [`include/boost/heap/d_ary_heap.hpp`](https://github.com/boostorg/heap/blob/dc2f19f8815cbe0654df61bfc5f31ad8b06fc883/include/boost/heap/d_ary_heap.hpp),
  `include/boost/heap/detail/mutable_heap.hpp`, `detail/stable_heap.hpp`.
- All dependency headers: complete Boost 1.85.0 archive pinned above for
  Geometry, SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Extract under `sources/boost_1_85_0/`; no system Boost includes.
  `d_ary_heap.hpp` was byte-compared against the pinned module source.
- Boost Software License 1.0; preserve `LICENSE_1_0.txt` and header notices.

Use `boost::heap::d_ary_heap<Entry, arity<2>, mutable_<true>, compare<Later>>`,
where Entry holds integer id/priority and Later compares descending priority,
then descending ID, so Boost's top is the same deterministic minimum. Stability
by insertion order is not requested. The adapter maintains U optional handles:
insert saves push's handle, update uses `update(handle, entry)`, erase uses
`erase(handle)`, pop invalidates the top ID's handle, and clear resets all.
Never reuse stale handles. A copied Boost heap needs a rebuilt handle table;
native copy tests independently check Mojo copies. Boost's list-backed mutable
wrapper has different allocation behavior; this is semantic comparison only.
Invalid operations are tested natively, not passed to Boost's unchecked API.

Recreate ignored runners `sources/indexed-priority-queue/compare.cpp` and
`experiments/indexed-priority-queue/tests/boost_trace.mojo` from this protocol:

1. U=97, empty queue; UInt64 wrapping LCG state=20260930. At each of 6,000
   steps advance `state=state*6364136223846793005+1442695040888963407`.
2. Set `id=(state>>32)%97`, `priority=(state>>16)%31-15` (convert to signed
   before subtracting), and `op=state%6`.
3. op 0/1 inserts only if absent; op 2 changes only if present; op 3 removes
   only if present; op 4 pops only if nonempty; op 5 clears if step%101==0.
4. Emit step and size, followed by minimum ID/priority if nonempty, on one
   space-separated line. Then emit each present ID and its priority on a line,
   in ascending ID order. Compare full text, not only top or a checksum.
   The native producer also calls validate after each step.

```sh
mkdir -p profiling/indexed-priority-queue
c++ -std=c++17 -O2 -I sources/boost_1_85_0 \
  sources/indexed-priority-queue/compare.cpp \
  -o profiling/indexed-priority-queue/boost-compare
profiling/indexed-priority-queue/boost-compare > profiling/indexed-priority-queue/boost.out
pixi run mojo run -I src experiments/indexed-priority-queue/tests/boost_trace.mojo \
  > profiling/indexed-priority-queue/mojo.out
cmp profiling/indexed-priority-queue/boost.out profiling/indexed-priority-queue/mojo.out
```

The 6,000-step comparison passed on Linux x86-64 with Mojo 1.1.0 (`8189361e`)
and GCC 16.2.1 on 2026-09-30. No timing or memory-efficiency claim is made.
[API, invariants, allocation bounds and native validation](indexed-priority-queue.md).

## Boost.Geometry: record-preserving interval overlap

The interval-overlap tree's foundation is CLRS fourth edition §17.3. Its
[contract](interval-overlap-tree.md) records stdlib overlap, API, invariants,
complexities including the auxiliary ID index, and native model validation.

The inspected Mojo source is Modular tag `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, file
[`Mojo/stdlib/std/collections/interval.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/interval.mojo).
Inspection copies under `sources/mojo-stdlib/` retain Apache 2.0 with LLVM
Exceptions notices. No upstream source is copied into this implementation.
The [current metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) were read;
Mojo 1.1.0 (`8189361e`) remains the syntax authority.

Boost.ICL interval sets/maps combine overlapping coverage or split it into
segments; they do not directly model independent original records with IDs.
A direct Boost augmented red-black interval-tree counterpart was not identified.
Instead **Boost.Geometry R-tree** is a suitable semantic target by storing each
closed interval as a separate box paired with its unique ID. This does not claim
an equivalent data structure or asymptotic/performance behavior.

Use the exact Geometry revision and complete dependency distribution already
pinned in the spatial-query reference above:

- Boost superproject: `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf` (1.85.0).
- Geometry module: `f82eb32da79641697583a43be9988d7517d8553c`.
- Complete archive: https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2
- Archive SHA-256: `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
- All Boost dependency headers come from `sources/boost_1_85_0/`; no system
  Boost headers. Preserve Boost Software License 1.0 and `LICENSE_1_0.txt`.
- Relevant files: `boost/geometry/index/rtree.hpp`, `index/predicates.hpp`,
  `strategies/cartesian/disjoint_box_box.hpp`, and
  `algorithms/detail/intersects/interface.hpp`. The R-tree header was
  byte-compared with the pinned module source; C++ `-M` output verified includes.

Represent `[low,high]` as the Cartesian integer 2D box from `(low,0)` to
`(high,0)`. Instantiate `bgi::rtree<pair<Box,int>,bgi::quadratic<16>>` with
`bg::model::point<int,2,bg::cs::cartesian>` and `bg::model::box<Point>`.
`bgi::intersects(query_box)` uses closed box contact: disjointness requires a
strict gap along some axis. Zero-height and point boxes therefore preserve the
native closed semantics. IDs in each pair distinguish identical boxes; remove
the exact pair, never all equal geometries. The adapter explicitly verifies two
identical `[1,3]` records both match `[3,3]`, then erases only ID 0 and checks ID 1
survives. These adapter assertions run before the main comparison.

Reconstruct ignored C++ and Mojo runners from the following exact protocol:

1. Start empty, next ID zero, UInt64 state=20260930, and an insertion-ordered
   list of live records. For 4,000 steps advance wrapping state with multiplier
   6364136223846793005 and increment 1442695040888963407.
2. Set low=`Int((state>>32)%81)-40`, high=`low+Int((state>>24)%31)`,
   op=`(state>>16)%5`. If op<2 or live list empty, insert and append its new ID.
   Otherwise if op<4, remove live index `state%len(live)` from tree and list,
   preserving the order of other list entries. op=4 does no update.
3. If step%401==0, clear tree and live list, preserving next ID. This happens
   after the chosen update, including step zero.
4. Emit `step size` on one line. Query `[low,high]`, `[low,low]`, `[-50,80]`
   in that order. For each, sort hits by ID, emit count, then one line per hit
   with `id low high`. Compare all text bytes. There are 12,000 query bundles.
5. Independently check native find-any is present exactly when hits are nonempty
   and that its entire returned record belongs to those hits. Do not compare
   which witness the two data structures happen to choose.

```sh
mkdir -p profiling/interval-overlap-tree
c++ -std=c++17 -O2 -I sources/boost_1_85_0 \
  sources/interval-overlap-tree/compare.cpp \
  -o profiling/interval-overlap-tree/boost-compare
profiling/interval-overlap-tree/boost-compare > profiling/interval-overlap-tree/boost.out
pixi run mojo run -I src experiments/interval-overlap-tree/tests/boost_trace.mojo \
  > profiling/interval-overlap-tree/mojo.out
cmp profiling/interval-overlap-tree/boost.out profiling/interval-overlap-tree/mojo.out
```

All 4,000 steps/12,000 queries matched on Linux x86-64 with Mojo 1.1.0
(`8189361e`) and GCC 16.2.1 on 2026-09-30. This is semantic evidence for the
small integer configuration only; native tests cover generic ownership and
extreme endpoints. No speed claim or foreign runtime dependency is introduced.

The interval comparison produced 68,439 identical lines, SHA-256
`63bda9e5867d708aa7fbddcf83ddd39cc4b8fde507d1925ff55ade1841d4a8c6`.
ICL discovery inspected `boost/icl/interval_set.hpp` (joining) and
`boost/icl/interval_map.hpp` (splitting/combining) in the same pinned archive;
a filename search for interval-tree headers found no direct counterpart.
This is a bounded inventory check, not proof that every Boost component lacks
an adaptable interval representation.

## Boost.Intrusive: splay tree

- Repository: https://github.com/boostorg/intrusive
- Exact revision: `cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5`.
- Sources: [splaytree.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/splaytree.hpp),
  [splaytree_algorithms.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/splaytree_algorithms.hpp),
  `bstree_algorithms.hpp`, `bs_set_hook.hpp`.
- Dependencies: the exact Config, Move and Assert revisions in the BST table
  above, from their `sources/boost-*/include` directories. No system Boost
  headers are required. Preserve Boost Software License 1.0 and source notices.
- Native foundation/contract: [SplayTree](splay-tree.md). Mojo source inspection
  uses the Modular 1.1.0 revision and files recorded there, retaining Apache
  2.0 with LLVM Exceptions notices in ignored inspection copies.

Reconstruct `sources/splay-tree-comparison/trace.cpp` and
`experiments/splay-tree/tests/trace.mojo` using the exact five-step
[BST trace protocol](binary-search-tree.md#validation): seed `0x12345678`,
3,000 wrapping-LCG operations over keys 0–66, then five 67-operation ordered
insertion/removal phases. Substitute `boost::intrusive::splaytree<Node>` with
`bs_set_base_hook<>` for `bstree`, and `SplayTree[Int]` for BinarySearchTree.
The native membership call is `tree.contains(key)`. For Boost, call non-const
`find` before every operation, insert only unlinked nodes with `insert_unique`,
and erase a found iterator. Node storage is a stable array destroyed after the
tree. Emit Boolean result (0/1), size, extrema when nonempty, every ascending
key and -1 sentinel, each on a separate line, after each operation.

This matches unique-key ordering and operation results. Boost uses intrusive
ownership and can choose different root shapes, search/erase algorithms and
allocation behavior. Native extrema splay; Boost begin/rbegin inspection does
not. Therefore topology is deliberately not compared; native tests separately
verify our root movement and rotation contracts. No timing inference follows.

```sh
mkdir -p profiling/splay-tree
c++ -std=c++17 -O2 -Wall -Wextra -pedantic \
  -I sources/boost-intrusive/include -I sources/boost-config/include \
  -I sources/boost-move/include -I sources/boost-assert/include \
  sources/splay-tree-comparison/trace.cpp -o profiling/splay-tree/boost-trace
profiling/splay-tree/boost-trace > profiling/splay-tree/boost.out
pixi run mojo run -I src experiments/splay-tree/tests/trace.mojo \
  > profiling/splay-tree/mojo.out
cmp profiling/splay-tree/boost.out profiling/splay-tree/mojo.out
sha256sum profiling/splay-tree/boost.out profiling/splay-tree/mojo.out
```

All **3,335 operations / 123,159 output lines matched** on 2026-09-30 with
Mojo 1.1.0 (`8189361e`) and GCC 16.2.1, Linux x86-64. Both outputs have SHA-256
`1a4beb02b47cf5fc1b03a5752ce9a3f68d43ea96f1c5bfff6f69d12e170e7b9d`.
External sources/runners and raw outputs are ignored; clean native builds and
tests do not need them. No upstream code is copied into the shipped library.

## Boost.Intrusive: scapegoat tree

- Repository: https://github.com/boostorg/intrusive
- Exact revision: `cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5`.
- Sources: [sgtree.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/sgtree.hpp),
  [sgtree_algorithms.hpp](https://github.com/boostorg/intrusive/blob/cefbd8c0c0540dffd9c03299b96c88c7a6ab80b5/include/boost/intrusive/sgtree_algorithms.hpp),
  `bstree_algorithms.hpp`, `bs_set_hook.hpp`, `detail/math.hpp`, and the
  scapegoat section of `doc/intrusive.qbk`.
- Dependencies: exact Config, Move and Assert revisions in the BST table above.
  Include from `sources/boost-*/include`; dependency output was checked for
  system Boost paths and found none.
- License: Boost Software License 1.0; preserve license and header notices.
  No upstream implementation is copied into the shipped library.
- Native API, CLRS foundation, stdlib source pin and proof:
  [ScapegoatTree contract](scapegoat-tree.md).

Reconstruct `sources/scapegoat-tree-comparison/trace.cpp` and
`experiments/scapegoat-tree/tests/trace.mojo` using the exact five-step
[BST trace protocol](binary-search-tree.md#validation). Use
`boost::intrusive::sgtree<Node, boost::intrusive::floating_point<false>>`
with `bs_set_base_hook<>`, and native `ScapegoatTree[Int]`. The fixed Boost
configuration uses alpha=1/sqrt(2) and deletion below floor(3q/4), matching our
balance constants. Native height computation uses scalar UInt128 rather than
Boost's threshold table; native packing uses median reconstruction rather than
Boost's in-place rebalance. Native insertion checks depth against H(q), while
Boost checks H(n); exact rebuild timing and topology are not compared.

The trace starts empty with UInt64 state `0x12345678`. For 3,000 steps advance
wrapping state by `state*6364136223846793005+1442695040888963407`, with key
`(state>>32)%67` and op `(state>>16)%3` (insert, remove, contains). Then remove
0–66 ascending, insert ascending, remove descending, insert descending, remove
ascending. In Boost, find before insertion to avoid linking an already-linked
node, use `insert_unique`, and erase a found iterator. Node storage is a stable
array destroyed after the tree. After each step emit, each on its own line:
Boolean result as 0/1, size, minimum/maximum if nonempty, every ascending key,
and sentinel -1. Compare all output bytes. Native tests separately verify the
height invariant, threshold arithmetic, owned keys and copies.

```sh
mkdir -p profiling/scapegoat-tree
c++ -std=c++17 -O2 -Wall -Wextra -pedantic \
  -I sources/boost-intrusive/include -I sources/boost-config/include \
  -I sources/boost-move/include -I sources/boost-assert/include \
  sources/scapegoat-tree-comparison/trace.cpp -o profiling/scapegoat-tree/boost-trace
profiling/scapegoat-tree/boost-trace > profiling/scapegoat-tree/boost.out
pixi run mojo run -I src experiments/scapegoat-tree/tests/trace.mojo \
  > profiling/scapegoat-tree/mojo.out
cmp profiling/scapegoat-tree/boost.out profiling/scapegoat-tree/mojo.out
sha256sum profiling/scapegoat-tree/boost.out profiling/scapegoat-tree/mojo.out
```

All **3,335 operations / 123,159 output lines matched** on 2026-09-30 with
Mojo 1.1.0 (`8189361e`) and GCC 16.2.1, Linux x86-64. Both files have SHA-256
`1a4beb02b47cf5fc1b03a5752ce9a3f68d43ea96f1c5bfff6f69d12e170e7b9d`.
Boost's intrusive ownership and allocation differ from the owning Mojo arena;
this is semantic evidence, not a timing or memory comparison. Ignored sources,
runners and output are not required by clean-checkout native tests or builds.

## Boost.ICL: interval algebra

Native contracts, representation invariants, CLRS fourth-edition §2.3
sorted-merge foundation, complexity proofs and validation are documented in
[interval-algebra.md](interval-algebra.md).

### Stdlib overlap

Inspected Modular tag `mojo/v1.1.0`, exact revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, file
[`Mojo/stdlib/std/collections/interval.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/interval.mojo).
It provides half-open single-interval operations and an interval tree; neither
implements joining coverage sets or identity-absorbing piecewise-value maps.
`collections/list.mojo` supplies owning storage. Inspection files and upstream
Apache 2.0 with LLVM Exceptions notices remain under `sources/mojo-stdlib/`.
Compiler 1.1.0 (`8189361e`) validates syntax; the current metaprogramming manual
and conceptual article linked above informed compile-time policy design.

### Exact Boost sources

- Repository: https://github.com/boostorg/icl
- Module revision: **`2741c3a1b7b79f7326360c26c3e1588b385c9e53`**
  (`boost-1.85.0` tag).
- Primary files: [interval_set.hpp](https://github.com/boostorg/icl/blob/2741c3a1b7b79f7326360c26c3e1588b385c9e53/include/boost/icl/interval_set.hpp),
  [interval_map.hpp](https://github.com/boostorg/icl/blob/2741c3a1b7b79f7326360c26c3e1588b385c9e53/include/boost/icl/interval_map.hpp),
  `interval_base_set.hpp`, `interval_base_map.hpp`, `concept/interval_set.hpp`,
  `concept/interval_map.hpp`, `detail/interval_set_algo.hpp`,
  `detail/interval_map_algo.hpp`, `functors.hpp`, and `interval.hpp`.
- Complete dependency distribution: Boost **1.85.0**, superproject
  `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`;
  https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 **`7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`**.
- License: Boost Software License 1.0; retain `LICENSE_1_0.txt` and notices.
  Extract under ignored `sources/boost_1_85_0/` using the archive procedure above.
  No upstream implementation text is copied into the native modules.

The set/map headers were byte-compared against the exact module revision.
The archive checksum and all **559 Boost dependency headers** in the compiler
manifest were verified; no system Boost headers were used.

### Matched semantics and protocol

Use `boost::icl::interval_set<int>` and
`boost::icl::interval_map<int,int>` with default `partial_absorber`,
`inplace_plus`, ordering and allocation policies. Every interval is constructed
with `boost::icl::interval<int>::right_open(low,high)`. Empty intervals do
nothing. Adjacent set ranges join; adjacent equal-valued map segments join;
zero map values are absorbed. `iterative_size()` is segment count, whereas
Boost `size()` can mean cardinality and must not replace it in this protocol.

Native add/remove correspond to Boost set add/subtract. Map add/assign/erase
correspond to Boost add/set/erase(interval). Map clipping uses `&= interval`,
and whole-map combination uses `+= other`. Compare canonical segments, not
original inserted records. Generic/noncommutative policies, owned types,
invalid reversed ranges and endpoint extremes are verified natively; they are
outside this integer Boost trace. Tree topology, iterators and allocation
behavior do not match the native flat representation and are not compared.

Recreate ignored runners `sources/interval-algebra/compare.cpp` and
`experiments/interval-algebra/tests/boost_trace.mojo` as follows:

1. Start with empty sets left/right and maps a/b. UInt64 wrapping state starts
   at 20261001. For steps 0..1999 advance
   `state = state*6364136223846793005+1442695040888963407`.
2. `low=Int((state>>32)%41)-20`, `high=Int((state>>16)%41)-20`; swap if reversed.
   `value=Int((state>>24)%9)-4`, `op=state%3`. Select left/a when
   `(state>>8)%2==0`, otherwise right/b.
3. op 0: set.add(range), map.add(range,value). op 1: set.remove(range),
   map.erase(range). op 2: set.add(range), map.assign(range,value).
   After that operation, if step%97==0, clear left and a only.
4. Emit step. Then emit the sets left, right, union, intersection,
   left-minus-right, symmetric difference. For each emit segment count followed
   by low,high for each canonical segment in ascending order.
5. Emit maps a, b, a.combined(b), a.clipped(low,high). For each emit segment count
   followed by low,high,value for every canonical segment in ascending order.
6. For each integer point -21..21, emit left.contains(point) as 0/1, then a.get(point)
   (Boost `a(point)`, identity zero when absent). Each emitted integer is on its
   own decimal line, including the final newline; no headings or blank lines.
   Compare the complete byte streams.

```sh
mkdir -p profiling/interval-algebra
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/interval-algebra/boost.d sources/interval-algebra/compare.cpp \
  -o profiling/interval-algebra/compare
profiling/interval-algebra/compare > profiling/interval-algebra/boost.out
pixi run mojo run -I src experiments/interval-algebra/tests/boost_trace.mojo \
  > profiling/interval-algebra/mojo.out
cmp profiling/interval-algebra/boost.out profiling/interval-algebra/mojo.out
sha256sum profiling/interval-algebra/boost.out profiling/interval-algebra/mojo.out
```

On 2026-09-30, **2,000 update steps / 371,735 output lines matched** with
Mojo 1.1.0 (`8189361e`) and GCC 16.2.1 (20260810), Linux x86-64. Both outputs
have SHA-256 `08a6fed548cfbe9341292fc09ea766a0e01549107295e3a76ea30f858e0b2519`.
This is semantic evidence only; no speed or memory-efficiency claim is made.
Native tests and builds require none of the ignored comparison artifacts.

## Boost.Heap: five value-heap variants

The [native heap contract](heaps.md) records scope, CLRS third-edition Chapters
6 and 19, invariants, stdlib overlap, ownership, and worst/amortized bounds.
The current [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) were read;
Mojo **1.1.0 (`8189361e`)** determines syntax and specialization behavior.

Inspected stdlib source is Modular tag `mojo/v1.1.0`, exact revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce` in
https://github.com/modular/modular. Relevant files under `Mojo/stdlib/std/`:
`collections/binary_heap.mojo`, `collections/list.mojo`,
`collections/optional.mojo`, and `collections/__init__.mojo`.
Sources remain under ignored `sources/mojo-stdlib/`, with Apache 2.0 with LLVM
Exceptions notices and LICENSE. The installed distribution contains compiled
stdlib; compiler-run tests verify APIs against that distribution.

External reference configuration:

- Repository: https://github.com/boostorg/heap
- Boost 1.85.0 module revision: **`dc2f19f8815cbe0654df61bfc5f31ad8b06fc883`**.
- Files under `include/boost/heap/`:
  [`d_ary_heap.hpp`](https://github.com/boostorg/heap/blob/dc2f19f8815cbe0654df61bfc5f31ad8b06fc883/include/boost/heap/d_ary_heap.hpp),
  `binomial_heap.hpp`, `fibonacci_heap.hpp`, `pairing_heap.hpp`, `skew_heap.hpp`,
  and supporting `detail/heap_node.hpp`, `detail/stable_heap.hpp`.
- Complete dependency distribution:
  https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 **`7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`**.
  Recreate `sources/boost_1_85_0/` using the archive procedure above. All five
  heap headers were byte-compared with the exact module revision. All Boost
  headers in compiler dependency output were byte-compared with the verified
  archive; no system Boost headers are permitted.
- License: Boost Software License 1.0; retain `LICENSE_1_0.txt` and notices.
  No implementation text was copied into the native library.

Use Boost `d_ary_heap<int,arity<D>,compare<C>>`, `binomial_heap<int,compare<C>>`,
`fibonacci_heap<int,compare<C>>`, `pairing_heap<int,compare<C>>`, and
`skew_heap<int,compare<C>>`, default allocators, unstable ties and no mutable
handles. C is `std::greater<int>` for native default min-order and
`std::less<int>` for native `less(a,b)=b<a`. All values fit signed C++ int.
Boost's comparator convention is opposite to the native `less` priority test.
Boost d-ary lacks native meld: emulate the value contract by repeatedly moving
top values from donor into receiver. The four node variants use Boost merge.
This is semantic adaptation, not an assertion of equivalent complexity.

Native Fibonacci omits the addressable operations; native pairing uses two
passes whereas this Boost release recursively pairs successive lists. Native
arenas remap donor indices; Boost links individually allocated nodes. These
are material layout/algorithm/API differences and preclude interpreting this
comparison as a memory or timing result.

Reconstruct ignored `sources/heaps/compare.cpp` and
`experiments/heaps/tests/boost_trace.mojo` from this exact protocol:

1. Run seven fresh configurations in order: d-ary arities 2, 3, 8, then
   binomial, Fibonacci, pairing, skew. Run all seven min-order, then max-order.
2. Each configuration starts with empty heap and unsigned 64-bit state
   20260930. For steps 0..1499 advance with wrapping arithmetic:
   `s=s*6364136223846793005+1442695040888963407`.
   Let index=`(s>>32)%101`, value=`Int(index)-50`, op=`(s>>16)%8`.
3. op<4: push value. op=4 and nonempty: emit top as one decimal line and pop.
   op=5: create a fresh donor, push `((index+i)%101)-50` for i=0..8 (signed
   subtraction), then pop three values. Merge donor into receiver; emit donor
   size (zero) as one line. Check donor reuse by pushing/popping one value.
   Native reuse value is -50; Boost reuse value is 123; neither is emitted or
   enters receiver. op=6: clear only when step%13==0. op=7: merge an empty heap;
   Boost d-ary does nothing, matching an empty emulated donor.
4. Emit `step size` on one space-separated line. Independently copy the heap,
   then repeatedly emit copy's top and pop until empty. Emit -999 on one line.
   Every line, including the final one, has a newline. Native producer validates
   structure after each mutation bundle and the reused donor. Never call empty
   Boost pop/top; native tests separately cover checked empty errors.
5. Compare every output byte. Each snapshot includes all duplicate values,
   so top/size agreement alone cannot hide lost internal entries.

```sh
mkdir -p profiling/heaps
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/heaps/boost.d sources/heaps/compare.cpp \
  -o profiling/heaps/boost-compare
profiling/heaps/boost-compare > profiling/heaps/boost.out
pixi run mojo run -I src experiments/heaps/tests/boost_trace.mojo \
  > profiling/heaps/mojo.out
cmp profiling/heaps/boost.out profiling/heaps/mojo.out
sha256sum profiling/heaps/boost.out profiling/heaps/mojo.out
```

On 2026-09-30, Linux x86-64, Mojo 1.1.0 (`8189361e`) and GCC 16.2.1
(20260810), **21,000 steps / 1,972,964 output lines matched**. Both SHA-256:
`e4cef99d775a04a9a2430550d69389f19e6a8543bbbab4a8566075cf22bfbd82`.
GCC emitted warnings in unmodified Boost headers (empty assert expansions and
unused parameters). The native suite needs none of the ignored source or
comparison directories. No speed or allocation-efficiency claim is made.

## Queue adapters and range queries

### Pinned stdlib inspection

Compiler remains Mojo **1.1.0 (`8189361e`)**. Its installed distribution provides
compiled `lib/mojo/std.mojoc`; matching source is Modular tag `mojo/v1.1.0`,
revision **`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`**:

- [binary_heap.mojo](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/binary_heap.mojo): ordinary List-backed binary max-heap, no comparator parameter.
- [deque.mojo](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/deque.mojo): power-of-two circular storage, bounded eviction, optional shrink.
- `Mojo/stdlib/std/collections/list.mojo`, `optional.mojo`, `__init__.mojo`:
  owning buffers, copy/capacity behavior, pending tags, and collection inventory.

Inspection copies in `sources/mojo-stdlib/` retain upstream notices and LICENSE
(Apache 2.0 with LLVM Exceptions). The native queue adapters import stdlib
engines rather than copying them. Compile-time policy design follows the
[current manual](https://mojolang.org/docs/manual/metaprogramming/) and
[conceptual article](https://www.modular.com/blog/metaprogramming), with syntax
validated against the exact pinned compiler.

### Boost comparison sources

Use the complete Boost **1.85.0** distribution already pinned above:
https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
SHA-256 **`7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`**.
Its superproject revision is `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`.
Repositories: https://github.com/boostorg/heap and
https://github.com/boostorg/circular_buffer. This full-distribution pin includes
all transitive dependencies; use no system Boost headers. Retain
`LICENSE_1_0.txt` and notices (Boost Software License 1.0).

Relevant files: `boost/heap/d_ary_heap.hpp`, `boost/heap/detail/stable_heap.hpp`,
`boost/circular_buffer.hpp`, `boost/circular_buffer/base.hpp`, and
`boost/circular_buffer/details.hpp`. Heap module revision is additionally pinned
in the indexed-priority-queue section. The archive checksum and every Boost
header in the compiler dependency manifest were verified byte-for-byte.

Use `boost::heap::d_ary_heap<int,arity<2>,compare<greater<int>>>` for min order
and `compare<less<int>>` for max order, default nonmutable/nonstable settings.
For the FIFO use `boost::circular_buffer<int>(capacity)` with an explicit
`!full()` guard before push_back, and pop_front. Unguarded Boost push overwrites
on full and therefore does **not** match our rejecting queue. Rejected pushes
and empty-operation errors are covered independently by native tests.
Allocation/copy layout is not compared.

No suitable lazy range-aggregate segment tree or idempotent sparse-table
counterpart was identified. A filename inventory of the pinned Boost public
headers found no segment-tree or sparse-table implementation; this is a bounded
inventory check, not proof of absence throughout Boost. Their external
comparisons remain deferred; independent native scan models verify semantics.

### Reproduce queue comparisons

Recreate `sources/queue-adapters/compare.cpp` and
`experiments/queue-adapters/tests/boost_trace.mojo` from this exact protocol:

1. Each run starts empty with unsigned wrapping 64-bit state 123. At each step
   0..999, advance `state = state*6364136223846793005+1442695040888963407`.
2. First run a min heap, then a max heap. If step%101==0, clear. Otherwise,
   if state%3!=0 or heap is empty, insert `Int((state>>32)%31)-15`.
   Otherwise remove the top. Emit size followed by every value obtained by
   draining an independent copy in priority order.
3. Then run fresh FIFOs at capacities 0,1,3,8 in that order, resetting the seed
   for each. If step%101==0, clear. Otherwise, if state%3!=0, append step only
   when not full. Otherwise pop front only when nonempty. Emit size followed
   by all live values oldest-first, using a drained native copy or Boost iteration.
4. Every emitted integer occupies its own decimal line, including a final
   newline; concatenate all six runs without headings. Compare full bytes.

```sh
mkdir -p profiling/queue-adapters
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/queue-adapters/boost.d sources/queue-adapters/compare.cpp \
  -o profiling/queue-adapters/compare
profiling/queue-adapters/compare > profiling/queue-adapters/boost.out
pixi run mojo run -I src experiments/queue-adapters/tests/boost_trace.mojo \
  > profiling/queue-adapters/mojo.out
cmp profiling/queue-adapters/boost.out profiling/queue-adapters/mojo.out
```

On 2026-09-30 all **6,000 steps / 48,614 output lines matched** with Mojo
1.1.0 (`8189361e`) and GCC 16.2.1, Linux x86-64. SHA-256 of both outputs:
`0d70e7b0e19d5e356d31a693a692d922f152ee2f3a531a4fa8be6f38d65ce318`.
This is semantic validation, with no performance claim. Native tests require
none of the ignored comparison sources or artifacts.

## Dynamic R-tree

The [native R-tree contract](r-tree.md) derives occupancy reasoning from CLRS
fourth edition Chapter 18 and spatial splitting/condensation from the following
Boost design inspection. No upstream implementation text was copied.

- Repository: https://github.com/boostorg/geometry
- Exact module revision: `f82eb32da79641697583a43be9988d7517d8553c` (Boost 1.85.0).
- Superproject: `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`.
- Relevant sources under `include/boost/geometry/index/`:
  [`rtree.hpp`](https://github.com/boostorg/geometry/blob/f82eb32da79641697583a43be9988d7517d8553c/include/boost/geometry/index/rtree.hpp),
  `parameters.hpp`, `predicates.hpp`,
  `detail/rtree/quadratic/redistribute_elements.hpp`,
  `detail/rtree/visitors/insert.hpp`, `detail/rtree/visitors/remove.hpp`.
- Full dependency distribution: https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2
  with SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Use the extraction procedure above, retaining `LICENSE_1_0.txt` and notices
  (Boost Software License 1.0). All Boost headers must come from this archive.
- Stdlib inspection: Modular `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`,
  `Mojo/stdlib/std/collections/__init__.mojo`, `list.mojo`, and `optional.mojo`.
  Source copies in `sources/mojo-stdlib/` preserve Apache 2.0 with LLVM Exceptions.
  `Array`, `List`, and `Optional` supply native ownership; no R-tree export was
  found in the inspected collection inventory.
- The [current metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
  and [conceptual article](https://www.modular.com/blog/metaprogramming) informed
  dimension/capacity/type parameters; Mojo 1.1.0 is the syntax authority.

Reconstruct the ignored comparison adapters at `sources/r-tree/compare.cpp`
and `experiments/r-tree/tests/boost_trace.mojo` using this complete protocol:

1. Run capacity M=4, then M=16. For each run start an empty `RTree[Int,2,M]`
   and `bgi::rtree<pair<Box,int>,bgi::quadratic<M,M/2>>` respectively; Boost Box
   uses Cartesian double points. Reset UInt64 state=20260930 and next ID=0.
   Keep a live insertion-ordered list and an ID-to-payload table for Boost.
2. For steps 0..3999, advance wrapping state with multiplier
   6364136223846793005 and increment 1442695040888963407. Set
   x=`Int((state>>32)%81)-40`, y=`Int((state>>24)%71)-35`,
   w=`(state>>8)%9`, h=`state%7`. Current box is `[x,x+w] × [y,y+h]`.
3. If step<400, or `(state>>16)%5<3`, or live list is empty: insert current box
   with payload=step, issue next ID, append to live list. Otherwise remove
   live index `state%len(live)` by ID in Mojo, by exact `(box,ID)` pair in Boost,
   then erase that live entry preserving the order of others. Require Boost's
   removal count to be one. Identical geometries remain separate by ID.
4. After mutation, if `step%503==502`, clear tree and live list, preserving
   next ID and payload table. Emit `step size` as space-separated integers.
5. Query, in order, the current box, point box `(x,y)`, and
   `[-100,100] × [-100,100]`. Use native query / Boost `bgi::intersects`.
   Sort each result by ID; emit count on its own line, then one line per hit:
   `id payload low_x low_y high_x high_y`. Coordinates are small exact integers
   in binary64 and are printed as integers. Each line ends in a newline.
6. Concatenate the two capacity runs without headers; compare every byte.
   Topology, traversal order, volume rounding, and retained memory need not match.

```sh
mkdir -p profiling/r-tree
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/r-tree/boost.d sources/r-tree/compare.cpp \
  -o profiling/r-tree/boost-compare
profiling/r-tree/boost-compare > profiling/r-tree/boost.out
pixi run mojo run -I src experiments/r-tree/tests/boost_trace.mojo \
  > profiling/r-tree/mojo.out
cmp profiling/r-tree/boost.out profiling/r-tree/mojo.out
sha256sum profiling/r-tree/boost.out profiling/r-tree/mojo.out
```

On 2026-09-30, all **8,000 steps / 24,000 queries / 648,042 lines matched**
using Mojo **1.1.0 (8189361e)** and GCC 16.2.1 on Linux x86-64. Both outputs:
`8113be7b4bd6794505c2a9d6ab1069340ad2b20b32f7790ad06191dac11a35eb`.
The source archive checksum was verified; all 1,787 Boost dependency headers
were byte-compared against the archive, with no system Boost includes.
Small-coordinate semantic evidence does not imply matching extreme-coordinate
heuristics or performance. Native tests cover
extremes separately. No benchmark or speed claim is made.

## AVL tree

The [AVL contract](avl-tree.md) uses CLRS fourth edition Chapters 12–13 for
BST search/deletion and rotations. Boost is the sole external implementation
design/comparison target. No Boost implementation text is copied into Mojo.

- Repository: https://github.com/boostorg/intrusive
- Boost 1.85.0 module revision: **`07ba0e376177409c396c109807c13b7181a98ebe`**.
- Relevant files under `include/boost/intrusive/`:
  [`avl_set.hpp`](https://github.com/boostorg/intrusive/blob/07ba0e376177409c396c109807c13b7181a98ebe/include/boost/intrusive/avl_set.hpp),
  `avltree.hpp`, `avltree_algorithms.hpp`, `avl_set_hook.hpp`,
  `detail/avltree_node.hpp`, and `bstree_algorithms.hpp`.
- Full dependency distribution: https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Superproject revision `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`.
  Extract as documented above under `sources/boost_1_85_0/`, preserve
  `LICENSE_1_0.txt` and notices (Boost Software License 1.0), and use no system
  Boost headers. The algorithm header was byte-compared to the module revision;
  all 80 Boost headers in the comparison dependency manifest were checked
  against the checksum-verified complete release archive.
- Stdlib: Modular `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, files
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/interval.mojo`,
  and `memory/owned_pointer.mojo`. Inspection copies retain Apache 2.0 with
  LLVM Exceptions notices. There is no AVL export in the inspected collection
  inventory; the interval tree has a different API and endpoint trait.
- The [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
  and [conceptual article](https://www.modular.com/blog/metaprogramming) inform
  trait/type parameters. Mojo **1.1.0 (8189361e)** remains the syntax authority.

Use `boost::intrusive::avl_set<Node>` with `avl_set_base_hook<>`, default safe
link mode and constant-time size. Node contains signed integer key and payload;
`operator<` compares **only key**. Each successful insert owns one separately
allocated node in the C++ adapter; duplicates destroy the unused candidate.
Erase and clear use disposers to unlink before deletion. Native uses a comparable
record `(priority, label)` whose label is the decimal payload String, and whose
ordering compares only priority. Equality may include the payload, but neither
set uses equality for membership. Intrusive ownership, node layout, height vs
balance metadata, iteration, and allocation behavior are not compared.

Reconstruct ignored `sources/avl-tree/compare.cpp` and
`experiments/avl-tree/tests/boost_trace.mojo` with this exact protocol:

1. Start empty, UInt64 state=20260930. At steps 0..7999 advance wrapping state
   `state=state*6364136223846793005+1442695040888963407`.
   Set key=`Int((state>>32)%257)-128`, op=`(state>>16)%5`, result=False.
2. op<2: insert `(key,step)` and set result to whether new. Existing equivalent
   keys preserve their original payload. op=2: remove key, set result to
   whether removed. op=3: set result to key membership. op=4: clear only if
   `step%101==0`; leave result=False.
3. Emit `step int(result) size`. Query lower_bound(key), then upper_bound(key).
   For each, emit 0/1 presence on a line, then `key payload` on a line if present.
   Emit all live `key payload` pairs in ascending key order, then a line -999.
   Use single spaces and decimal integers with a final newline on every line.
   The Mojo label String prints the same decimal payload. Compare every byte.
4. The native producer also runs the independent structural audit after each
   mutation. Native tests separately cover empty exceptions, copy/move,
   ownership, descending order, extrema, and integer limits.

```sh
mkdir -p profiling/avl-tree
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/avl-tree/boost.d sources/avl-tree/compare.cpp \
  -o profiling/avl-tree/boost-compare
profiling/avl-tree/boost-compare > profiling/avl-tree/boost.out
pixi run mojo run -I src -I tests experiments/avl-tree/tests/boost_trace.mojo \
  > profiling/avl-tree/mojo.out
cmp profiling/avl-tree/boost.out profiling/avl-tree/mojo.out
sha256sum profiling/avl-tree/boost.out profiling/avl-tree/mojo.out
```

On 2026-09-30, all **8,000 operations / 16,000 bounds / 659,981 lines matched**
with Mojo 1.1.0 (`8189361e`) and GCC 16.2.1 (20260810), Linux x86-64.
Both outputs: `a95db936753b06af6ecae2a200c16109a3e87f041cbc351c12ae4f442ea76be6`.
No timings or comparative performance claims are made.

Reproduce the additional local memory check (Valgrind is optional tooling,
not a dependency of native tests):

```sh
mkdir -p build profiling/avl-tree
pixi run mojo build -I src tests/test_avl_tree.mojo -o build/test-avl-tree
valgrind --error-exitcode=99 --leak-check=full --show-leak-kinds=definite \
  --errors-for-leak-kinds=definite --log-file=profiling/avl-tree/valgrind.log \
  build/test-avl-tree > profiling/avl-tree/valgrind-tests.out
```

## Treap

Native contract and proof: [treap.md](treap.md). No upstream implementation text
was copied into the Mojo library. Boost is the sole external implementation
comparison target.

- Repository: https://github.com/boostorg/intrusive
- Exact Boost 1.85.0 module revision:
  **`07ba0e376177409c396c109807c13b7181a98ebe`**.
- Relevant files under `include/boost/intrusive/`:
  [`treap_set.hpp`](https://github.com/boostorg/intrusive/blob/07ba0e376177409c396c109807c13b7181a98ebe/include/boost/intrusive/treap_set.hpp),
  `treap.hpp`, `treap_algorithms.hpp`, `bs_set_hook.hpp`, `bstree_algorithms.hpp`.
  Inspected insertion rotations, priority comparator and rotate-to-leaf erasure.
- Complete dependency distribution:
  https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Superproject revision `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`.
  Recreate `sources/boost_1_85_0/` using the archive procedure above. Preserve
  `LICENSE_1_0.txt` and notices (Boost Software License 1.0). Use no system Boost.
- Stdlib source repository: https://github.com/modular/modular,
  `mojo/v1.1.0` revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`.
  Relevant files: `Mojo/stdlib/std/collections/__init__.mojo`, `list.mojo`.
  Local inspection copies in `sources/mojo-stdlib/` retain the Apache 2.0 with
  LLVM Exceptions license and notices. List owns native storage; no treap is
  exported by the inspected collections inventory.

Use `boost::intrusive::treap_set<Node>` with default `bs_set_base_hook<>`, safe
links and constant-time size. Node contains signed integer key/payload and
uint64 priority. `operator<` compares only key. ADL `priority_order(a,b)` compares
priority first, then key, both ascending. Own each node separately in the adapter;
erase/clear unlink and delete via disposers. Native Record compares only its
integer key and owns a decimal String payload. Boost's intrusive lifetime and
allocation layout differ from native dense ownership and are not compared.

Reconstruct ignored `sources/treap/compare.cpp` and
`experiments/treap/tests/boost_trace.mojo` from this exact protocol:

1. Run three fresh configurations: default priority with seed 0, default with
   seed UInt64.MAX, constant-zero priority with seed 0. Use the fully specified
   stream and mixer in [treap.md](treap.md). Increment the stream only when a key
   is actually inserted. Clear preserves the stream. Boost generates priorities
   in the adapter after checking for an existing key.
2. Each configuration starts empty with independent UInt64 operation state
   20260930. At steps 0..3999 advance with wrapping arithmetic:
   `state=state*6364136223846793005+1442695040888963407`.
   Let key=`Int((state>>32)%257)-128`, op=`(state>>16)%5`, result=False.
3. op<2: insert key with payload=step, preserving existing equivalent payload;
   result is whether newly inserted. op=2: remove key; result is whether present.
   op=3: result is membership. op=4: clear only when `step%101==0`.
4. Emit `step int(result) size` on one line. Then emit every live record sorted
   by key as `key payload priority`, one per line, then -999 on its own line.
   Use decimal numbers, single spaces, a final newline on every line, and no
   headings between configurations. Compare every output byte. The native
   producer additionally runs the structural auditor after each operation.

```sh
mkdir -p profiling/treap
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/treap/boost.d sources/treap/compare.cpp \
  -o profiling/treap/boost-compare
profiling/treap/boost-compare > profiling/treap/boost.out
pixi run mojo run -I src -I tests experiments/treap/tests/boost_trace.mojo \
  > profiling/treap/mojo.out
cmp profiling/treap/boost.out profiling/treap/mojo.out
sha256sum profiling/treap/boost.out profiling/treap/mojo.out
```

On 2026-09-30, all **12,000 operations / 988,443 output lines matched**, including
assigned priorities and retained duplicate payloads. Both outputs have SHA-256
`a515afcf6ecabbfc7602c53f2dc0223acf94c350068f52fbf200e543b1e83be7`.
Toolchain: Mojo 1.1.0 (`8189361e`), GCC 16.2.1, Linux x86-64. The full archive
checksum and all 78 Boost dependency headers were verified against the release
archive. The three treap headers also match the exact module revision.
This establishes semantic agreement for this trace, not a timing or memory claim.
Native tests and builds require none of these ignored directories.

## Boost.Graph: weighted algorithms

Foundation: CLRS, *Introduction to Algorithms*, **fourth edition §§21.1–21.2,
22.3**, with disjoint-set forests from §19.3. See the
[native contract](weighted-graph-algorithms.md) for proofs, arithmetic behavior,
complexity, ownership and native validation. No upstream code was copied.

- Repository: https://github.com/boostorg/graph
- Boost **1.85.0**, exact graph module revision
  **`a649be53bd90ab3365c6c0c44414c80907cfd8a1`**.
- Relevant sources under `include/boost/graph/`:
  [`dijkstra_shortest_paths.hpp`](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/dijkstra_shortest_paths.hpp),
  [`kruskal_min_spanning_tree.hpp`](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/kruskal_min_spanning_tree.hpp),
  `relax.hpp`, `adjacency_list.hpp`, and `detail/d_ary_heap.hpp`;
  also `include/boost/pending/disjoint_sets.hpp`.
  Inspected priority updates, negative-edge checks, strict relaxation and
  Kruskal's ordered edge queue/component joins. The first three headers were
  byte-compared to the exact module revision.
- Full dependency distribution:
  https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Superproject revision `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`.
  Recreate `sources/boost_1_85_0/` using the archive procedure above. Retain
  `LICENSE_1_0.txt` and notices (Boost Software License 1.0). Use no system Boost.
- Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Inspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `list.mojo`, `binary_heap.mojo`,
  and `Mojo/stdlib/std/algorithm/__init__.mojo`. Copies/notices and Apache 2.0
  with LLVM Exceptions license remain under `sources/mojo-stdlib/`.
  The algorithm index exports functional/vectorized operations; it does not
  export these graph algorithms. Native code reuses List and the binary heap
  through existing library adapters. Compile-time specialization follows the
  [manual](https://mojolang.org/docs/manual/metaprogramming/) and
  [conceptual article](https://www.modular.com/blog/metaprogramming), with syntax
  checked by pinned Mojo **1.1.0 (8189361e)**.

### Matched semantics

For Dijkstra use `boost::adjacency_list<vecS,vecS,directedS,no_property,
property<edge_weight_t,int64_t>>`, default Dijkstra comparison/addition and an
iterator distance map with the graph's dense vertex index. Boost uses Int64.MAX
as infinity; map it to native -1 in output. Trace weights/distances are small,
so that sentinel cannot coincide with a reachable distance and addition cannot
overflow. Compare **distances only**: heap arity, tie order and predecessor choice
can differ. Native tests independently audit predecessor edges and deterministic
tie rules, and cover representable Int64.MAX, overflow, and global negative-edge
rejection (Boost checks encountered edges, not every unreachable edge).

For Kruskal use `boost::adjacency_list<vecS,vecS,undirectedS,no_property,
property<edge_weight_t,pair<int64_t,int>>>`. The weight property is
`(original weight, input index)`, aligning deterministic tie-breaking. Use
`kruskal_minimum_spanning_tree` with default property maps and output iterator.
Sum only each selected edge's first component; emit its second as native input
index. Compare exact ordered edge indices, total original weight and component
count `V-selected_count`, including disconnected graphs, loops and parallel
edges. The composite comparator refines equal original weights; it does not
change which forests have minimum original total weight. No layout, allocation,
queue-arity or performance equivalence is claimed.

### Deterministic protocol

Recreate ignored `sources/weighted-graph-algorithms/compare.cpp` and
`experiments/weighted-graph-algorithms/tests/boost_trace.mojo` as follows:

1. Start UInt64 wrapping state 20261001 once for the entire trace. For samples
   0..255, set `V=1+sample%13`, `E=sample%43`, and create fresh directed and
   undirected graphs with V vertices.
2. For input indices 0..E-1, advance
   `state=state*6364136223846793005+1442695040888963407` modulo 2^64.
   Set `u=(state>>32)%V`, `v=(state>>16)%V`, `w=state%31`.
   Append directed edge `(u,v,w)` and undirected edge `(u,v,w-15)`.
   Preserve generation order; do not deduplicate loops or parallel edges.
3. Emit `sample V E` on one line. For sources 0..V-1, run Dijkstra and emit
   all V distances in ascending vertex order, one decimal number per line,
   with -1 for unreachable.
4. Run Kruskal on the undirected graph. Emit `component_count total_weight
   selected_count` on one line, then selected original indices in extraction
   order, one per line. Every line has a final newline, fields use single spaces,
   no extra headings. Compare every output byte.

```sh
mkdir -p profiling/weighted-graph-algorithms
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/weighted-graph-algorithms/boost.d \
  sources/weighted-graph-algorithms/compare.cpp \
  -o profiling/weighted-graph-algorithms/boost-compare
profiling/weighted-graph-algorithms/boost-compare \
  > profiling/weighted-graph-algorithms/boost.out
pixi run mojo run -I src \
  experiments/weighted-graph-algorithms/tests/boost_trace.mojo \
  > profiling/weighted-graph-algorithms/mojo.out
cmp profiling/weighted-graph-algorithms/boost.out \
  profiling/weighted-graph-algorithms/mojo.out
sha256sum profiling/weighted-graph-algorithms/{boost,mojo}.out
```

Validation on 2026-10-01: **256 graph pairs / 1,774 Dijkstra runs / 256 forests /
17,642 output lines matched**.
Both streams have SHA-256
`9e9d6356c160376e7d55199c3e4c008bdf8f8f740597918f532d2814fd5d22aa`.
Toolchain: Mojo 1.1.0 (`8189361e`), GCC 16.2.1 (20260810), Linux x86-64.
GCC emitted an unused-variable warning in unmodified Boost concept-check code.
The archive checksum was verified and all 1,028 Boost dependency headers were
byte-compared against it, with no system Boost headers.
The comparison does not establish equivalent extreme-value arithmetic; native
boundary tests cover that contract separately. Native tests/builds do not depend
on any ignored source, experiment or profiling directory. No benchmark was run.

## Boost.Graph: Bellman–Ford

- Repository: https://github.com/boostorg/graph, Boost **1.85.0**, graph revision
  **`a649be53bd90ab3365c6c0c44414c80907cfd8a1`**, as in the weighted-algorithm
  reference above. Relevant files: `include/boost/graph/relax.hpp`,
  `include/boost/graph/adjacency_list.hpp`, and
  [`include/boost/graph/bellman_ford_shortest_paths.hpp`](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/bellman_ford_shortest_paths.hpp).
  Inspected strict relaxation, early termination and the final minimization scan.
  [Versioned API documentation](https://www.boost.org/doc/libs/1_85_0/libs/graph/doc/bellman_ford_shortest.html).
- Use the **same checksum-pinned 1.85.0 archive and recreation procedure** as
  [weighted algorithms](#boostgraph-weighted-algorithms). Keep upstream sources,
  notices and Boost Software License 1.0 in `sources/boost_1_85_0/`.
  Native implementation is independent; no upstream implementation was copied.
- Stdlib revision remains **`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`** from
  https://github.com/modular/modular, tag `mojo/v1.1.0`. Reinspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
  `Mojo/stdlib/std/algorithm/__init__.mojo`; Apache 2.0 with LLVM Exceptions
  sources/notices are in `sources/mojo-stdlib/`. No graph algorithm is exported
  by those indexes. The scalar int128 specialization compiles on pinned
  Mojo **1.1.0 (8189361e)**.

### Matched semantics and recreation

Use `adjacency_list<vecS,vecS,directedS,no_property,
property<edge_weight_t,int64_t>>`, an iterator distance map over dense vertex
IDs, and `bellman_ford_shortest_paths(graph,V,...)`. Initialize source to zero,
all other distances to Int64.MAX, with no root parameter. Supply
`distance_combine` returning infinity when its first argument is infinity,
otherwise ordinary addition. This prevents negative edges in unreachable
components from turning infinity into a finite value. The small trace weights
cannot overflow or collide with infinity. Compare the inverse Boost success
Boolean with native `has_negative_cycle`; compare reachability/distances only
on success. Predecessor tie order differs because Boost relaxes in place and
native rounds are synchronous. Native tests audit parent paths and extreme
arithmetic separately. Neither visitor compatibility nor performance equivalence
is claimed.

Recreate `sources/bellman-ford/compare.cpp` and the native runner
`experiments/bellman-ford/tests/boost_trace.mojo` with this exact protocol:

1. Initialize wrapping UInt64 state **20261004** once. For samples 0..255,
   create a fresh graph with `V=1+sample%9` and `E=sample%31`.
2. For each edge advance `state=state*6364136223846793005+1442695040888963407`
   modulo 2^64; append `(u,v,w)` where `u=(state>>32)%V`, `v=(state>>16)%V`,
   and signed `w=state%17-8`. Retain loops and duplicates in generation order.
3. Run each source 0..V-1. Emit the negative-cycle flag as decimal 0/1 on one
   line. On success only, emit each vertex's `reachable distance` in vertex
   order, with 0 for unreachable distance. Use single spaces, final newlines,
   and no headings. Compare complete byte streams.

```sh
mkdir -p profiling/bellman-ford
c++ -std=c++17 -O2 -Wall -Wextra -I sources/boost_1_85_0 \
  -MD -MF profiling/bellman-ford/boost.d sources/bellman-ford/compare.cpp \
  -o profiling/bellman-ford/boost-compare
profiling/bellman-ford/boost-compare > profiling/bellman-ford/boost.out
pixi run mojo run -I src experiments/bellman-ford/tests/boost_trace.mojo \
  > profiling/bellman-ford/mojo.out
cmp profiling/bellman-ford/boost.out profiling/bellman-ford/mojo.out
sha256sum profiling/bellman-ford/{boost,mojo}.out
```

Validation on 2026-10-04: **256 graphs, 1,270 source runs, 4,373 output lines**
matched. Both streams have SHA-256
`4b2475b598735797ee3bf5ec626268abb170a20d7b2b33332f47101ab50f117e`.
The archive checksum and all Boost dependency files were checked against the
archive, excluding system Boost headers. GCC reports deprecated-copy warnings
in unmodified Boost code. This is a semantic comparison, not a benchmark.
Native tests/builds need none of the ignored directories.

## Boost.Graph: SCC and 2-SAT

Foundation: CLRS fourth edition §§20.3–20.5; [native contract and
proofs](scc-two-sat.md). No external implementation text is copied into Mojo.

- Repository: https://github.com/boostorg/graph; Boost **1.85.0** graph revision
  **`a649be53bd90ab3365c6c0c44414c80907cfd8a1`**.
- Inspected `include/boost/graph/strong_components.hpp` (Tarjan DFS visitor),
  `depth_first_search.hpp` and `adjacency_list.hpp`. Mojo uses iterative
  Kosaraju instead of Tarjan, with an explicit source-to-sink numbering promise.
- Complete dependency archive:
  https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Superproject revision `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`.
  Recreate `sources/boost_1_85_0/` using the earlier archive procedure; preserve
  `LICENSE_1_0.txt` and all notices (Boost Software License 1.0).
- Stdlib repository https://github.com/modular/modular, `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`; inspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `list.mojo`, `optional.mojo`,
  and `Mojo/stdlib/std/algorithm/__init__.mojo`. Inspection copies under
  `sources/mojo-stdlib/` preserve Apache 2.0 with LLVM Exceptions notices.
  List/Optional provide native ownership; these exports contain no SCC/2-SAT.

Reconstruct ignored `sources/scc/compare.cpp` and
`experiments/scc/tests/boost_trace.mojo` with this complete protocol:

1. For N=0,1,2,3 in that order, enumerate masks from 0 through `2^(N*N)-1`.
   Create a fresh N-vertex directed graph. For e=0..N*N-1, if bit e is set,
   append edge `(e/N,e%N)`. N=0 has no edges or divisions.
2. C++ uses `boost::adjacency_list<vecS,vecS,directedS>` and
   `boost::strong_components` with an iterator component map over a vector
   of N integers using the graph's vertex-index map. Mojo uses
   `AdjacencyListGraph` and `strongly_connected_components`.
3. Emit `N mask component_count` on one line. For i=0..N-1, j=0..N-1 in
   nested order, emit integer 1 if IDs of i and j match, otherwise 0, one per
   line. Use decimal integers, single spaces and final newlines, no headings.
   Compare every byte. This matches partition semantics while deliberately
   ignoring component numbering, traversal order, allocation, and algorithm.

```sh
mkdir -p profiling/scc
c++ -std=c++17 -O2 -I sources/boost_1_85_0 -MD -MF profiling/scc/boost.d \
  sources/scc/compare.cpp -o profiling/scc/boost-compare
profiling/scc/boost-compare > profiling/scc/boost.out
pixi run mojo run -I src experiments/scc/tests/boost_trace.mojo \
  > profiling/scc/mojo.out
cmp profiling/scc/boost.out profiling/scc/mojo.out
sha256sum profiling/scc/boost.out profiling/scc/mojo.out
```

On 2026-10-04 all **531 graphs / 5,205 output lines matched**, using Mojo
**1.1.0 (8189361e)** and GCC 16.2.1, Linux x86-64. Both streams hash to
`ecdfe27f616421ebebd2a77d5cfba89a19ca62c9c2af1a29d55d13102272dd63`.
The complete source archive checksum and all Boost dependency headers in the
compiler manifest were verified; no system Boost headers were used.
This is semantic evidence only, not a speed or memory comparison. No direct
Boost 2-SAT solver counterpart was identified; its external comparison remains
deferred. Native truth-table tests validate 2-SAT independently. Native builds
and tests require none of these ignored sources or comparison artifacts.

## Boost.Graph: maximum flow

- Foundation: CLRS, *Introduction to Algorithms*, **fourth edition §§24.1–24.2**
  (flow/residual networks, Ford–Fulkerson/Edmonds–Karp), §24.3 (matching reduction).
  See [native contracts and proofs](maximum-flow.md). No upstream code is copied.
- Repository: https://github.com/boostorg/graph, Boost **1.85.0**, exact module
  revision **`a649be53bd90ab3365c6c0c44414c80907cfd8a1`**.
  Relevant source: [push_relabel_max_flow.hpp](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/push_relabel_max_flow.hpp),
  `adjacency_list.hpp` and `properties.hpp`. Inspected the paired reverse map,
  residual initialization, flow conversion and optimality checks in the archive.
  [Versioned API documentation](https://www.boost.org/doc/libs/1_85_0/libs/graph/doc/push_relabel_max_flow.html)
  specifies reverse edges and zero reverse capacity. The recorded trace ran the
  native Edmonds–Karp solver, now `edmonds_karp`, with the same flow-value objective.
- Complete archive: https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Use the archive recreation procedure above; retain Boost Software License 1.0,
  `LICENSE_1_0.txt` and notices in `sources/boost_1_85_0/`.
- Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, exact revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Inspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo` and
  `algorithm/__init__.mojo`; source copies and Apache 2.0 with LLVM Exceptions
  notices remain under `sources/mojo-stdlib/`. Native code uses owning List
  buffers and an indexed FIFO. Compiler: Mojo **1.1.0 (8189361e)**.

### Matching semantics and reproduction

Use `boost::adjacency_list<vecS,vecS,directedS,no_property, property<edge_capacity_t,
int64_t,property<edge_residual_capacity_t,int64_t,property<edge_reverse_t,
adjacency_list_traits<vecS,vecS,directedS>::edge_descriptor>>>>`.
For each original edge, add separate forward/reverse descriptors, set capacities
`c,0`, and set both reverse-map entries. Keep loops, zero capacities, parallel and
antiparallel originals. For each terminal pair build a fresh graph and use default
property maps with `boost::push_relabel_max_flow`. Compare **flow values only**;
per-edge flow and cut tie choices may differ. Native tests independently verify
all certificate fields. Small capacities keep all Boost intermediate arithmetic
representable; native limit/error semantics are tested separately.

Recreate ignored `sources/maximum-flow/compare.cpp` and
`experiments/maximum-flow/tests/boost_trace.mojo` using this exact protocol:

1. Start wrapping UInt64 state **20261004**, once for the complete trace.
2. For samples 0..199, use V=`2+sample%7`, E=`sample%41`.
3. For each edge advance `state=state*6364136223846793005+1442695040888963407`
   modulo 2^64. Append `(u,v,c)` where `u=(state>>32)%V`, `v=(state>>16)%V`,
   `c=state%17`, preserving generation order.
4. For each source 0..V-1, sink is `(source+1)%V`. Emit
   `sample source maximum_flow` on one line with single spaces and final newline.
   The native runner calls `max_flow` independently for each pair.

```sh
mkdir -p profiling/maximum-flow
c++ -std=c++17 -O2 -Wall -Wextra -pedantic -I sources/boost_1_85_0 \
  -MD -MF profiling/maximum-flow/boost.d sources/maximum-flow/compare.cpp \
  -o profiling/maximum-flow/boost-compare
profiling/maximum-flow/boost-compare > profiling/maximum-flow/boost.out
pixi run mojo run -I src experiments/maximum-flow/tests/boost_trace.mojo \
  > profiling/maximum-flow/mojo.out
cmp profiling/maximum-flow/boost.out profiling/maximum-flow/mojo.out
sha256sum profiling/maximum-flow/boost.out profiling/maximum-flow/mojo.out
```

Validation on 2026-10-04: **200 multigraphs / 994 terminal pairs** matched.
Both 994-line streams have SHA-256
`c72a9b74fa055afc34ae52d5a5cefe439222268cfcd447c6ccd4fa33ff52fd1a`.
Mojo 1.1.0 (`8189361e`), GCC 16.2.1 (20260810), Linux x86-64.
The archive checksum and all **993 Boost dependency headers** were verified
against the archive; no system Boost headers were used.
This is a semantic comparison, not a benchmark; no performance claim is made.
Clean native tests/builds do not require any ignored reference artifacts.

## Boost.Math: differential evolution

- Repository: https://github.com/boostorg/math, Boost **1.85.0**, exact module
  revision **`434a017db4c7abc115d8a8ae08a446b70feb34f2`**.
- Inspected [optimization/differential_evolution.hpp](https://github.com/boostorg/math/blob/434a017db4c7abc115d8a8ae08a446b70feb34f2/include/boost/math/optimization/differential_evolution.hpp)
  and `include/boost/math/optimization/detail/common.hpp`: parameter validation,
  uniform initialization, synchronous survivor updates, donor selection,
  crossover, clamping and stopping. [Versioned documentation](https://www.boost.org/doc/libs/1_85_0/libs/math/doc/html/math_toolkit/differential_evolution.html).
- Complete dependency archive and recreation procedure are the same pinned
  Boost **1.85.0** archive above: SHA-256
  `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`,
  superproject revision `ab7968a0bbcf574a7859240d1d8443f58ed6f6cf`.
  Retain Boost Software License 1.0, notices and `LICENSE_1_0.txt` under
  `sources/`. Native implementation is independent; no upstream source text
  is copied into the shipped library.
- Stdlib repository https://github.com/modular/modular, `mojo/v1.1.0`, revision
  **`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`**. Inspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`,
  `algorithm/__init__.mojo`, `random/__init__.mojo`, and `random/philox.mojo`.
  List/Optional and the explicit Philox generator are reused. Sources/notices
  under `sources/mojo-stdlib/` retain Apache 2.0 with LLVM Exceptions.
  The [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
  and [conceptual article](https://www.modular.com/blog/metaprogramming) inform
  objective-type specialization; Mojo **1.1.0 (8189361e)** validates syntax.

### Differences and comparison scope

Both solvers minimize, initialize uniformly, use distinct donors excluding the
target, clamp mutants, preserve parents on ties and update generations
synchronously. This Boost revision draws `guaranteed_changed_idx` **inside** its
coordinate loop. It therefore does not guarantee one mutant contribution for
each trial. Native draws one forced coordinate per trial. The comparison below
uses **CR=1**, where all coordinates cross and that difference has no effect on
crossover membership (random streams still differ).

Boost uses a caller-supplied generator plus a seeded per-thread generator and
modulo index sampling; native uses one explicit Philox stream with unbiased
bounded-index rejection. Equal seed numbers do not mean matching trajectories.
Boost accepts F in (0,1), native (0,2]; comparison F is 0.65. Boost's stop budget
is generations; native counts individual objective calls including initialization.
With no target, 30 parents and 199 trial generations map to 6000 calls in both.
Native has stricter finite-width/finite-score validation and an owned result with
termination metadata. Do not infer API, pathological-input, or bitwise parity.

### Reproducible solution-quality protocol

Recreate ignored `sources/differential-evolution/quality.cpp` and
`experiments/differential-evolution/tests/quality.mojo` with this protocol:

1. For problem 0 then 1, run seeds 0..7 independently. Problem 0 is
   `x[0]*x[0] + x[1]*x[1]`. Problem 1 sets `a=x[1]-x[0]*x[0]`,
   `b=1-x[0]`, and returns `100*a*a+b*b` (Rosenbrock).
2. Use Float64/double, bounds [-3,3]^2, P=30, F=0.65, CR=1, uniform
   initialization, no initial guess, no target and no cancellation.
   Native uses B=6000; Boost uses `max_generations=199`, `threads=1`,
   `std::vector<double>` and `std::mt19937_64(seed)`.
3. Each objective increments a counter and asserts all coordinates are finite
   and in bounds. Assert exactly 6000 calls. Compute the returned point's score
   without incrementing the counter. Require score <1e-12 for problem 0 and
   <1e-8 for problem 1. Native also asserts result.evaluations equals the counter.
4. Emit `problem seed calls score`, one line per run. Compare each implementation
   against the feasibility/budget/quality checks, **not output bytes**. Preserve
   the individual scores; this small seed suite establishes no quality ranking.

```sh
mkdir -p profiling/differential-evolution
c++ -std=c++17 -O2 -ffp-contract=off -pthread -I sources/boost_1_85_0 \
  -MD -MF profiling/differential-evolution/boost.d \
  sources/differential-evolution/quality.cpp \
  -o profiling/differential-evolution/boost-quality
profiling/differential-evolution/boost-quality \
  > profiling/differential-evolution/boost-quality.txt
pixi run mojo run --fp-mode contract=off -I src \
  experiments/differential-evolution/tests/quality.mojo \
  > profiling/differential-evolution/mojo-quality.txt
```

On 2026-10-04 all **16 runs per implementation** passed the bounds, budget and
quality checks. Sphere maximum final scores were approximately **5.54e-38 native**
and **3.47e-39 Boost**; both produced floating-point zero on these Rosenbrock runs.
These are finite-precision observations, not proofs of global convergence.
Toolchains: Mojo **1.1.0 (8189361e)** and GCC **16.2.1 (20260810)**, Linux x86-64.
The archive checksum and both Boost dependency headers in the compiler manifest
were verified; no system Boost headers were used. The DE header also matches
the exact Math module revision.
Raw per-seed outputs remain in `profiling/differential-evolution/`. This was a
solution-quality check, not a timed benchmark. Native regression tests use
CR=0.5 separately and validate crossover endpoints with an independent model.
Binary GA, simulated annealing and NSGA-II have no established Boost counterparts;
their external comparisons remain deferred. Clean native tests/builds require
none of these ignored files.


## Binary genetic algorithm

No suitable Boost binary genetic algorithm counterpart is identified. External
comparison is deferred; no foreign implementation, trajectory parity or
performance superiority is claimed. The native Boolean-list reference model
compares full evaluation traces under the draw protocol and configurations in
[the contract](binary-genetic-algorithm.md). It is a correctness model, not an
external implementation target. CLRS fourth edition Chapter 5 informs randomized
cost reasoning, not the specific genetic operators.

The stdlib reference remains https://github.com/modular/modular, tag
`mojo/v1.1.0`, revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, under
Apache 2.0 with LLVM Exceptions. Collection/algorithm export and BitSet/List
inspection uses `Mojo/stdlib/std/collections/__init__.mojo`,
`collections/bitset.mojo`, `collections/list.mojo`, and
`algorithm/__init__.mojo` from the existing `sources/mojo-stdlib/` copies.
The solver shares the existing DE Philox adapter, now in
`src/datastructures/_optimization_random.mojo`; its random source reference and
license are recorded in the DE section above. No random stream behavior changes
are intended. The linked metaprogramming manual and conceptual article there
inform objective traits; all new specializations compile with Mojo
**1.1.0 (8189361e)**. No new external reference checkout is required.

## Simulated annealing

No suitable Boost implementation counterpart has been identified; external
comparison is deferred. No other external implementation is substituted, and
no performance or global-convergence claim is made. Native validation uses an
independent transition model and exhaustive tiny permutation optima; see the
[contract and procedure](simulated-annealing.md#validation-and-example).
CLRS fourth edition Chapter 5 informs randomized reasoning, not the annealing
transition itself. No upstream annealing implementation code is copied.

Stdlib provenance: https://github.com/modular/modular, tag `mojo/v1.1.0`, exact
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Inspected
`Mojo/stdlib/std/algorithm/__init__.mojo`, `collections/list.mojo`, and
[random/philox.mojo](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/random/philox.mojo).
License: Apache 2.0 with LLVM Exceptions. `Random[]` defaults to ten rounds;
`step()` advances explicit state and returns four UInt32 words. Reuse that
stdlib engine and owning copies; do not introduce a foreign runtime dependency.
The metaprogramming manual and conceptual article linked in the preceding DE
reference inform associated-type specialization; syntax is validated with
Mojo **1.1.0 (8189361e)**. A clean checkout needs no ignored reference sources.

## NSGA-II

No suitable Boost counterpart is identified in the current reference inventory;
external NSGA-II comparison is deferred, with no substitute external library.
The native implementation and tests are independent. Validation protocol and
selection conventions are recorded in [the contract](nsga-ii.md).

Stdlib repository: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Inspected
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo` and
`algorithm/__init__.mojo` via the existing `sources/mojo-stdlib/` source copies;
Apache 2.0 with LLVM Exceptions notices remain there. Reuse the existing DE
Philox helper and its pinned random-module provenance above. No upstream source
text is copied. Compile-time associated genome types follow the
[manual](https://mojolang.org/docs/manual/metaprogramming/) and
[conceptual article](https://www.modular.com/blog/metaprogramming), with syntax
validated by the pinned compiler. No benchmark or comparative quality claim is
made. Reproduce native validation with `pixi run test-nsga-ii` and
`pixi run example-nsga-ii`.

## NSGA-III

Algorithmic reading (not external implementation comparison):

- Deb and Jain, *An Evolutionary Many-Objective Optimization Algorithm Using
  Reference-point Based Non-dominated Sorting Approach, Part I: Solving Problems
  with Box Constraints*, authors' accepted manuscript, 2013 IEEE copyright.
  https://www.egr.msu.edu/~kdeb/papers/k2012009.pdf, Section IV, Algorithms 1–4.
  Downloaded 2026-10-04; SHA-256
  `4c240f7368799f9dbf77ea85c1c86cc524597291811922b422b31fcb7fc6f7a6`.
- The user-supplied companion paper is Jain and Deb, *Part II: Handling
  Constraints and Extending to an Adaptive Approach*:
  https://www.egr.msu.edu/~kdeb/papers/k2012010.pdf, Section III overview;
  constraint and adaptive-reference extensions are deferred.
  Authors' accepted manuscript, 2013 IEEE copyright; downloaded 2026-10-04;
  SHA-256 `b5c28f98858c84522f59ec4369b8cfbd630fc34094cbddb87ffc88efe9c72f07`.
- Ignored reading copies: `sources/nsga-iii/k2012009.pdf` and `k2012010.pdf`.
  These are IEEE-copyright manuscripts with a personal-use notice, not Boost
  licensed code; preserve their notices and do not ship them with the library.
  Native code/tests are independently written; no paper text or code is copied.
  To recreate, download the URLs to those filenames and verify SHA-256 values.

No suitable Boost NSGA-III implementation is identified in this inventory.
External semantic/performance comparison is deferred; no other implementation
is substituted. The [native contract](nsga-iii.md) records current-set
normalization, numerical fallbacks, and all departures/remaining extensions.
Independent geometry fixtures and front-removal models are reproduced with
`pixi run test-nsga-iii`; run `pixi run example-nsga-iii` for the public API.

Stdlib inspection reuses repository https://github.com/modular/modular,
tag `mojo/v1.1.0`, revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
`algorithm/__init__.mojo` in the existing ignored `sources/mojo-stdlib/` copies.
Their Apache 2.0 with LLVM Exceptions notices remain there. The implementation
uses owning List buffers and existing NSGA-II/DE helpers, with the random-module
provenance recorded above. Compiler: Mojo 1.1.0 (8189361e). Associated genome
types follow the current metaprogramming manual and conceptual article linked
in the NSGA-II entry; pinned-compiler tests determine accepted syntax.

## Compact genetic algorithm

Algorithmic reference (not an implementation comparison): Martin S. Krejca
and Carsten Witt, *Theory of Estimation-of-Distribution Algorithms*,
https://arxiv.org/abs/1806.05392v1, exact revision **v1, 14 June 2018**,
§2.2.1, Algorithm 5 (cGA). Full text:
https://arxiv.org/html/1806.05392v1. Distribution license: arXiv perpetual
non-exclusive license, https://arxiv.org/licenses/nonexclusive-distrib/1.0/.
No paper text or source code is copied into the library. The native
[contract](compact-genetic-algorithm.md) records numerical/stopping conventions.

No suitable Boost compact-GA or UMDA counterpart is identified in the current
inventory. External comparison is deferred, with no substitute external
implementation. Before comparing, pin Boost files/revision/license and match
minimization, pair tie selection, probability margins, K, evaluation budget and
stopping behavior. Native validation uses an independent integer-frequency
model and fixed-seed objective checks; it requires no ignored source checkout.

Stdlib repository https://github.com/modular/modular, tag `mojo/v1.1.0`,
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Inspected existing
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo` and
`algorithm/__init__.mojo` copies in `sources/mojo-stdlib/`; retain their
Apache 2.0 with LLVM Exceptions notices there. Reuse `_DERandom` and the
random-module provenance in the DE section above, without changing DE.
The metaprogramming manual and conceptual article linked there inform the
objective trait; syntax is validated with Mojo **1.1.0 (8189361e)**.
Reproduce validation with `pixi run test-compact-genetic-algorithm` and
`pixi run example-compact-genetic-algorithm`; no performance claim is made.

## NEAT genome operators

Algorithmic source (not an external implementation comparison): Kenneth O.
Stanley and Risto Miikkulainen, *Evolving Neural Networks through Augmenting
Topologies*, Evolutionary Computation 10(2), 99–127, published 2002,
DOI `10.1162/106365602320169811`, §§3.1–3.3.
Publisher-version PDF: https://nn.cs.utexas.edu/downloads/papers/stanley.ec02.pdf
(copyright 2002 Massachusetts Institute of Technology; no source text/code
copied). This fixed published edition is the reference revision. Persistent
run-wide history, tied-parent union, tanh synchronous execution and toolkit
scope are explicit differences in [the contract](neat.md).

No suitable Boost NEAT implementation has been identified. External comparison
is deferred; no alternative foreign implementation is introduced. Future
comparisons must pin Boost revision/files/license and match history lifetime,
activation/timing, crossover, mutation and grouping semantics before measuring.

Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`; inspected
`Mojo/stdlib/std/collections/__init__.mojo` and `collections/list.mojo` via
`sources/mojo-stdlib/collections___init__.mojo` and `collections_list.mojo`.
Apache 2.0 with LLVM Exceptions notices remain with inspection copies.
Reuse the optimizer Philox helper and its random-module provenance above.
No ignored source directory is needed at runtime or for native tests.
Reproduce with `pixi run test-neat` and `pixi run example-neat` on the exact
pinned compiler. Native recurrence models are the execution oracle.

## MAP-Elites

Algorithmic source (not an external implementation comparison): Mouret and
Clune, *Illuminating search spaces by mapping elites*, arXiv **1504.04909v1**,
submitted 2015-04-20, Figure 2 and §3. Exact version URL:
https://arxiv.org/abs/1504.04909v1; inspected rendering:
https://arxiv.org/html/1504.04909v1, accessed 2026-10-04. The rendering lists the
arXiv perpetual non-exclusive distribution license; this is not a code reuse
license. No paper text, code, or figures are incorporated into the library.
The [native contract](map-elites.md) records explicit ties, binning, budget,
ownership, and one-parent variation semantics.

No suitable Boost MAP-Elites implementation has been identified. External
comparison is deferred; future comparisons must pin a Boost revision, files,
and license, and match bins, boundary/tie handling, quality direction, initial
candidates, evaluation budgets, variation and sampling before measuring.
Independent native models are reproduced with `pixi run test-map-elites`;
`pixi run example-map-elites-neat` exercises structural NEAT variation.

Stdlib inspection reuses https://github.com/modular/modular, tag `mojo/v1.1.0`,
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`: files
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
`algorithm/__init__.mojo`, inspected in `sources/mojo-stdlib/`. Apache 2.0 with
LLVM Exceptions notices remain with those ignored copies. The random helper's
Philox provenance is recorded in the optimizer entries above. Generic policies
use the current https://mojolang.org/docs/manual/metaprogramming/ and conceptual
https://www.modular.com/blog/metaprogramming (accessed 2026-10-04); compilation
with Mojo 1.1.0 (8189361e) determines accepted syntax. Native builds/tests need
no ignored reference files. No performance comparison is claimed.

## Genetic programming

Algorithmic context: John R. Koza, *Genetic Programming: On the Programming of
Computers by Means of Natural Selection*, MIT Press, **1992 first edition**.
The user-supplied [author overview](https://www.genetic-programming.com/johnkoza.html),
Scientific Books and Papers section, was inspected 2026-10-04. It is an unversioned
copyrighted webpage, not an implementation or licensed source distribution;
no upstream text or code is copied. The exact bibliographic edition above is
the fixed conceptual reference. Native bounded-grow/protected-arithmetic and
elitist solver choices are specified in [the contract](genetic-programming.md),
without a claim to reproduce all of Koza's system. CLRS fourth edition §§10.1,
10.3 inform stacks and rooted-tree invariants; Chapter 5 informs randomized
analysis, not genetic operators.

No suitable Boost expression-tree GP counterpart is identified. External
comparison is deferred; no other foreign library is substituted. Future
comparisons must identify Boost revision/files/license and match primitive
semantics, fitness, initialization, variation limits and call budgets first.
The native recursive test evaluator is an independent correctness model.

Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`; inspected
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
`algorithm/__init__.mojo` through existing `sources/mojo-stdlib/` copies.
Apache 2.0 with LLVM Exceptions notices remain there. List provides safe owned
buffers; the existing DE Philox helper and random-module provenance above are
reused. The current metaprogramming manual and conceptual article linked in the
DE section were read for the objective trait design; pinned Mojo 1.1.0 determines
accepted syntax. Native tests and builds require no ignored reference files.

## MOEA/D

Algorithmic source (not an external implementation comparison): Qingfu Zhang
and Hui Li, *MOEA/D: A Multiobjective Evolutionary Algorithm Based on
Decomposition*, IEEE Transactions on Evolutionary Computation 11(6), 712–731,
December 2007, DOI https://doi.org/10.1109/TEVC.2007.892759.
The fixed published 2007 edition is the reference revision; relevant portions
are §II.B (Tchebycheff), §III.A (neighborhood framework) and §III.C (variants).
Read the publisher-version PDF hosted by Central South University:
https://faculty.csu.edu.cn/_resources/group1/M00/00/65/wKiylWHsB8eABncgABjeCL_K05s052.pdf.
Copyright © 2007 IEEE; not a permissively licensed implementation. No source
text or code is copied into the library. The [native contract](moea-d.md)
specifies the selected variant, numerical rules and limits. It uses a supplied
population, finite evaluation budget and internal-population output without
an external archive; the framework permits the latter choice.

No suitable Boost MOEA/D counterpart is identified in the current inventory.
External comparison is deferred; no other foreign implementation is substituted.
Native correctness uses an independent integer recurrence and neighborhood
rank-count model, reproduced with `pixi run test-moea-d`. No performance or
cross-implementation trajectory claim is made. Future Boost comparisons must
pin revision/files/license and match weights, neighborhoods, variation, ideal,
scalar ties, budget and archive settings first.

Stdlib inspection reuses https://github.com/modular/modular, tag `mojo/v1.1.0`,
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
`algorithm/__init__.mojo`, via the existing `sources/mojo-stdlib/` copies.
Apache 2.0 with LLVM Exceptions notices remain with those inspection copies.
The existing DE Philox adapter and NSGAProblem trait are reused; their provenance
is recorded above. The metaprogramming manual and conceptual article linked
in the NSGA-II section inform associated genome types. The exact pinned
Mojo 1.1.0 compiler validates all exercised specializations.

## Boost.Graph: minimum-cost flow

- Foundation: CLRS, *Introduction to Algorithms*, **fourth edition §§24.1–24.2**
  (residual networks), §22.3 (Dijkstra), §23.3 (Johnson reweighting).
  See [native contract and proof](minimum-cost-flow.md).
- Repository: https://github.com/boostorg/graph, Boost **1.85.0**, exact revision
  **`a649be53bd90ab3365c6c0c44414c80907cfd8a1`**.
- Inspected [successive_shortest_path_nonnegative_weights.hpp](https://github.com/boostorg/graph/blob/a649be53bd90ab3365c6c0c44414c80907cfd8a1/include/boost/graph/successive_shortest_path_nonnegative_weights.hpp)
  for reduced costs, residual initialization, Dijkstra, potential updates and
  augmentation. Comparison also uses `find_flow_cost.hpp`, `adjacency_list.hpp`
  and `detail/augment.hpp`. [Versioned documentation](https://www.boost.org/doc/libs/1_85_0/libs/graph/doc/successive_shortest_path_nonnegative_weights.html).
- Distribution: https://archives.boost.io/release/1.85.0/source/boost_1_85_0.tar.bz2,
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Follow the archive recreation procedure above; preserve Boost Software License
  1.0 and all notices under ignored `sources/boost_1_85_0/`.
- Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`; inspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo` and
  `algorithm/__init__.mojo`. Inspection copies and Apache 2.0 with LLVM
  Exceptions notices are under `sources/mojo-stdlib/`. Compiler validation:
  Mojo **1.1.0 (8189361e)**. No foreign runtime dependency or copied code.

### Matching semantics and reproduction

Compare value and total cost only; optimal per-edge flow choices may differ.
Use a fresh `boost::adjacency_list<vecS,vecS,directedS>` per solve, with bundled
Int64 capacity/residual, double cost and edge-descriptor reverse fields. Add
separate paired descriptors for every original, capacities `c,0`, costs `w,-w`,
and mutual reverse links. Preserve loops, zero capacities, parallel and
antiparallel originals. Call `successive_shortest_path_nonnegative_weights`
with those property maps, then `find_flow_cost` with matching maps.

Boost 1.85 adds infinity distances to unreachable potentials unconditionally.
The comparison uses double costs/distances to avoid signed integer overflow in
that bookkeeping; all finite weights, distances and output costs in this small
trace are exactly represented integers. Native code instead uses bounded Int128
and updates only reached potentials. The native Int64-limit contract is tested
independently, not delegated to Boost.

Recreate `sources/minimum-cost-flow/compare.cpp` and
`experiments/minimum-cost-flow/tests/boost_trace.mojo` with this protocol:

1. Initialize wrapping UInt64 state **20261004** once for the entire trace.
2. For samples 0..199 set V=`2+sample%7`, E=`sample%41`.
3. For each edge update state=`state*6364136223846793005+1442695040888963407`
   modulo 2^64; append `(u,v,capacity,cost)` with `u=(state>>32)%V`,
   `v=(state>>16)%V`, `capacity=state%17`, `cost=(state>>8)%23`.
4. For source 0..V-1 use sink=`(source+1)%V`. For modes 0..3 use limits
   0, 7, 14, unlimited respectively. Native calls `min_cost_flow` directly.
   Boost adds vertex V and a zero-cost edge from V to source with the limit
   capacity (10000 for unlimited, greater than all input capacity), then solves
   from V to sink. Flow is the added edge's capacity minus its residual.
5. Emit `sample source mode value total_cost`, single spaces, final newline.

Compile C++ with `c++ -std=c++17 -O2 -I sources/boost_1_85_0`, and run Mojo
with `pixi run mojo run -I src experiments/minimum-cost-flow/tests/boost_trace.mojo`.
Capture both outputs under `profiling/minimum-cost-flow/` and use `diff -u`.
Harnesses, source archives and raw outputs remain ignored and are unnecessary
for clean-checkout native tests. This is a semantic comparison, not a benchmark.

Validation: all **3,976** value/cost pairs matched Boost 1.85.0 exactly.
No comparative performance result is claimed.

## Compressed integer sets

`RoaringBitmap` is an independent scalar native implementation with array and
bitmap containers. No suitable Boost compressed/Roaring implementation has
been identified; its external implementation comparison is deferred. Existing
Boost.DynamicBitset references describe dense semantics, not a compressed
container counterpart. No CRoaring or other non-Boost implementation is used
as a design source, executable oracle, or performance comparison.

- User-supplied research: Lemire et al., *Roaring Bitmaps: Implementation of an
  Optimized Software Library*, exact version **arXiv:1709.07821v6**, 7 February
  2022, https://arxiv.org/abs/1709.07821v6. Relevant portions: §1's container
  overview, §2's sorted-array operations, and §3's bit operations. Article
  license: **CC BY 4.0**. No article text or implementation code is copied.
- Algorithmic foundation: CLRS fourth edition §§2.1, 2.3, 10.1, 11.1;
  [contract](roaring-bitmap.md) records invariants and bounds.
- Stdlib inspection: https://github.com/modular/modular, tag `mojo/v1.1.0`,
  exact revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`;
  `Mojo/stdlib/std/collections/{__init__,bitset,list}.mojo` and
  `Mojo/stdlib/std/bit.mojo`. Apache 2.0 with LLVM Exceptions; inspection
  copies/notices remain under ignored `sources/mojo-stdlib/`.
- Native comparison procedure: `pixi run test-roaring-bitmap` checks unpacked
  Boolean models, full-container distribution pairs and deterministic updates
  with seed 20261004. This is correctness evidence, not benchmarking. A future
  Boost comparison must pin a suitable source and match UInt32 membership,
  cardinality, Boolean results and ascending snapshots before timing.

## L-BFGS

Conceptual numerical reference: Jorge Nocedal and Stephen J. Wright,
*Numerical Optimization*, **second edition, 2006**, Springer,
DOI https://doi.org/10.1007/978-0-387-40065-5. Relevant sections are §§3.1,
3.5 (line search), 6.1 (BFGS), and 7.2 (limited memory). Author-maintained
edition and contents pages inspected 2026-10-04:
https://users.iems.northwestern.edu/~nocedal/book/index.html and
https://users.iems.northwestern.edu/~nocedal/book/toc.html.
This fixed bibliographic edition is a copyrighted conceptual reference, not a
source-code dependency; no book text or implementation is copied. CLRS fourth
edition §§2.1, 3.1 inform invariant and complexity analysis, not L-BFGS itself.

The user's https://docs.scipy.org/doc/scipy/reference/generated/scipy.optimize.minimize.html
was inspected as API context only (rendered v1.18.0 on 2026-10-04); SciPy is
neither an implementation reference nor an external comparison target.
No suitable Boost L-BFGS counterpart is identified. External comparison is
deferred until a Boost URL, exact revision, files and license are established.
Any future comparison must match initial points, gradients, correction history,
Wolfe constants, tolerances, budgets and failure handling. Native validation uses
analytic optima and an independent dense inverse-BFGS oracle, reproducible with
`pixi run test-lbfgs`. See [the native contract](lbfgs.md). No performance claim.

Stdlib inspection reuses https://github.com/modular/modular at tag `mojo/v1.1.0`,
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, files
`Mojo/stdlib/std/collections/list.mojo`, `collections/__init__.mojo`, and
`algorithm/__init__.mojo`, through ignored `sources/mojo-stdlib/` copies.
License: Apache 2.0 with LLVM Exceptions. List provides owned storage; those
exports do not provide L-BFGS. Trait design also consulted
https://mojolang.org/docs/manual/metaprogramming/ and
https://www.modular.com/blog/metaprogramming on 2026-10-04. Pinned Mojo 1.1.0
compilation governs syntax. No ignored files are required for native builds.

## Monte Carlo tree search

Algorithmic reading: Levente Kocsis and Csaba Szepesvári, *Bandit based
Monte-Carlo Planning*, ECML **2006**, pp. 282–293, DOI
`10.1007/11871842_29`, fixed published edition, §2 (UCT and rollout planning).
User-supplied PDF: https://www.lri.fr/~sebag/Examens_2008/UCT_ecml06.pdf,
read 2026-10-04. This copyrighted paper is an algorithmic reference, not a
source-code license; no text, figures or code are copied into the library.
The [native contract](monte-carlo-tree-search.md) limits this implementation to
deterministic transitions, fixed-perspective terminal/cutoff rewards and bounded
storage/depth; the paper's general MDP convergence guarantees are not claimed.

No suitable Boost MCTS counterpart has been identified. External comparison is
deferred. Before comparing, pin Boost revision/files/license and match reward
perspective, UCT coefficient, tie rules, horizon, expansion/rollout policies,
recommendation rule and budgets. Native independent UCB/minimax and RNG models
are reproducible with `pixi run test-mcts`; no foreign dependency is required.

Stdlib inspection reuses https://github.com/modular/modular, tag `mojo/v1.1.0`,
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, files
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
`algorithm/__init__.mojo`, via existing `sources/mojo-stdlib/` copies under
Apache 2.0 with LLVM Exceptions. Reuse the optimizer Philox helper; its provenance
is recorded above. The current metaprogramming manual
https://mojolang.org/docs/manual/metaprogramming/ and conceptual article
https://www.modular.com/blog/metaprogramming were read for associated-type
specialization; Mojo **1.1.0** is the syntax authority. No new external
implementation is vendored and no performance comparison is claimed.

## Bayesian optimization

Algorithmic reading: Peter I. Frazier, *A Tutorial on Bayesian Optimization*,
fixed revision **arXiv:1807.02811v1**, 8 July 2018,
https://arxiv.org/abs/1807.02811v1 and
https://arxiv.org/html/1807.02811v1, §§2–4.1 (sequential optimization, Gaussian
process regression and expected improvement). Read 2026-10-05. The paper carries
arXiv's perpetual non-exclusive distribution license, not a source-code license;
no paper text, figures or implementation code are vendored. The native
[contract](bayesian-optimization.md) uses minimization, fixed isotropic kernel
parameters and an independently implemented scalar Cholesky solve. CLRS fourth
edition Chapter 28 is the linear-system foundation, not a BO reference.

No suitable Boost GP/Bayesian-optimization implementation counterpart has been
identified; external comparison is deferred. Before a future comparison, pin
Boost revision, files and license and match kernel/mean, regularization, latent
variance, input/output scaling, acquisition sign/margin, initialization, budgets
and recommendation semantics. Current correctness procedure:
`pixi run test-bayesian-optimization`, using native analytic posterior oracles and
EI quadrature. DE provenance remains in its existing reference entry. No speed
claim or comparative benchmark is made.

Stdlib inspection: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`; relevant files
`Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`,
`algorithm/__init__.mojo` (existing ignored source copies) and
`Mojo/stdlib/std/math/__init__.mojo` (pinned upstream exports).
License: Apache 2.0 with LLVM Exceptions. List supplies owning snapshots; math
supplies exp, sqrt and erfc. No GP/BO was identified in inspected collection or
algorithm exports. The current metaprogramming manual
https://mojolang.org/docs/manual/metaprogramming/ and conceptual article
https://www.modular.com/blog/metaprogramming were consulted; all objective-type
specializations are compiled with **Mojo 1.1.0 (8189361e)**. Native validation
requires none of the ignored reference sources.

## KMP matching

- Foundation: CLRS, *Introduction to Algorithms*, third edition, §32.4.
- Boost repository: https://github.com/boostorg/algorithm, tag `boost-1.85.0`,
  exact revision `32c5a6327cfdca5d41ce0f1d8849b811886daa2f`.
  Relevant files: `include/boost/algorithm/searching/knuth_morris_pratt.hpp`
  and `include/boost/algorithm/searching/detail/debugging.hpp`.
  [Pinned header](https://github.com/boostorg/algorithm/blob/32c5a6327cfdca5d41ce0f1d8849b811886daa2f/include/boost/algorithm/searching/knuth_morris_pratt.hpp).
  Inspected from the complete Boost 1.85.0 archive documented above (SHA-256
  `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`).
  Preserve Boost Software License 1.0 and notices in `sources/boost_1_85_0/`.
- Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Inspected paths under
  `Mojo/stdlib/std/`: `collections/list.mojo`, `collections/span.mojo`,
  `collections/string/string.mojo`, `collections/string/string_span.mojo`,
  and `algorithm/__init__.mojo`. Copies and Apache 2.0 with LLVM Exceptions
  notices remain in `sources/mojo-stdlib/`. Compiler: 1.1.0 (8189361e).

Recreate `sources/kmp/compare.cpp` and
`experiments/kmp/tests/boost_trace.mojo` with this deterministic protocol:

1. For m=0..5 and p=0..2^m-1, create integer pattern element i=(p>>i)&1.
   Compile once per pattern, retaining the Boost pattern unchanged.
2. For n=0..7 and c=0..2^n-1, create corpus element i=(c>>i)&1.
3. Native: call `find_first` and `find_all`. Boost: call the compiled
   `boost::algorithm::knuth_morris_pratt<vector<int>::iterator>` for first
   match. For all matches, repeatedly search from one position past the
   previous match start, preserving overlaps. Convert iterator positions to
   corpus-relative offsets. This repeated-search adapter has no linear-time
   claim. Empty patterns are explicitly adapted to offsets 0..n; first is 0,
   including when both sequences are empty. Nonempty absence becomes -1.
4. Emit one line per pair: first offset (or -1), match count, then all match
   offsets, separated by single spaces and terminated with a newline.
5. Compile C++ with `c++ -std=c++17 -O2 -I sources/boost_1_85_0`; run native
   with `pixi run mojo run -I src experiments/kmp/tests/boost_trace.mojo`.
   Compare complete output bytes. There are 16,065 lines.

The [native contract](kmp.md) records ownership/API differences, invariants,
complexity, and tests. External comparison checks semantics only; no timings
or comparative performance claims are made.

Validation: all **16,065** comparison lines matched Boost 1.85.0 exactly.

## Static forest queries

- Foundation: CLRS, *Introduction to Algorithms*, fourth edition, §10.3 and
  §20.3. Binary lifting/HLD are extensions, not attributed to these sections.
- Stdlib inspection uses https://github.com/modular/modular at Mojo 1.1.0
  revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`: files
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
  `algorithm/__init__.mojo`, Apache 2.0 with LLVM Exceptions. Local inspection
  copies live under ignored `sources/mojo-stdlib/`; List provides owning
  storage, and no LCA/HLD export was identified. Compiler: 1.1.0 (8189361e).
- Boost comparison deferred: no suitable public binary-lifting LCA or HLD
  component identified in the pinned Boost 1.85.0 Graph headers. Internal
  matching-algorithm ancestor helpers do not provide the static forest API.
  The Boost archive/revision/license remain those recorded above; no new
  external source dependency or comparison harness is introduced.
- Native procedure: `pixi run test-tree-queries` compares paths with independent
  parent walks, then verifies ordered range expansion, aggregates, ancestor
  results, subtree membership, mutation and copies. No timing claim.

## Byte trie

- Algorithmic starting point: CLRS, *Introduction to Algorithms*, fourth
  edition, Problem 12-2, “Radix trees” (byte-alphabet adaptation).
  [Publisher](https://mitpress.mit.edu/9780262046305/introduction-to-algorithms/).
  No textbook code or diagrams are reproduced.
- Stdlib repository: https://github.com/modular/modular, tag `mojo/v1.1.0`,
  exact revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`; inspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`,
  `collections/optional.mojo` and `collections/string/string.mojo` (local
  inspection copy `sources/mojo-stdlib/string.mojo`). List's geometric growth,
  capacity-preserving copy and owning destruction inform the bounds.
  License: Apache 2.0 with LLVM Exceptions; inspection copies/notices remain
  under ignored `sources/mojo-stdlib/`. Compiler: **1.1.0 (8189361e)**.
- Boost gap: no suitable byte-trie implementation counterpart identified.
  Filename inspection of the existing pinned Boost **1.85.0** distribution
  finds radix-sort machinery, which is not a prefix-query container. This is
  not an exhaustive absence claim. No new foreign implementation is adopted;
  external semantic/performance comparison remains deferred. The archive
  provenance and Boost Software License 1.0 are recorded above.
- Native comparison procedure: `pixi run test-byte-trie` executes seed
  **20261005**, 3000 updates against a linear list model over all byte keys
  of lengths 0–3 on alphabet `{0,128,255}`. Every 17 steps and at completion,
  compare size, exact membership/values, every prefix's sorted full-key list
  and longest-prefix length. Every 499 steps copy, clear, validate the copy
  and move it back. Boundary/ownership/structural tests complement this trace.
  [Contract and bounds](byte-trie.md). No benchmark claims.

## Rollback disjoint-set union

Foundation: CLRS fourth edition §19.3, extended with a LIFO merge history.
See [the native contract](rollback-disjoint-set.md).

Stdlib inspection reuses Modular `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`,
https://github.com/modular/modular, files
`Mojo/stdlib/std/collections/__init__.mojo` and
`Mojo/stdlib/std/collections/list.mojo`. Local copies are under
`sources/mojo-stdlib/`; license: Apache 2.0 with LLVM Exceptions.
List indexing, reserve and owning copy support the fixed history storage;
collection exports provide no DSU. Validation uses Mojo 1.1.0 (8189361e).

The existing [Boost.Graph disjoint-set reference](#boostgraph-disjoint-sets)
pins repository, exact revision, source files and Boost Software License 1.0.
Its inspected `disjoint_sets.hpp` has no snapshot/rollback API. No suitable
Boost rollback counterpart is identified; external comparison is deferred.
A future semantic adapter must replay the retained merge prefix and compare
partitions, sizes and counts, not representative IDs; rebuilding is not a
matching rollback-performance workload. No external comparison or benchmark
is claimed. Native tests instead restore copies of independent partition
labels at snapshot depths; seed 1729, 13 IDs, 600 operations.

## Boost.Graph: bipartite matching

- Foundation: CLRS, *Introduction to Algorithms*, **fourth edition §24.3**
  (bipartite matching and unit-capacity flow), §20.2 (BFS). The
  [native contract](bipartite-matching.md) gives the Hopcroft–Karp phase and
  minimum-cover proofs; no textbook or Boost implementation code is copied.
- Repository: https://github.com/boostorg/graph, Boost **1.85.0**, exact revision
  **`a649be53bd90ab3365c6c0c44414c80907cfd8a1`**. Inspected
  `include/boost/graph/max_cardinality_matching.hpp`, especially `matching`,
  `edmonds_maximum_cardinality_matching` and `matching_size`; harness also uses
  `adjacency_list.hpp`. [Versioned documentation](https://www.boost.org/doc/libs/1_85_0/libs/graph/doc/maximum_matching.html).
  Boost Software License 1.0; source and notices remain in ignored
  `sources/boost_1_85_0/`. Recreate from the Boost archive and SHA-256 recorded
  above. This general-graph Edmonds implementation is a cardinality oracle,
  not a Hopcroft–Karp implementation or minimum-vertex-cover oracle.
- Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`; inspected
  `Mojo/stdlib/std/collections/{__init__,list}.mojo` and
  `Mojo/stdlib/std/algorithm/__init__.mojo` via `sources/mojo-stdlib/` copies.
  Apache 2.0 with LLVM Exceptions; notices remain with those copies.
  Native builds/tests need no ignored files or foreign runtime dependencies.

Recreate ignored `sources/bipartite-matching/compare.cpp` and
`experiments/bipartite-matching/tests/boost_trace.mojo` as follows:

1. Initialize wrapping UInt64 state **20261005** once for the full trace.
2. For sample 0..999 use L=`sample%31`, R=`(sample*7)%37`.
3. If both partitions are nonempty, generate `sample%301` edges. For each,
   update state=`state*6364136223846793005+1442695040888963407` modulo 2^64;
   endpoints are `(state>>32)%L` and `(state>>16)%R`. Preserve duplicates.
4. Native calls `hopcroft_karp(L,R,edges)`. Boost constructs
   `adjacency_list<vecS,vecS,undirectedS>` with L+R vertices, translating
   `(u,v)` to `(u,L+v)`, uses a vector-backed mate property map, calls
   `edmonds_maximum_cardinality_matching`, then `matching_size`. For V=0
   emit zero directly. Compare cardinalities, not mate choices.
5. Emit `sample cardinality`, space-separated, one line per sample.

Compile C++ using `c++ -std=c++17 -O2 -I sources/boost_1_85_0` and run Mojo
using `pixi run mojo run -I src experiments/bipartite-matching/tests/boost_trace.mojo`.
Capture outputs under `profiling/bipartite-matching/` and compare with `diff -u`.
This is a semantic comparison, not a benchmark.

Validation: all **1,000** matching cardinalities agreed with Boost 1.85.0.
No comparative performance result is claimed.

## Boost.Graph: Floyd–Warshall

- Repository: https://github.com/boostorg/graph, Boost **1.85.0**, exact module
  revision **`a649be53bd90ab3365c6c0c44414c80907cfd8a1`**.
- Inspected `include/boost/graph/floyd_warshall_shortest.hpp`: initialization,
  parallel-edge minimum, reachability guards, pivot recurrence and diagonal
  negative-cycle test. Comparison also uses `boost/graph/adjacency_list.hpp`
  and `boost/graph/relax.hpp` from the complete distribution.
- Complete dependency distribution and recreation: use the checksum-pinned
  Boost 1.85.0 archive in [weighted algorithms](#boostgraph-weighted-algorithms),
  SHA-256 `7009fe1faa1697476bdc7027703a2badb84e849b7b0baad5086b087b971f8617`.
  Preserve Boost Software License 1.0 and notices in `sources/boost_1_85_0/`.
- Stdlib inspection: https://github.com/modular/modular, `mojo/v1.1.0`, revision
  `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`. Reinspected
  `Mojo/stdlib/std/collections/__init__.mojo`, `collections/list.mojo`, and
  `algorithm/__init__.mojo` using the inspection copies under
  `sources/mojo-stdlib/`; Apache 2.0 with LLVM Exceptions. See the
  [native contract](floyd-warshall.md) for overlap and CLRS fourth-edition §23.2.

### Matched semantics and recreation

Use `adjacency_list<vecS,vecS,directedS,no_property,
property<edge_weight_t,int64_t>>` with `floyd_warshall_all_pairs_shortest_paths`,
a `vector<vector<int64_t>>` distance matrix, default comparison/combine and
`distance_inf(int64_t(1000000))`. The small test domain keeps all intermediate
sums representable and finite distances distinct from infinity. Compare the
negated Boost success flag with the native global negative-cycle flag. If a
cycle exists, ignore all distances. Otherwise emit each row-major reachability
flag followed by distance (zero if unreachable). Native full-range Int64
arithmetic and route reconstruction are tested separately: Boost's distance-only
API and sentinel default do not supply those contracts. No speed claim is made.

Recreate ignored runners at `sources/floyd-warshall/compare.cpp` and
`experiments/floyd-warshall/tests/boost_trace.mojo`:

1. Initialize wrapping UInt64 state to **20261005**. For samples `0..239`,
   use `V=1+sample%8` and generate `sample%35` edges.
2. For each edge advance `state=state*6364136223846793005+
   1442695040888963407` modulo 2^64. Let `u=(state>>32)%V`,
   `v=(state>>16)%V`, and signed `weight=(state%17)-8`. For even samples instead
   use `weight=(state%5)+v-u`, a potential-derived graph without negative cycles.
   Preserve edge order, loops and parallel edges.
3. Emit the negative-cycle flag, then (only if false) row-major reachability and
   distance pairs. Emit decimal integers one per line, Boolean flags as 0/1,
   and a final newline. Compare complete streams byte-for-byte.

```sh
mkdir -p profiling/floyd-warshall
c++ -std=c++17 -O2 -I sources/boost_1_85_0 \
  -MD -MF profiling/floyd-warshall/boost.d \
  sources/floyd-warshall/compare.cpp -o profiling/floyd-warshall/compare
pixi run mojo build -O3 -I src \
  experiments/floyd-warshall/tests/boost_trace.mojo \
  -o profiling/floyd-warshall/native
profiling/floyd-warshall/compare > profiling/floyd-warshall/boost.txt
profiling/floyd-warshall/native > profiling/floyd-warshall/native.txt
cmp profiling/floyd-warshall/boost.txt profiling/floyd-warshall/native.txt
```

All **240** graphs matched on Mojo **1.1.0 (8189361e)**. The archive checksum
and all **993** Boost headers in the compiler dependency manifest were verified
against the archive, with no system Boost headers. Upstream code and comparison
artifacts remain ignored; clean native tests require neither.

## Boost.Container: SmallVector

- Repository: https://github.com/boostorg/container, Boost **1.85.0**, exact
  revision **`6e697d796897b32b471b4f0740dcaa03d8ee57cc`**.
- Inspected `include/boost/container/small_vector.hpp` (inline allocation,
  capacity, moves, retained dynamic mode) and `include/boost/container/vector.hpp`
  (reserve and inherited sequence operations), under ignored
  `sources/boost_1_85_0/boost/container/`. Source URL:
  https://github.com/boostorg/container/blob/6e697d796897b32b471b4f0740dcaa03d8ee57cc/include/boost/container/small_vector.hpp.
  License: Boost Software License 1.0. Reuse the verified 1.85.0 archive and
  recreation procedure in the flat-container entry above; retain notices.
- Stdlib: https://github.com/modular/modular, tag `mojo/v1.1.0`, revision
  **`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`**. Inspected
  `Mojo/stdlib/std/collections/{__init__,list,array}.mojo` and
  `Mojo/stdlib/std/memory/maybe_uninit.mojo` in `sources/mojo-stdlib/`.
  License: Apache 2.0 with LLVM Exceptions. Those inspection files are not
  build dependencies. Compiler: Mojo **1.1.0 (8189361e)**.
- Foundation: CLRS **fourth edition §16.4**, dynamic tables; invariant and
  geometric-growth proof in [the contract](small-vector.md).
  Metaprogramming reading (2026-10-05):
  https://mojolang.org/docs/manual/metaprogramming/ and
  https://www.modular.com/blog/metaprogramming; the pinned compiler determines
  syntax for conditional copying and capacity/type specialization.

### Matching semantics and comparison procedure

Compare `SmallVector[Int,N]` with `boost::container::small_vector<int64_t,N>`
for N=0,1,4,13. Match values, size, append, back/pop, indexed replacement,
reserve requests, clear, copy, and move. Do not compare capacity, allocation
counts, or C++ iterator rules: Boost may exploit padding for extra inline slots,
and growth policies differ. No performance comparison is claimed.

For each N independently, seed wrapping UInt64 state with **20261005**.
For steps 0..2999 advance `state=state*6364136223846793005+1442695040888963407`
modulo 2^64; let op=`(state>>32)%11`. If op<6 or empty, append `state%1001-500`.
Otherwise op=6 pops the last value, op=7 assigns step at index `state%size`,
op=8 reserves size+7, op=9 copies the vector, clears the original and moves the
copy back, and op=10 clears. After every step emit size followed by all values,
one integer per line. Run capacities in the order above and compare complete
outputs. C++ uses `-std=c++17 -O2 -I sources/boost_1_85_0`; Mojo uses
`pixi run mojo build -O3 -I src`. Harnesses live in
`sources/small-vector/` and `experiments/small-vector/tests/`, raw results in
`profiling/small-vector/`. Native durable tests additionally verify lifecycle,
invalid-index, storage-mode and capacity contracts independently of Boost.

Validation on 2026-10-05: all **12,000** operation snapshots matched exactly
(**75,576** output lines), SHA-256
`590dedc675daf6fb567601894b058a7aed94ede5548f8e38f71fb007ae89cb88`.
This is semantic evidence only, not a speed or allocation comparison.

## CMA-ES

No suitable Boost CMA-ES counterpart is identified in the current reference
inventory; external comparison is deferred. No substitute external implementation
or benchmark is used. Native algebraic models and quality tests are described in
[the contract](cma-es.md); reproduce with `pixi run test-cma-es` and
`pixi run example-cma-es`.

Mathematical background: Nikolaus Hansen, *The CMA Evolution Strategy: A
Tutorial*, pinned **arXiv:1604.00772v2**, 10 March 2023,
https://arxiv.org/abs/1604.00772v2 (HTML:
https://arxiv.org/html/1604.00772v2), §§2–4 and Appendix A, with **positive
weights only**. The [author's overview](https://cma-es.github.io/) is the user's
entry point, not a versioned implementation target. The tutorial is distributed
under the arXiv perpetual non-exclusive license; no source code or article text
is copied into the library. Appendix C implementations are not comparison
sources. CLRS fourth edition Chapter 5 and §2.1 inform randomness and stable
insertion ranking, not CMA-ES equations.

Stdlib reference remains https://github.com/modular/modular, tag `mojo/v1.1.0`,
revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, Apache 2.0 with LLVM
Exceptions. Inspected files: `Mojo/stdlib/std/collections/__init__.mojo`,
`collections/list.mojo`, and `algorithm/__init__.mojo`, from the existing
`sources/mojo-stdlib/` copies with notices retained. Reuse the existing DE
Philox adapter and its random-module provenance above. The installed 1.1.0
math API provides log, exp, sqrt, cos and finite checks, validated by compilation.
The metaprogramming manual and conceptual article linked in the DE section
inform the shared objective trait; the compiler pin, not evolving examples,
is authoritative. No reference checkout is needed for native builds/tests.

## Boost.Algorithm prefix scans

On 2026-12-21 the [Boost superproject HEAD](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
pinned [Algorithm b2ce2859](https://github.com/boostorg/algorithm/tree/b2ce2859f938e076e39bd35b22cab10c24d9a235).
Also checked [Algorithm HEAD](https://github.com/boostorg/algorithm/tree/2bad13fadb19590e3de6e8d2d291a3d10aa6d7f7).
Use `include/boost/algorithm/cxx17/{inclusive_scan,exclusive_scan}.hpp`
and `detail/plus.hpp`. Retain Boost Software License 1.0 and upstream notices.
Use the superproject's gitlink revisions for dependencies in both runs.
The [Mojo 1.3 stdlib](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
provides List and Span. Its algorithm exports lack equivalent ordered scans.

To repeat, check out the pinned Boost tree recursively under `sources/`.
Make its module include paths available to g++ (13.3.0, -std=c++17 -O2).
For the second pass place the standalone Algorithm include directory first.
Run `pixi run build` then use `pixi run mojo run -I build` for the Mojo driver.
Keep separate inputs and outputs. In both drivers use these steps.

1. For n from 0 through 7, enumerate codes 0 through 3^n − 1 in order.
   Decode n ternary digits least significant first and subtract one per digit.
2. Run both integer sums with seed 9. Use Boost's iterator overloads with
   std::plus<int> after the seed for exclusive and before it for inclusive.
   Use `exclusive_scan[IntSum]` and `inclusive_scan[IntSum]` on a span in Mojo.
3. Print the two lengths, then one pair per index, exclusive first, decimal
   with one space between columns and LF after each row. Diff complete outputs.

Both revisions and the packaged library on Mojo 1.3.0 (421b1046) matched
byte for byte across 3,280 vectors and 24,604 lines. SHA-256 was
`e61b1ebaf632bacb8dc5f35d4ee2c2b894e7aedafc4ffa7cede9fb5318891b98`.
The native suite separately checks order, ownership, subspans and extrema.

### Extended integer scan replay

On both Linux x86-64 hosts repeat the two revisions and protocol above
with the [optimized build settings](algorithm-benchmarks.md#protocol).
The original stream retained its digest. Append two more vectors of
length 65539. For seed −1 repeat [INT64_MAX, 1, −INT64_MAX, −1] and for
seed 1 repeat [INT64_MIN, −1, INT64_MAX, 2], truncating each repetition
sequence to length. Use signed 128-bit input, seed, addition and output
storage in Boost for these vectors. Check representability before printing
as signed 64-bit decimal. Mojo emits target-width results after comparing
with width one. Both revisions and both Mojo executables produced the same
155684 lines, SHA-256
`65d23b0e1cbd118cf76eba7ae3db0c66fd466e40324a04df52afc4ecf6e6c74d`.

## Shared sources for the CPU algorithms

The [superproject](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
at HEAD `0a88d6c4156283adb7e9333321bae8c9824a443c` on 2026-12-21 pins
the modules and their dependencies. Check it out in `sources/boost` and
initialize its submodules at their gitlinks. Preserve LICENSE_1_0.txt
(Boost Software License 1.0) and all module notices. Add the module include
directories to the compiler search path and inspect the `-MD` dependency
manifest for unintended system Boost headers. For scans also put the
standalone Algorithm revision first in the second run. Harnesses stay
under `sources/<component>/`, Mojo trace drivers under
`experiments/<component>/tests/` and outputs under `profiling/<component>/`.
Use `pixi run --locked build`, then `pixi run --locked mojo build -O3 -I build`
on the trace driver. Compare full streams with `cmp` unless specified.
[Timing protocol and results](algorithm-benchmarks.md) are separate.

Inspect the [Mojo 1.3.0 sources](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
at tag `mojo/v1.3.0`, revision `10bc34d0f7556a865a901890a862fc7d1e4fe06b`,
under `sources/` with Apache 2.0 with LLVM Exceptions notices. Paths here
are relative to `Mojo/stdlib/std/`. For scans inspect `algorithm/__init__.mojo`,
`builtin/sort.mojo`, `collections/{list,span}.mojo`, `simd.mojo` (Int and
UInt scalar aliases, lane shifts), `memory/unsafe.mojo` (equal-bitwidth
bitcast) and `sys/info.mojo` (target widths). The pinned package ships
compiled `std.mojoc`. The native tests run without any source checkouts.

## Boost.Sort integer keys

Use the [shared sources](#shared-sources-for-the-cpu-algorithms).
[Sort efabef7d](https://github.com/boostorg/sort/tree/efabef7d89b81f6ce6bf84c143942d672b49dea1)
is the superproject gitlink, under Boost Software License 1.0.
Inspect `include/boost/sort/spreadsort/{integer_sort,detail/integer_sort}.hpp`
and `include/boost/sort/flat_stable_sort/flat_stable_sort.hpp`. The pinned
Mojo sources include `builtin/sort.mojo`, `collections/span.mojo`,
`memory/{pointer,alloc}.mojo` and `runtime/{__init__,_asyncrt}.mojo`.
Use the locked package and [benchmark configuration](algorithm-benchmarks.md#protocol).

For n = 0, 1, 7, 31, 32, 33, 255, 256, 257, 1000, 4099, 65539, in that order,
run modes 0 through 7. Reset the shared generator for each and form rows of
two UInt32 fields, the raw key and zero-based original row ID i. Use the high
32 bits of each draw as x. The modes use, respectively, x, x when i mod 23
is zero and zero elsewhere, floor(i/4), floor((n−i)/3), 123, x mod 5,
i XOR 1, and cycling [0, 2147483647, 2147483648, 4294967295, 1, 2147483649].
Run each case first unsigned (s=0), then with keys bitcast to signed (s=1).

Print `n mode s` and then n rows `stable_raw_key stable_id other_raw_key`
in decimal with single spaces and LF. Use `boost::sort::flat_stable_sort`
with a key comparator and `boost::sort::spreadsort::integer_sort` with
right-shift and comparator overloads on separate copies. Normalize signed
keys for both by XOR with 0x80000000 before comparison or shifting. Validate
the latter's ID permutation and original key per ID before discarding its
unspecified tie order. In Mojo use the projected and plain `integer_sort`
overloads, printing original bit patterns in both cases. Empty cases emit
the header alone. The comparison covers stability only for flat stable sort.

Both hosts produced 1,144,352 identical lines per implementation, SHA-256
`5aaca995571a5e4a5cf8ffa95f86b9ea7051f45071f8680d8489f00365fa40ee`.
For a separate nested-runtime check against the package, schedule four
outer tasks with a TaskGroup. Each sorts 524303 Int32 values (i−j for
task i and input index j) with a budget of two and checks every sorted
value. Join the four tasks. Repeat four times with CPU affinities 3, 2–3
and 0–3. Both hosts completed all cases.

## Boost.Accumulators streaming moments

Use the [shared sources](#shared-sources-for-the-cpu-algorithms) with
[Accumulators 6bd97b38](https://github.com/boostorg/accumulators/tree/6bd97b3843f3488af28c18aa9d0f06275b6c6c75)
at the superproject gitlink under Boost Software License 1.0.
Inspect `include/boost/accumulators/accumulators.hpp` and
`statistics/{stats,count,mean,variance}.hpp` under that header's directory.
For Mojo inspect `algorithm/__init__.mojo`, `collections/list.mojo`,
`utils/numerics.mojo`, `simd.mojo` and the duration-specific utilities
in `benchmark/benchmark.mojo`. List length and SIMD reductions overlap
partly. There is no equivalent general streaming summary in those sources.
Use `--fp-mode contract=off` for the native trace and timer.

In namespace `boost::accumulators`, start a fresh
`accumulator_set<double, stats<tag::count, tag::immediate_mean, tag::variance>>`
and call it once per observation. The immediate variance implementation
computes (n−1)/n times the previous variance plus (x−new_mean)²/(n−1)
for n > 1, starting at zero. This is population variance by the centered
moment identity. Multiply by n and divide by n−1 for the sample result.
Skip undefined queries. Boost's lazy second-moment policy is excluded.

For each n from 0 through 257, then 4099, 65539 and 1048579, run modes
0 through 5 in order. Reset the [shared generator](algorithm-benchmarks.md#protocol)
on every case. Let z be the high byte minus 128 and i the zero-based
position. Use respectively 2(i mod 8)−7, z, 10¹²+z/4096, z/2⁴⁰, 10¹²
and a first value of −19 followed by sevens. Use Float64 throughout.

Emit one line per case. Encode floating results as the unsigned decimal
UInt64 bits of a binary64, substituting zero for undefined queries.
Separate all fields by single spaces. A result group is count, mean,
population variance, sample variance. The Boost line contains n, mode
and its result group. The Mojo line contains n, mode, radius, model
mean and both model variances from the [two-pass check](statistics.md#checks-and-numerical-limits).
Then emit five result groups and one trailing space before LF. The groups
are ordered bulk, left-folded partitions, and bulk widths 2, 4 and 8.
A partition beginning at j has min(1+j mod 23, n−j) observations and uses
ordered bulk. Start at zero and advance by the partition length.

Decode all fields and compare with the two-pass model. Assert exact
counts, finite results, nonnegative variances and the documented
tolerances. For Boost on mode 2 record numerical differences without
enforcing the translated-coordinate tolerance. The large offset exposes
rounding in the update of its absolute mean. Independent partitions and
SIMD order are specific to Kiln. Both platforms agreed byte for byte
within each implementation on all 1566 lines.

SHA-256 of the native stream is
`a8cfd418b84040de99b1f1180ef4888e51e157c637b6572c702de11612b1b6eb`
and of Boost
`3a1c0edfec4dc0dc855e3d0eb4712b7ae09137bbdd8d62eb7824e873d1ccb8d4`.
The table gives maximum absolute differences from the model on mode 2
and the largest relative difference for either variance with nonzero
reference. Last column uses the remaining five modes.

| Implementation | Mean | Population | Sample | Relative, shifted | Relative, others |
|---|---:|---:|---:|---:|---:|
| Ordered | 0 | 1.37e-17 | 1.37e-17 | 4.20e-14 | 4.20e-14 |
| Merged | 0 | 1.53e-17 | 1.53e-17 | 4.70e-14 | 4.70e-14 |
| Width 2 | 0 | 7.59e-18 | 7.59e-18 | 2.33e-14 | 3.20e-14 |
| Width 4 | 0 | 1.08e-18 | 1.08e-18 | 3.33e-15 | 3.78e-14 |
| Width 8 | 0 | 5.96e-19 | 5.96e-19 | 1.83e-15 | 6.56e-15 |
| Boost | 8.54e-4 | 3.04e-6 | 3.09e-6 | 8.52e-3 | 1.96e-13 |

All versions agreed exactly on constant streams. On mode 3 the worst
absolute difference for either variance across all implementations was
2.12e-34. The model also rounds, so these discrepancies measure agreement
with that model.

## Boost.Range sorted bounds

Use the [shared sources](#shared-sources-for-the-cpu-algorithms).
[Range 7481e429](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
is the superproject gitlink, under Boost Software License 1.0.
Inspect `include/boost/range/algorithm/{lower_bound,upper_bound,equal_range}.hpp`
and `include/boost/range/iterator_range.hpp`. These Boost wrappers
delegate to the corresponding C++ standard algorithms. The C++ compiler
and standard library therefore affect [timings](algorithm-benchmarks.md#sorted-bounds).
The pinned Mojo sources are `collections/span.mojo` (especially
`binary_search_by`) and `builtin/comparable.mojo`.

For n = 0, 1, 2, 3, 7, 8, 15, 16, 17, 31, 32, 33, 255, 257, 4099,
65539, 1048579 run modes 0…3. For each, run ascending then descending.
Use events with two signed 64-bit integers (timestamp and input index i).
For ascending use j=i and for descending j=n−1−i. Timestamp functions
in order, using floor division, are as follows.

1. 2(j−floor(n/2)).
2. Constant 7.
3. 2(floor(j/5)−floor(n/10)).
4. Int.min if j=0, else Int.max if j=n−1, else 2(floor(j/3)−floor(n/6)).

Prepend and append guard rows (99,−1) and (−99,−2). Search only the
interior n records via a slice and `boost::make_iterator_range`.
Query Int.min, Int.min+1, −1, 0, 1, 7, Int.max−1 and Int.max. Reset
the [generator](algorithm-benchmarks.md#protocol) for each ordered table
and add 1024 probes. Use the timestamp at high32(draw) mod n, or zero
for empty data. On odd zero-based probe numbers among these 1024, add
one unless at Int.max, in which case subtract one.

Use a projected Mojo key and captured order. Give Boost.Range a comparator
with both (event, integer) and (integer, event) directions using timestamps.
Print eight signed decimal fields separated by one space and terminated
by LF. Emit n, mode, descending flag (0/1), query, lower and upper offsets,
then both equal_range offsets. Subtract the range begin iterator in C++.
Check both ways of obtaining the boundaries on each side. All four
streams matched on 140352 lines, SHA-256
`fd3026b4e67869355c2aaeb323b0065f8f4b50b48b9a280f432662be00efb119`.

## Boost.Range selection

Use the [shared sources](#shared-sources-for-the-cpu-algorithms) and
[Range 7481e429](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
at the superproject gitlink under Boost Software License 1.0.
Inspect `include/boost/range/algorithm/{nth_element,partial_sort}.hpp`
and `include/boost/range/iterator_range.hpp`. Both algorithms use the
corresponding C++ standard algorithms on the underlying iterators.
Pinned Mojo sources include `builtin/sort.mojo` (including `partition`),
`collections/span.mojo`, `memory/pointer.mojo`, `simd.mojo` and
`sys/intrinsics.mojo` (compressed stores). Use the
[benchmark protocol](algorithm-benchmarks.md#selection).

Form rows of two signed 64-bit integers, key and zero-based original row
ID i. For n = 0, 1, 2, 7, 15, 16, 17, 31, 32, 33, 127, 255, 257, 1000,
4099, 65539, in order, use modes 0 through 6. The key definitions match
`_input` in [the native tests](../tests/test_selection.mojo).
Use integer floor division and h=floor(n/2).

* Modes 0–4 use i, n−i, min(i,n−1−i), i mod 13 and zero.
* Mode 5 uses i+1 at even i<h and h+i at odd i<h, then 2(i−h+1).
* Mode 6 uses the high 32 bits of each draw minus 2³¹. Reset the
  shared generator for each new list.

For each mode run ascending then descending on the same input. Vary k
from zero through n inclusive. For n>33 retain only k = 0, 1, floor(n/3),
h, n−1 and n. Use fresh copies. For k>0 compare rank k−1 between Mojo
`nth_element` and `boost::range::nth_element` with iterator begin+k−1.
For every k compare the complete ordered prefix from
`smallest_k[sorted=True]` with `boost::range::partial_sort` at begin+k.
Compare just the key, using a captured ordering and projected Mojo field.

Before emitting each case verify unique in-range IDs, their original
keys, both partition inequalities and prefix ordering. Tie IDs and
partition layout are unspecified. Print n, mode, descending flag (0/1),
k and the ranked key (zero placeholder for k=0) separated by single spaces
on one line, followed by the k ordered prefix keys, one per line. Use
signed decimal and LF. The four traces agreed exactly on 2858422 lines,
SHA-256 `2b8c8c0b005f541deead95508ad76614883f813d1f82d6f7086add09d4053b1c`.

## Boost.Range sorted sets

Use [shared sources](#shared-sources-for-the-cpu-algorithms) and the
[Range gitlink 7481e429b023655a6e77799d5f2cf4788145d494](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
under Boost Software License 1.0. Inspect
`include/boost/range/algorithm/set_algorithm.hpp` and
`include/boost/range/iterator_range.hpp`. These wrappers forward to the
corresponding C++ standard algorithms. Use `boost::make_iterator_range`,
a comparator on keys alone and `std::back_inserter` into a fresh vector.
Pinned Mojo sources include `collections/{list,span,set,dict}.mojo`,
`builtin/sort.mojo` and `memory/arc_pointer.mojo`.
Use the [timing protocol](algorithm-benchmarks.md#sorted-sets).

Recreate the `sorted_sets` trace as follows. Iterate n then m over
0, 1, 2, 7, 8, 9, 15, 16, 17, 31, 32, 33, 257, 4099, 32771.
If max(n,m)>33 keep only equal lengths or min(n,m)=17. For modes 0
through 5 run ascending then descending. Side t=0 has length n,
side t=1 length m. For length h, index i from 0 to h−1, generate keys
with integer floor division and the shared wrapping generator.

| Mode | Key |
|---|---|
| 0 | 2i+t |
| 1 | i |
| 2 | 0 |
| 3 | floor(i/(7+2t)) |
| 4 | high32(draw) mod 257 minus 128, seed 20261221+t per side, then sort the keys |
| 5 | floor(65536i/h) |

Reverse keys for descending before assigning tag i+1 on the left,
−i−1 on the right. Use signed 64-bit fields. Pad with (777,0) and
(−777,0), passing only the interior rows to each operation. In order
run union (0), intersection (1), galloping intersection (4, repeat
ordinary intersection in Boost), difference (2) and symmetric difference
(3). Use the four corresponding `boost::range::set_*` names. Emit n, m,
mode, descending flag (0 or 1), operation code and output length on one
line, then one line per output row giving key and tag. Use single spaces,
decimal integers and LF. Full sequences including all payloads matched
on Intel and AMD, 3873780 lines per implementation and host, SHA-256
`9e58e143dff5c1ed3b1df72f6e92194249cde46c7fe925bbe43d287c6d9e6d72`.

## Boost.Algorithm Horspool

Use the [shared sources](#shared-sources-for-the-cpu-algorithms) and
[Algorithm b2ce2859f938e076e39bd35b22cab10c24d9a235](https://github.com/boostorg/algorithm/tree/b2ce2859f938e076e39bd35b22cab10c24d9a235)
under Boost Software License 1.0. Inspect
`include/boost/algorithm/searching/boyer_moore_horspool.hpp` and
`detail/bm_traits.hpp` alongside it. Use unsigned char vectors and
`boost::algorithm::boyer_moore_horspool` on const iterators. Keep the
pattern alive. Search [begin+i,end), report i for an empty pattern
even if both iterators equal end, −1 for nonempty misses and otherwise
subtract the original begin. Inspect pinned Mojo
`collections/string/string_span.mojo` (find and _memmem),
`collections/{span,list}.mojo` and `simd.mojo`.
Use the [benchmark protocol](algorithm-benchmarks.md#horspool).

For the `horspool` trace iterate m=0..5, pattern mask x=0..2^m−1,
n=0..7, corpus mask y=0..2^n−1, then start i=0..n in that order.
Byte j is 255 times bit j, low bit first. Next use n=8193 and m in
1,2,7,16,31,32,33,64,65,255,256,257,513. For each m run modes
0 through 3. In modes 0 and 1 reset the shared generator and take the
high byte of each draw for n corpus then m pattern bytes. In 2 and 3
fill both with 97 and set pattern byte zero to 98. In odd modes replace
the corpus suffix by the pattern. Use starts 0,1,7,n−m,n−m+1,n,
including repeats. Verify widths 32 and 64 against scalar. Emit n, m,
i and the normalized scalar result as decimal integers separated by
single spaces and terminated by LF. Both implementations on both hosts
agreed on 113271 lines, SHA-256
`2a5572d0c27330c457845e1de8b693d2577cdc825515b3a1cc8df16011d339b7`.

## Boost.Endian integer fields

Use [shared sources](#shared-sources-for-the-cpu-algorithms) with
[Endian 4bffdf3defc2836409e72622066a40d8396088ae](https://github.com/boostorg/endian/tree/4bffdf3defc2836409e72622066a40d8396088ae)
under Boost Software License 1.0. Inspect
`include/boost/endian/conversion.hpp` and
`include/boost/endian/detail/{order,endian_load,endian_store,endian_reverse}.hpp`.
Use `boost::endian::endian_load<T,N,O>` and `endian_store<T,N,O>` on
unsigned char pointers. Restrict comparisons to complete fields and
representable values. The native tests separately verify Kiln's offset,
truncation and range errors. Inspect the pinned Mojo sources
`sys/info.mojo`, `simd.mojo`, `bit/bit.mojo`,
`memory/{pointer,unsafe}.mojo` and `collections/span.mojo`.
Use the [timing protocol](algorithm-benchmarks.md#integer-fields).

For the `endian` trace run little then big endian. In each order use
unsigned then signed for each width 16, 32, 64, 24 in that order. Use
32-bit scalars for 24-bit wire fields. Reset the shared generator for
each combination. For k=0..4095 set p=k mod 65. In an array of p+N+1
bytes initialized to 90, fill N=bits/8 bytes beginning at p with the high
byte of each successive draw. Always advance N times. Override those bytes
for k=0..3 with repeated 0, 255, 170 or 85 respectively. For k=4 or 5
use all zeros except 128 at the first or last position respectively.

Load at p and store that scalar at p+1 in a fresh p+N+2 byte array
initialized to 90. Pack each input and output field independently as
an unsigned number in big-endian byte order for display. Emit bits,
big-endian flag (0/1), p, loaded value in its signedness, packed input,
packed output and destination guards at p and p+N+1. Use decimal fields
separated by single spaces and LF. The four files matched on 65536 lines,
SHA-256 `b1400d11ed94b2695fa17b00dadb4cf7f8b885b7bfe6a71a0395ff41be5e63ff`.

## Horizon comparisons on blue0

On 2026-12-22 and again on 2026-12-23,
`git ls-remote https://github.com/boostorg/boost.git HEAD`
resolved to [0a88d6c4156283adb7e9333321bae8c9824a443c](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c).
Use its gitlinks as in [shared sources](#shared-sources-for-the-cpu-algorithms).
Keep the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/0a88d6c4156283adb7e9333321bae8c9824a443c/LICENSE_1_0.txt)
and all notices with the checkouts. Verify `git submodule status` and
the dependency manifests. No headers from a system Boost installation
participate. The following entries refer to those exact module revisions
and the Mojo 1.3.0 stdlib source pin above. Header names are relative to
the module's `include/boost/` directory.

| Module | Gitlink |
|---|---|
| [Range](https://github.com/boostorg/range) | `7481e429b023655a6e77799d5f2cf4788145d494` |
| [Algorithm](https://github.com/boostorg/algorithm) | `b2ce2859f938e076e39bd35b22cab10c24d9a235` |
| [Charconv](https://github.com/boostorg/charconv) | `cca644c37d2b1d39e347fbea0766d0e328d4a6f5` |
| [Endian](https://github.com/boostorg/endian) | `4bffdf3defc2836409e72622066a40d8396088ae` |
| [UUID](https://github.com/boostorg/uuid) | `c540c88833d72ef2e2ae4448471e5e5e9e7774a9` |
| [JSON](https://github.com/boostorg/json) | `053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a` |
| [Compat](https://github.com/boostorg/compat) | `8af5736633c325fc48720859ce4791c8304fae71` |
| [URL](https://github.com/boostorg/url) | `3940acdb76ac3ad525aab7bb530477fa916e0ff7` |
| [Date_Time](https://github.com/boostorg/date_time) | `6248d64ed94916e446c83a038e8c8208ebb262ee` |
| [Math](https://github.com/boostorg/math) | `4786dccb6968cc60996879e6eefd19bcc8ad0f10` |
| [Multiprecision](https://github.com/boostorg/multiprecision) | `a585504efa59a27ab9c1a2d4f1daca6b152f6588` |
| [uBLAS](https://github.com/boostorg/ublas) | `212d9b43ad02080bb5a5d8729fcbc2e281516708` |
| [Odeint](https://github.com/boostorg/odeint) | `485a46baa908df8569756ae80d72b0861427788c` |
| [Heap](https://github.com/boostorg/heap) | `a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1` |
| [Graph](https://github.com/boostorg/graph) | `fca983ec9ddb07bfc89c8da391757e09ca95bdfd` |
| [PropertyMap](https://github.com/boostorg/property_map) | `e50f16089854fe0a987f8b10d65c19e69021ff78` |
| [Locale](https://github.com/boostorg/locale) | `699822701b1ddadb020f153a3effca2cfc3b49d3` |
| [PropertyTree](https://github.com/boostorg/property_tree) | `7a7b02b09d38c542ff84d10c14eafdabc21105f1` |
| [Unordered](https://github.com/boostorg/unordered) | `636164f1357cf217374313820a457c31b50fcfc7` |
| [Random](https://github.com/boostorg/random) | `edf1d832230b608ab633d9e0756469a309430b68` |
| [Sort](https://github.com/boostorg/sort) | `efabef7d89b81f6ce6bf84c143942d672b49dea1` |
| [GIL](https://github.com/boostorg/gil) | `9f4045a3cd8925cb66079cb38ef56584927ad1e2` |
| [STLInterfaces](https://github.com/boostorg/stl_interfaces) | `48375e95648bed776a2f6d34148185daf2cdce96` |
| [Regex](https://github.com/boostorg/regex) | `a640597d6e118bf76ca2067b629fa1336f58409a` |

For each ID use a separate executable in ignored comparison space. Rebuild
the native trace against a [clean package](horizon.md#verification-method)
with `mojo build -O3 --fp-mode contract=off -I build`. Build the external
runner with g++ 16.2.1 on Intel and 13.3.0 on AMD, `-std=c++17 -O3
-ffp-contract=off -fno-strict-aliasing -MD`, the gitlink include paths and
`-march=x86-64-v3` on Intel or `-march=x86-64-v4` on AMD. Keep adapters in
`sources/horizon/ID.cpp`, native fixtures in `experiments/horizon/tests/ID.mojo`
and complete streams under `profiling/ID/{intel,amd}`. Compare full outputs
with `cmp` on each machine and across machines unless a numerical rule is
specified. Decimal integer fields use single spaces and LF line endings.
A displayed list uses square brackets and comma-space separators. Run
timings separately using the [CPU protocol](algorithm-benchmarks.md#protocol).

### C01 · Rotation

Inspect `range/algorithm/rotate.hpp` and `range/iterator_range.hpp`. The
Range operation delegates to the C++ standard algorithm, so the C++
toolchain matters. For n = 0…257, then p = 0…n, start fresh with −1,
the n signed 64-bit values (19i + 7n) mod 31 for i = 0…n−1, and −2.
Use `boost::make_iterator_range` over the interior and pass begin+p to
`boost::range::rotate`. Emit n, p and the entire list including both guards.
Compare 33,411 lines. Check invalid pivots and noncopyable values only in
the native tests. See [the bound and test model](range-operations.md).

For timing, reproduce [the native driver](../benchmarks/range_operations.mojo)
with the same inputs, preflight, batches, checksums and two warmups.
Use seven `steady_clock` samples, with an optimizer barrier on the pivot
and mutated storage. Restore each batch before timing.

### C02 · Permutations

The Range header `range/algorithm/permutation.hpp` delegates to the C++
standard library. For length n = 0…7, enumerate integers 0…3ⁿ−1 and
expand each into n signed 64-bit ternary digits, least significant
first. Apply `boost::range::next_permutation` then `prev_permutation`
to separate fresh copies. Repeat with `std::greater`. Emit length,
integer, operation number 0…3, Boolean as 0 or 1, and all resulting
digits. Compare 13,120 lines. Equivalence by projection and the exact
call budget are additional native checks.

Time pairs of next and previous under the default ordering with the
same three deterministic inputs per length as the [driver](../benchmarks/range_operations.mojo).
Use fresh compiler barriers before each step and keep the result live
before undoing. Check both flags, the intermediate arrangement and
restoration outside timing. The checksum adds the two flags, last
intermediate key and first restored key.

### C03 · Mismatch

Use `boost::algorithm::mismatch` from `algorithm/cxx14/mismatch.hpp`
with both end iterators. Emit the first offset or −1 on simultaneous
exhaustion. For equal lengths repeat in reverse and convert distance
d to n−1−d. For unequal lengths supply max(m,n)−1 as the second field
in the adapter. Boost has no corresponding last-mismatch rule for that
case. The native zipped index model covers it separately.

Compare 49,540 pairs, one per line. Loop over m = 0…6, m-bit words in
increasing order, n = 0…6 and n-bit words likewise. Expand to UInt8
digits least significant first. Then for n = 0…257 compare windows of n
copies of 127 at offsets 1 and 3. Change the second window to 128 at
each index in turn, restoring it before the next case. Finish each
length with an equal pair. Verify both scalar and native vector widths.

For timing, fill both windows at the same offsets with (17i+97) mod 256.
Use equal bytes, flip the low bit at both ends or flip only at ⌊n/2⌋.
Apply barriers to both inputs before each forward and reverse pair.
Use [the same batching and checks](range-operations.md#mismatch-measurements).

### C04 · Extrema

Use `boost::first_min_last_max_element` from
`algorithm/minmax_element.hpp` with natural order and with
`std::greater`. For n = 0…9 use the same ternary encodings as
[C02](#c02--permutations), subtracting one from each digit. Emit
length, encoding, then the two zero-based indices for each comparator,
with (−1, −1) for empty. Compare all 29,524 rows. Boost can use fewer
comparisons for some odd inputs. Only the native tests impose the
exact pairwise count.

For timing, reproduce the [driver](../benchmarks/range_operations.mojo)
with signed 64-bit values. Use constant 7, increasing i, decreasing n−i,
and the high byte after each update of the unsigned 64-bit generator
starting at 20261222, multiplying by 6364136223846793005 and adding
1442695040888963407 modulo 2⁶⁴. Validate against two scans and consume
three times the low index plus the high index after every call.

### C05 · Shortest repair

This is a partial comparison. Inspect
`algorithm/cxx11/is_sorted.hpp`, Range's `range/algorithm/stable_sort.hpp`
and `range/iterator_range.hpp`. Boost supplies the sort and sortedness
predicate. No dedicated shortest-repair operation was identified.
Use the C04 encodings for n = 0…8. For each code, test ascending and
descending order on fresh data. Try all subranges in order of length
then starting position. Apply `boost::range::stable_sort` to a copy's
subrange and stop at the first whole sequence satisfying
`boost::algorithm::is_sorted`. Emit length, code, order (0 ascending),
start, end and the full repaired list. Compare 19,682 rows including
both bounds. In Mojo, use the library result and the pinned stable
sort. Cross-check native width against scalar for ascending integers.
The exhaustive adapter serves only to check correctness. Its work
does not match the [timed search](sorted-operations.md#repair-measurements).

### C06 · Rank intervals

Inspect `algorithm/sort_subrange.hpp`. The external algorithm delegates
to C++ selection and partial sorting. For C04's ternary encodings of
lengths 0…7, loop over ascending then descending order, start 0…n then
end start…n. Pass iterators to `boost::algorithm::sort_subrange` on a
fresh copy. Require unchanged input for an empty request. For nonempty
requests, compare each requested key with its fully sorted rank. Bound
the prefix and suffix by the two selected extrema and validate the
whole multiset with a full sort. Use Boost.Range stable sort on the
external side and pinned stable sort in Mojo. Emit n, code, order,
start, end and the requested list of keys. Compare 211,592 lines.
Unselected positions and identity among tied keys are unspecified.
Native tagged tests additionally validate identity preservation.

Match [the driver](../benchmarks/sorted_operations.mojo) for timing,
using the C04 unsigned generator's high 16 bits for random integers
or high two bits for ties. For each shape, restore fresh rows outside
the timed batch. Check each whole row as above before sampling.
Consume the first selected key plus three times the last.
The default comparison is ascending in these runs.

### C07 · Gather

Use `boost::algorithm::gather` from `algorithm/gather.hpp`, which
delegates to two C++ stable partitions. For n = 0…10, loop over masks
0…2ⁿ−1 and then pivots 0…n. Set the i-th integer to 2i plus mask bit
i. Select odd values. Emit length, mask, pivot, both returned iterator
offsets and the full result on each of 20,481 lines. Only Mojo checks
invalid pivots, predicate visit order and move-only destruction.

For [timing](sorted-operations.md#gather-measurements), keep the same
integer encoding. Use a constant low bit, the parity of the flat source
index across rows, or the high bit of the C04 generator seeded once
per workload. Check three filtered lists before timing. Match the
[driver's](../benchmarks/sorted_operations.mojo) batches and sum
3lo + hi + value at index ⌊n/2⌋ for consumption.

### C08 · Stable merge

Use `boost::range::stable_sort` and `boost::range::inplace_merge` in
`range/algorithm/{stable_sort,inplace_merge}.hpp` with
`range/iterator_range.hpp`. These wrap the corresponding standard
algorithms. For each n = 0…8 and each ternary word (low trit first),
visit pivots 0…n, then ascending and descending order. Attach the
original index to each key. Stably sort each run separately, merge
by key, and emit n, code, pivot, reversed flag and all indices.
All 167,306 lines agreed on each host. Pivot validation, payload
destruction and the exact scratch bound are native checks only.

For [timing](sorted-operations.md#merge-measurements), add 7 times the
row number modulo 17 (modulo before multiplication) to every key. Use
global indices for joined keys. With local run index j, use 2j+1 on
the left and 2j on the right for interleaving, ⌊j/4⌋ for ties, or j
plus the right length on the left and j on the right for blocks.
Split at ⌊n/2⌋ except at 1 and n−1 for the skewed cases. Sum first,
middle and last values. C++ scratch allocation is implementation
dependent.

### C09 · ASCII case conversion

Use `boost::algorithm::to_lower`, `to_upper` and their `_copy`
variants from `algorithm/string/case_conv.hpp` with
`std::locale::classic()`, always passing ranges with explicit lengths.
For n = 0…257, input byte i is (47i+n) mod 256. Assert that copies and
mutations agree, then emit n and both lists as unsigned integers.
All 258 rows agreed per host.

For [timing](text-operations.md#case-conversion-measurements), insert
a guard 177 before each row r and use `boost::make_iterator_range`
to skip it. Take the top byte of the C04 generator seeded with
20261222 once per workload for lowercase, and 32+(i+r) mod 95 for
uppercase. Use a reserved `std::string` and back inserter for copies.
Check the full transformation by independent byte intervals first.

### C10 · Byte join

Use `boost::algorithm::join` from `algorithm/string/join.hpp` with
a vector of strings and an explicit-length string separator. Visit
f = 0…6, every ternary code in order, and three gap codes. Low trits
first, fields are [], [0] or [255,0,65], separators [], [0] or
[255,45,0]. Emit f, code, gap code and unsigned output bytes.
All 3,279 outputs agreed per host. Native tests cover arithmetic
overflow, capacity and borrowed input.

For [timing](text-operations.md#join-measurements), fill field i at
position j with (17i+31j) mod 256 and separator position j with
7j mod 256. Use the same lengths, iteration counts and consumption
as the native driver. Compare the entire output with direct
concatenation before timing.

### C11 · Chunk matching

Use `boost::algorithm::find_iterator` and `first_finder` in
`algorithm/string/{find_iterator,finder}.hpp`. For pattern length m
= 1…4, code p = 0…2ᵐ−1, text length n = 0…9, and code c = 0…2ⁿ−1,
expand low bits first to unsigned bytes. Match on the concatenated
text and restart the iterator one byte past each **start**, since
ordinary increments skip overlaps. Feed Mojo chunks of width
1+((p+c) mod 4). Emit m, p, n, c and all positions. The 30,690
rows agree on both hosts. This comparison checks final offsets.
Empty patterns, storage reuse and incremental state are native checks.
There is no matched Boost streaming timing here.

### C12 · ASCII edges

Use `boost::algorithm::istarts_with` and `iends_with` in
`algorithm/string/predicate.hpp` with the classic locale. Compare the
two Boolean results as 0 or 1 for each single-byte pair, data outermost.
Then build 259 bytes with entry i = 47i mod 256. Take the first n bytes
for n = 0…258, and queries of length m = 0…n+1 starting at 0 and
max(0,n−m) in the backing sequence. Lowercase ASCII letters in each
query. Check 133,394 Boolean pairs against target-width Mojo per host.

For [timing](text-operations.md#edge-measurements), in row r add
(i+7r) mod 26 to 65 for data and 97 for queries. Pad the untested
end of the data by one byte 255. Alternate the specified mismatches
and use explicit iterator ranges. Check every Boolean before
accumulating the number of matches.

### C13 · Decimal parsing

Use `boost::charconv::from_chars` (double, general format) from
`charconv/from_chars.hpp`. Compile the module's `src/from_chars.cpp`
in the external translation unit. Inspect `src/from_chars_float_impl.hpp`
and `charconv/detail/fast_float/` for the upstream floating paths.
Pass explicit ends. Emit `ok`, consumed bytes and unsigned Float64 bits,
or `range` and consumed bytes, or `invalid` after checking zero consumed.
Skip nonfinite spellings since the domains differ. First visit

`""`, `"+"`, `"."`, `"-."`, `" 0"`, `"+1"`, `"-.125E+2|"`, `"1e-"`, `"2.E+x"`,
`"00.25E1e2"`, `".1.2"`, `"0x10"`, `"-0.00e999999999999999999999999999"`,
`"-.0"`, `"-0e-000"`, `"1e309"`, `"-1.7976931348623159e308"`, `"1e-324"`,
`"-2.47e-324"`, `"1e-99999999999999999999"`, `"2e18446744073709551616"`,
`"1.7976931348623157e308"`, `"1.7976931348623158e308"`, `"2.4703282292062328e-324"`,
`"-5e-324"`, `"2.2250738585072014e-308"`, `"1.00000000000000011102230246251565404236316680908203125"`.

Next take 32,768 outputs of the C04 word generator, seed 20261222.
For i from zero, prepend minus on odd rows and append `e`, the signed
decimal exponent ((71i) mod 660) − 350 and `,x` to the unsigned decimal
word. Finally emit the [timing fixtures](decimal.md#parsing-measurements)
in size order, compact then wide. At each size and distribution reset
the generator. For rows r = 0…63, use minus on odd rows. Consume a
fresh high byte k per digit. Start with 1+(k mod 9) and use k mod 10
thereafter. Insert a point after the first digit if there are more.
Append `e` and ((13r) mod 11) − 5 or ((179r) mod 541) − 270. All
34,075 rows agreed per host. The benchmark consumes result bits and
the input pointer difference, excluding string generation.

### C14 · Shortest decimals

Use `boost::charconv::to_chars` with scientific format and unspecified
precision from `charconv/to_chars.hpp`. Compile the module's
`src/to_chars.cpp` in the external translation unit. Inspect
`src/to_chars_float_impl.hpp`. Remove the point, adjust the power for
fraction places and trailing zeros, and choose the
[shorter notation](decimal.md#c14--shortest-round-trips). Preserve the
sign of zero. Compare unsigned binary64 bits and complete normalized
text. Check native output by C13 and pinned `atof` as well. Boost
general format has additional fixed-integer choices, hence the explicit
scientific overload. Nonfinite rejections are native only.

For biased exponent f = 0…2046 and each sign, start with the unsigned
magnitude f × 2^52. Emit its predecessor if positive, itself and its
successor. Add both signed maximum finite values and the finite words
from 65,536 C04 generator steps seeded with 20261222. Then include
all [timing fixtures](decimal.md#formatting-measurements). All 82,988
rows matched on both machines.

Reset the generator per workload. For batches of 16 then 1,024 words,
use each of these distributions in order.

* High 32 bits modulo 10,000,001 minus 5,000,000.
* The same quantity divided by 16.
* Original sign and fraction with biased exponent 1021.
* Original sign and fraction with low bit set and exponent zero.
* Whole word, flipping the low exponent bit if exponent is 2047.

Include conversion of Boost's scientific spelling and ownership of the
normalized string in the timings.

### C15 · Record fields

Use the signed and unsigned `load_` and `store_` functions from
`endian/conversion.hpp`. The external adapter uses a growing byte
vector for staged publication, validates bounds and models a read
with no public update before success. Boost covers individual integer
operations only. For n = 0…257 and r = 0, 1, 1999, 2000, 2047, write

* big-endian UInt16 17r+42,
* little-endian signed 24-bit r−2000,
* big-endian UInt64 5,000,000,000r+34,
* little-endian UInt32 n, bytes (7i+3) mod 256 for i = 0…n−1,
* big-endian UInt16 0x55cc.

Use guard 239 at both ends. Emit n, r, the sum of tag, signed field,
low 24 key bits, n, middle payload byte if present and trailer, then
the entire guarded row. At each cut 0…n+18 verify rejection and
unchanged destination before emitting n, r, cut and `rollback`. Mojo
also checks the offset. All 191,565 lines agreed on each host.

For [timing](records.md#record-measurements), start r at zero in each
batch. Consume the same read sum, or on publication the width plus
the second and last bytes. Count rejected writes for buffers short
by one byte.

### C16 · UUID

Use `uuid/uuid.hpp`, `uuid/string_generator.hpp` and `uuid/uuid_io.hpp`
for Boost.UUID byte access, parsing, metadata and `to_string`. Start with
nil. Then set only bit i for i = 0…127 (byte ⌊i/8⌋, mask 1 shifted
left by i mod 8). Next vary byte 6 as 16v+15 for v = 0…15 and byte 8
from 0…255 with other bytes zero. Finally generate 16,384 UUIDs, one
high byte per step of the [C13 generator](#c13--decimal-parsing).
Emit lowercase text, parse it back, then emit the version (−1 for
unknown, mapping native raw versions outside 1…8), variant index 0…3
and 16 bytes in order. All 20,609 lines must agree. Restrict parsing
comparisons to canonical grouping. The Boost generator accepts some
additional forms such as braces.

For [timing](records.md#uuid-measurements), generate n = 1, 17, 257,
4,099 UUIDs from the same reset stream and capitalize a…f in odd
zero-based text rows. Cycle the batch max(1, ⌊4096/n⌋) times. Consume
both endpoint bytes of the parsed UUID or the formatted string.

### C17 · JSON events

For C17–C20 use `json/src.hpp` in one external translation unit with
Charconv's `src/to_chars.cpp` and the Compat headers at the gitlink
above. Use strict defaults and maximum depth 4,096 unless specified.
C17 instantiates `json/basic_parser.hpp` with `json/basic_parser_impl.hpp`.
Feed the first slice via `write_some(true,...)` and the remainder with
`false`. Require full consumption, no error and done. Compare `invalid`
or an event list. Code array begin/end as 1/2, object begin/end as 3/4,
key/string as 5/6, any numeric event as 7, true/false/null as 8/9/10.
Ignore fragments and punctuation. This tests syntax and event order.
Exact offsets and the error taxonomy are native contracts.

Enumerate lengths 0…7, each word over `0[],` in increasing base-four
order with first digit least significant. Split at half rounded down.
Then split each following fixture at every byte boundary including
both ends. Entries are JSON string literals encoding the input bytes.

```json
[
  "", " ", "0", "-0",
  "true", "null", "false", "\"aé☃😀z\"",
  "-12.0e+3", "[true,2,3.14,null,\"x\"]", "{\"a\":1,\"a\":2}", "{\"\":{}}",
  "{\"x\":[[],{},2.0,\"\\u0041\\n\"]}", "\"\\u0000\\uD7FF\\uE000\\ud800\\udc00\\uDBFF\\uDFFF\"", "\"\\\"\\\\\\/\\b\\f\\n\\r\\t\"", "tru",
  "trUe", "nil", "null true", "[]{}",
  "[", "[,1]", "[1,]", "[1 2]",
  "{]", "{a:0}", "{\"a\" 1}", "{\"a\":}",
  "{\"a\":1,}", "/*x*/0", "+1", "01",
  "-00", "-]", "1.]", "1e-]",
  "1e", "1.", "-.1", "\"a",
  "\"\\", "\"a\t\"", "\"a\\v\"", "\"\\u0g00\"",
  "\"\\uDC00\"", "\"\\uD800x\"", "\"\\uD800\\n\"", "\"\\uD800\\u0000\"",
  "\"\\uD800\\uDE"
]
```

For n = 1…64 split n arrays around true at byte n, first with depth
limit n then n−1. Finally split all 16 [measurement fixtures](json.md#json-measurement-protocol)
at byte n. Compare 22,375 lines per host. For timing, use a null
event sink, `number_precision::none` and one final write on a reset
parser. Sum accepted lengths or −1 on error.

### C18 · JSON trees

Use `json/parse.hpp` with `number_precision::precise` and native
`JSONNumbers.finite`. Generate 2,048 trees starting with depth 6,
using the [C04 generator](#c04--extrema) seeded at 20261222. Step once
per node in preorder. Reduce the high byte modulo 8, or modulo 5 at
depth zero. Map 0…4 to null, true, false, a number, a string. For the
number write (word shifted right 16) mod 1,000,000 minus 500,000 and
append `.25`. For the string use `xé` followed by the high 32 bits in
decimal. Code 5 is an array and 6 or 7 an object. Give each container
(word shifted right 40) mod 5 children at depth one less. Object names
are k followed by the zero-based local child ordinal. Use compact text.

Append these inputs, then all 12 valid C17 measurement fixtures.

```text
{"":["hi","\uD83D\uDE00","\u0000\u0080"],"\u0000":"\b\f\n\r\t\/\\\""}
["\uD7FF\uE000\ud800\udc00\uDBFF\uDFFF","é😀",-12.5]
{"\u002f\u007e":"~1","a/b":{"x~y":[]}}
```

Walk each tree in preorder. Emit object or array and its child count.
Before each object child emit the decoded key byte list. Emit string
then a separate line of decoded bytes, number and unsigned binary64 bits
on one line, or the literal itself. Object lookup uses the decoded key
on the Mojo side. The quarter fractions and all other numbers in
this domain convert exactly. Compare 25,032 lines. For timing include
construction, validation and destruction on the 16 C17 workloads and
sum root child counts or −1 on failure.

### C19 · JSON output

Use `json/serializer.hpp` with defaults. Generate the same C18 trees,
omitting the `.25` suffix and replacing −12.5 by −1250 in the second
extra input. This avoids comparing the Boost decimal renderer with
retained lexemes. Reset a serializer on each parsed tree, call
`read` until `done` and concatenate partial output. Compare the entire
compact JSON line at widths 1, 2, 7, 31 and 4,096 for 10,315 lines
on each machine. Zero capacity, calls after completion and reset
mid-escape are checked natively. For [timing](json.md#output-measurements)
retain the serializer buffer between batches and consume the byte count.

### C20 · JSON Pointer

Use `json/value.hpp` and `find_pointer` on C18 trees. For each of the
2,048 generated documents, walk all nodes in preorder. Generate a path
from each parent and local name or index, verify pointer identity and
emit the resulting zero-based preorder ordinal. Next use this input.

```text
{"":[{"a/b":{"x~y":"ok"}}],"~1":42,"/":false,"é":{"\u0000":true},"a":[null,false],"0":[],"-":1,"a%b":2}
```

Look up the following paths in order (JSON string notation), then
`/é/` followed by a NUL byte.

```json
[
  "", "/", "//0/a~1b/x~0y", "/~01", "/~1", "/0",
  "/-", "/a%b", "#/", "/é/~", "/absent~2", "/é/missing",
  "/a/0/", "/a/", "/a/00", "/a/1b", "/a/~1", "/a/-",
  "/a/2", "/0/0", "/a/9223372036854775807", "/a/92233720368547758070", "/a/1"
]
```

Finally visit all elements i of each C17 object array, querying the
decimal path `/i` with suffixes `/id`, `/missing`, `x`, `/a`, `/ok`.
Use −1 for missing members or indices, −2 for bad escapes, −3 for
missing slash, −4 for invalid indices, −5 for overflow, −6 for a
lone dash on an array and −7 for scalar traversal. Compare 13,354
lines. Native Int and Boost size_t have different maxima. The overflow
fixture exceeds both. Offset diagnostics and ambiguous names are
checked independently. The [timing domain](json.md#pointer-measurements)
reuses parsed trees and path strings.

### C21 · Percent escapes

For C21–C24 build the 19 translation units under `libs/url/src`
recursively into an isolated archive using the Horizon flags above.
Define `BOOST_URL_NO_LIB=1` and `BOOST_URL_STATIC_LINK=1` throughout
and `BOOST_URL_SOURCE` for the library objects. Link the archive only
into the external runner. Use `url/encode.hpp`, `url/decode.hpp` and
`url/grammar/lut_chars.hpp`. Disable form semantics (the defaults).

For each of the unreserved alphabet, empty, `+/:@aAa` and digits
0 through 9, encode bytes 0…255 together, then individually. For each
row assert `encoded_size` agrees, emit encoded bytes then decoded
bytes. Decode `a+%`, then append each byte i in turn and try that
prefix followed by each byte j. Emit decoded bytes or `invalid`.
Finish with `+%20%2b+%2520`, then encode and decode the following
workloads with the default alphabet. Compare all 67,892 lines per
host. Native errors carry offsets and check custom alphabet validity.

For each n = 0, 1, 15, 32, 257, 4099, 65537 reset a uint64 state to
20261222 for each workload. Update by 6364136223846793005 times
the state plus 1442695040888963407 modulo 2⁶⁴ before taking each high
byte. Use it modulo length to index `AZby.._-90~` or
`a+b/c:~?name=2 &x=%25`, or take the raw byte. See the [timing
method and limitations](url.md#measurement-method).

### C22 · Query pairs

Use `url/parse_query.hpp` and `url/params_encoded_view.hpp` with C21
build settings. For each n = 0…7 emit all 4ⁿ words over `a&=+` in
increasing code order, least significant digit first. Follow with
single bytes 0…255 except raw brackets and the cases below. Boost
permits both brackets (`url/rfc/detail/charsets.hpp`). The first AMD
run exposed this difference. Preserve both cases as native rejections.

```json
[
  "?x=3", "a=b=c&b&&=4", "a%26b=x%3Dy+&x=?q/path&%00=%ff",
  "-._~!$'()*+,;:@/?", ";;;==", "a=b&%2x",
  "a=b&x%2", "a=b#c", "a=%",
  "&&a=2&b&a="
]
```

For n = 0, 1, 16, 128, 4096 repeat `a=1&b&c=&d=3=4&`, then
`a%26b=x%3Dy+&%00=%ff&` n times. Represent a parsed query by a list
starting with its field count. For each field append the key length
and bytes, a 0/1 presence flag, then value length and bytes. Use
`invalid` on parse failure. Compare all 22,119 common lines.
Measure [validation and iteration](url.md#c22--ordered-query-pairs)
separately on the repeated patterns.

### C23 · Path segments

Use `url/parse_path.hpp` and `url/segments_encoded_view.hpp` with C21
build settings. Use C22's word order with alphabet `a/.+`, all 256
one-byte inputs and the following fixtures.

```json
[
  ".", "/", "/./", "./",
  "./a/../", "/.//.//", "a:b/%2F%2f/+/%00/%ff", "/:@!$&'()*+,;=",
  "/a/%2X", "/%2", "a/b?c", "a/b#c",
  "a//b/", "////", "/%/"
]
```

Repeat `/alpha//b+c/`, then `/%2F/%ff/ab%3Fx` at each C22 size.
Emit `invalid` or a list of the absolute flag, count and each segment's
length and bytes. Boost hides a leading dot before a slash for `./`
and `/./` prefixes (see `url/detail/path.hpp`). In these cases restore
one initial dot segment and increment the count before comparison.
All 22,126 lines then match per host. [Timing](url.md#c23--encoded-path-segments)
uses only the repeated workloads, which need no prefix adapter.

### C24 · URI components

With the C21 build use `url/parse.hpp` and `url/url_view_base.hpp`.
Call `parse_uri` for scheme-qualified inputs with optional fragment.
Generate `X+v.1://` plus one member from each row below, last row
varying fastest.

```json
[
  ["","@","u:p@","%00%40@"],
  ["","Host.example","h%2fst","127.0.0.1","[::]","[fe80::1]","[::ffff:192.0.2.128]","[v1.a:b]"],
  ["",":",":0",":1234567890123456789012345"],
  ["","/","//","/a/b%2Fc//"],
  ["","?","?a&b=&c=%26+?"],
  ["","#","#a/b?%23"]
]
```

Append these cases.

```json
[
  "x:", "x:/",
  "x://", "x:////",
  "x:///dir/?#", "SCHEME://user:pw@host:/p/q?a=b&c#part",
  "x:+opaque", "urn:isbn:123",
  "file:///tmp/hello%20world", "z://:0?",
  "z://@", "z://:p@%23?%00#",
  "z://[::1]:65536/?%23#?", "z://[1::]/",
  "z://[::ffff:192.0.2.128]/", "z://[1:2:3:4:5:6:192.0.2.1]/",
  "z://[v1.a:b]/", "z://192.000.300.2",
  "z://a.b.c.:1234567890123456789012345", "z://%ff/%00?%ff=%ff",
  "z:a?who?here#fr/ag?", "x://::",
  "x://a@b@c", "x://host:non-digit",
  "x://[xyz]", "x://[:::1]",
  "x://[::]z", "x://[4:5:6:7]",
  "x://[]", "x://[1:2:3:4:5:6:7:8:]",
  "x://[1:2:3:4:5:6:7:8:9]", "x://[::ffff:192.0.002.1]",
  "x://[v1.]", "x://[v.1]",
  "x://[::/", "x://[::/x",
  "x://host name/", "x: a",
  "x:a%2x", "x:a/%2",
  "x://%2", "x:?b=%",
  "x:#bad%23frag", "%",
  "1x:", "x_:",
  "://", "/relative",
  ""
]
```

The original run with `x:#bad#frag` exposed one additional Boost
extension in `url/rfc/detail/charsets.hpp`. The native contract rejects
a second literal hash. Use the escaped spelling in the common trace.
Finally for each C22 n append the three timed URIs.

1. `https://host.example`, C23 plain path and `#`.
2. `X+v.1://u:p@[::ffff:192.0.2.128]:8080`, C23 escaped path, `?`,
   C22 escaped query and `#part`.
3. The second input with `%2` appended.

Emit `invalid` or one list for scheme, authority, userinfo, host,
port, path, query and fragment. For each append start, end, size
and encoded bytes. Compute positions from component lengths and
presence flags with delimiters restored. Use −1 for both offsets
when absent and assert pointer equality for nonempty spans.
Compare 4,672 lines. For [timing](url.md#c24--scheme-qualified-uri-views)
consume host, path and query length sum or −1 on failure.

### C25 · Serial days

For C25–C28 use Date_Time with the header `date_time/gregorian/gregorian.hpp`.
Inspect `greg_date.hpp` and `greg_calendar.hpp` in the same directory.
Enumerate each day in increasing order for years 1400, 1401,
1600…2000 inclusive, 2100, 2400, 9998 and 9999. Boost's ordinary year
range begins at 1400. Exclude special dates. Subtract 1,721,426 from
`date::day_number()` for the native epoch. Add it back for the
`date_int_type` constructor, then call `year_month_day()`. Emit serial
and recovered year, month and day. Compare 148,654 lines per host.

For each [measurement](calendar.md#calendar-measurements) reset the
C21 generator to 20261222. After each step choose year 1600 plus
bits 32…63 modulo 400 and month 1 plus bits 16…63 modulo 12. Use day
1 plus the full unsigned state modulo month length for mixed data.
Use the final day for the month-end case. Run both directions on
each distribution.

### C26 · ISO weeks

Use the C25 dates and `greg_date.hpp`. Emit ISO week year, week from
`week_number()`, then weekday as 1 plus the remainder of
`day_of_week().as_number()` plus 6 modulo 7. Start at the Gregorian
year, subtract one for January in week 52 or 53 and add one for December
in week one. Compare 148,654 lines per host. [Time](calendar.md#c26--iso-weeks)
the C25 mixed dates and a New Year distribution. For the latter use
the same year, then choose from December 28…31 followed by January
1…4 using bits 8…10 of the updated state, zero-based.

### C27 · Month shifts

Use `greg_duration_types.hpp` in the C25 directory. For years
1600…1999, months 1…12 and valid days 1, 28, 29, 30 and 31, add
`gregorian::months(delta)` for −25, −13, −12, −2, −1, 0, 1, 2, 12,
13 and 25. Emit the resulting year, month and day. Compare 234,267
lines against the preserved-end policy. Boost preserves last days by
default. Defer comparison for clipping alone. For [measurements](calendar.md#c27--signed-month-shifts)
use C25 mixed dates and month ends with delta equal to the C25 serial
modulo 49 minus 24.

### C28 · Fixed calendar text

Use `formatters.hpp` and `parsers.hpp` in the C25 directory.
For every C25 trace date call `to_iso_extended_string` followed by
`from_simple_string`. Check round trips and emit spelling followed
by 512 times parsed year plus 32 times parsed month plus day.
Compare 148,654 lines per host. The Boost parser accepts additional
formats, so malformed spelling, diagnostics and the pre-1400 range
remain native checks. [Measure](calendar.md#c28--exact-width-calendar-text)
only the shared valid format.

### C29 · Median and median absolute deviation

Use `math/statistics/univariate_statistics.hpp` with mutable copies
for `median` and `median_absolute_deviation`. The latter computes
the median internally. First enumerate words of length 1…8 over
(−0.5, 0.25, 1) by increasing ternary code, low digit first. Follow
with all C29 timing inputs below ordered by n, distribution then
variant. On this domain the middle averages and deviations are
exact in binary64. Emit unsigned binary64 bits of median and MAD
on each of 9,936 lines.

For an additional independent exact model use
`multiprecision/cpp_int.hpp`. From state 20261222 take consecutive
C21 generator words without resetting across the following four
modes. For each mode m = 0…3 and i = 0…8191 generate 1 + i mod 32
binary64 values. Each value starts as one updated uint64 word w.

1. For mode zero leave w unchanged.
2. For mode one mask with `0x80ffffffffffffff`.
3. For mode two set all bits in `0x7fc0000000000000`.
4. For mode three retain the sign and choose by w mod 6 among zero,
   minimum subnormal, minimum normal, one, the successor of one and
   the largest finite binary64.

If the encoded exponent is 2047, toggle bit 52. Express each value
as an integer in units of 2⁻¹⁰⁷⁴ and sort. Let t be the sum of the
two central entries (use the middle twice for odd length). Sort
|2x−t| and form its central sum u likewise. Round t/2 and u/4 once
each to nearest even in the original units, with zero canonicalized
positive. Append unsigned bits in the same format as above. Compare
42,704 complete lines on each CPU.

For [measurements](sample-statistics.md#sample-measurements) use
n = 1, 8, 31, 256, 4097, 65536. For each distribution prepare variants
r = 0…3, each with C21 generator seed 20261222 + 17r. Let h be the
upper 32 bits of each updated word. The four series are h mod 200001
minus 100000, h mod 7 minus 3, min(i,n−i)+r for zero-based position i,
and 7+r. Cycle variants from zero. Copy the input inside both timed
operations to preserve caller order. Consume four times the result.

### C30 · Population shape

Use sequential `skewness` and `excess_kurtosis` in
`math/statistics/univariate_statistics.hpp` and inspect
`math/statistics/detail/single_pass.hpp`. Emit the two binary64
results as **signed** 64-bit bit patterns. For this and subsequent
numerical traces compare dimensions, decode bits, require finiteness
and check each value before timing. Require byte-identical native
streams across CPUs and likewise for the external streams unless
otherwise noted.

Follow C29 word enumeration with digits mapped to −1, 0, 2, omitting
constant samples. Boost returns zero skewness and −3 excess there.
Native code reports undefined shape. Next generate C29 uniform inputs
with variant r = 0…2047 and length 3 + r mod 511. Append all C29 timing
inputs except length one and the constant distribution. Check 11,924
rows (23,848 values) to 2×10⁻¹² times max(1, |reference|). Worst observed
scaled difference was below 4×10⁻¹⁴ on each CPU. Large offsets and
extreme scales use native checks because the reference recurrence
can lose variation or overflow on those inputs.

For [timing](sample-statistics.md#c30--population-shape) use the
same sizes, variants and batches as C29 with those exclusions. Sum
rounded 65536 times skewness plus 5 and rounded 65536 times excess
plus 4, applying each offset before multiplying.

### C31 · Lagged autocorrelation

`math/statistics/ljung_box.hpp` computes lagged products internally,
returning an aggregate and p-value. Use its Q at k lags with zero
fitted degrees of freedom as an indirect check. Compare every signed
lag separately using a model with `mean` from C30's univariate header
and `boost::inner_product` from `range/numeric.hpp`, which delegates
to the standard implementation. Subtract the full mean once and take
inner products of prefix and suffix of length n−h divided by the
full squared norm. Emit lag 0 through k then Q, computed natively as
n(n+2) times the sum over h=1…k of r(h)²/(n−h). Use C30 bit encoding
and a scaled tolerance of 2×10⁻¹¹. The largest observed scaled
difference was below 7.3×10⁻¹³ for 31,550 values on each CPU.

For n = 2…101 try +1,−1 alternating then a unit impulse at ⌊n/2⌋
with all lags. Next for r = 0…1023 use C29 uniform inputs with
n = 2 + r mod 63 and k = 1 + r mod (n−1). Append the following
20 timing inputs for 1,244 rows. At C30 sizes use C29 uniform
variant zero at k=1, alternating then impulse at k=min(n−1,32)
and the same uniform series at k=min(n−1,256). Use
max(1,min(2048,⌊131072/(n(k+1))⌋)) calls per sample. [Time](sample-statistics.md#c31--lagged-autocorrelation)
the complete normalized series adapter without Q or a p-value.
Undefined cases and k=0 are native tests.

### C32 · Spearman rank correlation

Use `range/algorithm/stable_sort.hpp` to sort original positions with
`boost::range::stable_sort`. Assign the average of each block's first
and last one-based ranks, scatter into input order and apply
`boost::math::statistics::correlation_coefficient` from
`math/statistics/bivariate_statistics.hpp`. The rank adapter is
specific to the comparison. Map NaN on a verified constant vector
and Kiln's constant error to −2. Use C30's binary64 protocol and
2×10⁻¹² absolute tolerance, allowing independent summation orders.
The largest observed difference was 2.23×10⁻¹⁶ or less on each CPU.

For n=2…8 use xᵢ=i² and all lexicographic permutations of 0…n−1
as y via `boost::range::next_permutation` in
`range/algorithm/permutation.hpp`. Then take 0…6560 in base three,
alternating least significant digits into x and y to form length-four
vectors. Append C30 sizes with pairs of C29 uniform variants 0 and 1,
the same variants with ties, then xᵢ=i and yᵢ=n−i. Compare all
52,808 outputs. [Time](sample-statistics.md#c32--spearman-rank-correlation)
the last 15 inputs for max(1,min(512,⌊16384/n⌋)) calls per sample.
Range delegates sorting and permutation to standard algorithms.

### C33 · Normal tails

Use `boost::math::normal_distribution<long double>` from
`math/distributions/normal.hpp`, with binary64 arguments widened
before standardization. Call `cdf(d,x)` and `cdf(complement(d,x))`.
Round each result to binary64 and emit its signed 64-bit bit pattern.
For C33–C35 compare every probability for finiteness and range [0,1].
Require |native−reference| ≤ 1.2×10⁻¹²×reference + 2δ where δ=2⁻¹⁰⁷⁴,
with the additional C33 check of exact agreement through 20δ. This allows for the roughly z²
amplification of a few units of roundoff at 38 standard deviations,
long recurrence products and last-step rounding. Track the maximum
absolute error and the maximum relative error after deducting 2δ.
The tolerance does not permit a small tail to be rounded away.

For z=i/64, i=−2560…2560, take (x,μ,σ)=(μ+σz,μ,σ) for
(μ,σ)=(0,1),(1.25,2),(0,10¹⁵⁰),(0,10⁻¹⁵⁰). Next take the
standard law for x=k/1000 at k=38460…38494. For σ=δ then maximum
finite M, loop x=−M,−σ,0,σ,M and μ=−σ,0,σ. Append the three
query sets below per size, for 72,869 pairs.

For n=1,31,1024,16384 restart the C29 generator at 20261222 per
set. Let f be the high 16 bits after each step divided by 65536.
Use z=4f−2, 5+8f and 35+4f, respectively, and x=1.25+2z.
[Time](distributions.md#c33--normal-tails) prebuilt binary64 laws
with μ=1.25, σ=2 for n×max(1,⌊16384/n⌋) queries per sample.
Measure CDF for the first set and survival for each set against
Boost double. Also measure direct pinned `erfc` with the corresponding
sign, without checked construction or the extreme-tail correction.

### C34 · Binomial counts

Use `boost::math::binomial_distribution<long double>` in
`math/distributions/binomial.hpp` with binary64 inputs. Add
`pdf(d,k)` after the C33 CDF and complement fields. Use the same
probability check. Compare every k in 0…n for n=0…20 and p=a/8,
a=0…8. For n=31,63,128,1000,10000,1000000, loop over p in

    0, 1e-300, 1e-12, 1e-6, 1/1024, 0.01, 0.1, 0.2, 0.25, 1/3,
    0.499, 0.5, 0.9, 0.999999, 0.9999999999999999, 1.

Test k=0,1,n−1,n and m+sz clamped to 0…n for m=⌊np⌋,
s=max(1,⌊√(np(1−p))⌋) in binary64, and
z=−40,−38,−36,−20,−8,−1,0,1,8,20,36,38,40. Next use one step
of the C29 generator per n=1…4096 starting at 20261222. Divide
the high word by 2³² for p and reduce the low word modulo n+1
for k. Include the timed inputs, giving 8,047 triples per host.
Check signed thresholds outside the support natively.

For n=8,128,2048,32768,1000000 take p=1/2 and 0.0001 at z=−8…7,
then p=0.2 at z=8…23. [Time](distributions.md#c34--bounded-binomial-counts)
prebuilt binary64 distributions, with one native `tails` call or
a direct Boost CDF plus its complement. Consume the upper result
with twice the weight. Run 16×min(128,max(1,⌊1024/⌊√n⌋⌋)) queries
per sample. Each arithmetic path uses constant scratch.

### C35 · Poisson counts

Use `boost::math::poisson_distribution<long double>` from
`math/distributions/poisson.hpp` and C34's three outputs and
probability rule on 10,270 positive-rate fixtures. For k=0…128
within each rate use δ, 10⁻³⁰⁰, 10⁻¹⁰⁰, 10⁻¹⁶, 10⁻⁶, 0.125,
0.5, 1, 2.25, 8, 16, 24, 64, 100, 500, 745, 746, 1000 and 10³⁰.
For k=10000,65534,65535,65536,65537,10⁶,10⁹,2³²,2⁴⁰,2⁵³,2⁶³−1
take λ=k+z√k for z=−40…40 in quarter steps with binary64
arithmetic. Then use 4,096 C29 steps from 20261222. Take
k=2000+(state>>43), z=(((state>>16) mod 8001)−4000)/100.
Append the two sets of timing keys below, once each. Test zero rate
and negative thresholds in Mojo. In the revised run require exact
agreement whenever the reference is at most 20δ.

The first direct run exhausted one million lower-gamma series
iterations in the 2⁴⁰ region. For the 1,637 rows with k≥10⁹
independently integrate f(y)=exp(k log1pmx(y/√k)) on [−50,b]
and [b,50], b=(λ−k)/√k, in long double. Use
`boost::math::log1pmx` from `math/special_functions/log1p.hpp`
and `boost::math::quadrature::gauss<long double,30>` from
`math/quadrature/gauss.hpp` with unit panels and a short last
panel. Repeat with order 20 and half-length panels. This computes
the gamma integral in linearly shifted coordinates without the
native inverse series. Concavity of log f bounds each discarded
tail by its endpoint height over its absolute log slope, less than
10⁻⁵⁴⁰ here. Divide the right integral, left integral and f(b)/√k
by the sum of the two integrals. Require each integral to change by
less than 10⁻¹⁴ relatively on refinement. Preserve direct results
for the overlap 10⁹≤k<2⁴⁰ in each host's comparison log, including
disagreements. The direct Boost comparison remains partial.

For λ=n=1,16,1024,65536,1000000,4294967296 let
k=max(0,n+⌊√n⌋z) for z=−8…7 then 9…24. [Time](distributions.md#c35--poisson-counts)
CDF and mass on the first set, survival on the second, against
prebuilt binary64 distributions. Run 2,048 calls for n<64,
128 through 65,536 and 1,024 above that. Exclude 2³² from paired
timing. Its direct binary64 preflight produced a maximum complement
sum error of 2.09×10⁻¹² on AMD. Keep those 32 direct triples as
diagnostics and retain the independent native timings.


### C36 · Empirical distribution

Use the more specific header
`math/distributions/empirical_cumulative_distribution_function.hpp`
and `boost::math::empirical_cumulative_distribution_function<std::vector<double>>`.
Make a finite checked copy, canonicalize zero and move into the
constructor with its default sorting. Call `operator()` for CDF.
Consume a separate instance with `return_data` to check sorted
ranks. For inverse queries use `boost::irange` from `range/irange.hpp`
and `boost::range::lower_bound` from `range/algorithm/lower_bound.hpp`
over ranks 1…n with the rounded rank/n predicate. This is a Range
adapter. The Boost distribution supplies no inverse method.

Enumerate length n=1…8, code=0…3ⁿ−1 with least significant base-three
digits first minus one. For each sample emit CDF at x=k/2, k=−3…3.
Next for each rank emit inverse queries at rank/n and its two
neighbors in ascending probability order, omitting values above
one. Then at each timed size for each mode and variant below
emit every ordered sample value followed by each CDF/inverse pair.
Compare signed binary64 patterns exactly for 707,784 outputs.
The strict survival function and invalid inputs are checked natively.

For n=8,31,256,4097,65536 use uniform, tied and constant samples.
Use C29 variants 0 and 1. Reduce the upper 32-bit word modulo 65536
then keep it, reduce it modulo seven or replace it with three.
For i=0…128 take x=517i−1 on uniform inputs, (i mod 9)−1 otherwise,
and p=i/128. [Time](distributions.md#c36--empirical-cdf-and-inverse-ranks)
max(2,min(512,⌊32768/n⌋)) alternating constructions, retaining
the object and consuming rank ⌊n/2⌋+1. Time CDF and inverse
separately on variant zero over 128 repetitions of all keys.
Keep probabilities as in C33 and consume the integer-valued
quantile directly. Also time the native binary-search baseline.

### C37 · Bilinear grid

Use `boost::math::interpolators::bilinear_uniform<std::vector<double>>`
in `math/interpolators/bilinear_uniform.hpp` and its
`detail/bilinear_uniform_detail.hpp`. Validate and copy finite
observations before moving the copy into the constructor. Rows
increase with y. Use only in-domain queries on exactly representable
grids. Kiln additionally validates each rounded axis and raises typed
errors. Boost can report an out-of-domain query with NaN and a
diagnostic. Do not equate errors or near-coincident axes.

For C37–C40 define data variant v by the C29 unsigned recurrence
seeded with 20261222+17v. Use the high 16 bits after each step
minus 32768. At n=2,9,33,129,513 use n rows, n+1 columns, origin
(−3,5) and steps (1/2,2). For variants 0 then 1 emit the value
times 256 as an exact integer at every knot in row-major order,
then on each of three 4,096-point sets. For i=0…4095 take
x=a/32−3, y=b/8+5.

- Random uses the high word modulo 16n+1 for a and the low word
  modulo 16(n−1)+1 for b, with seed 20261222.
- Row traversal uses remainder and quotient of i by 16n+1, reducing
  the quotient modulo 16(n−1)+1.
- Boundary starts with the same random pair. For i mod 4 equal
  to 0,1,2,3 replace a by 16n, b by 16(n−1), a by 0 or b by 0,
  respectively.

Compare 686,220 outputs. [Time](interpolation.md#c37--bilinear-grid)
max(2,min(512,⌊65536/(n(n+1))⌋)) alternating constructions,
consuming the first corner. Time each query set separately with
variant zero, four cycles of the set. Consume the same scaled results.

### C38 · Cubic Hermite curves

Use `boost::math::interpolators::cubic_hermite<std::vector<double>>`
from `math/interpolators/cubic_hermite.hpp` with
`detail/cubic_hermite_detail.hpp`. Validate finiteness of the
three arrays and adjacent widths before passing copies by move.
For all probes emit signed binary64 patterns for `operator()` and
`prime`. Require finite outputs and absolute differences at most
2×10⁻¹³ times max(1,|reference|). This allows different polynomial
evaluation orders and the power basis for the Boost derivative.
Invalid and extreme arithmetic cases are checked natively.

For n=2,17,257,4097,65537 take x₀=1 with consecutive widths 1/2,
1,2 repeating. For C37 observation variants 0 then 2 and slope
variant 1, emit every knot pair then each of two 4,096-query sets.
At i=0…4095 take q=xₖ+j(xₖ₊₁−xₖ)/64. For random keys use high
and low generator words reduced modulo n−1 and 65, seed 20261222.
For ordered keys use quotient and remainder of ⌊64i(n−1)/4096⌋
by 64. Append the following decimal arrays for x, y and slopes.

    0.01, 0.2, 0.93, 1.09375, 2, 2.1, 3.8, 5.02, 6.31
    −1, 0.2, 0.5, −1.7, 0.3, 1.3, −1.2, 1.7, 0.5
    4, 0.3, 0, −0.5, 0.1, 1.1, 1.11, 1.111, −0.75

For each adjacent pair a,b append the inward neighbors of a then b
and a+(b−a)j/1000 for j=1…999. Compare 229,748 pairs.
[Time](interpolation.md#c38--cubic-hermite-curves)
max(2,min(512,⌊32768/n⌋)) alternating constructions with first
value consumption. Time random value and derivative, then ordered
value using variant zero. Take four cycles per set and consume
the dyadic results multiplied by 2²⁰.

### C39 · Uniform cubic spline

Use `boost::math::interpolators::cardinal_cubic_b_spline<double>`
in `math/interpolators/cardinal_cubic_b_spline.hpp` and
`detail/cardinal_cubic_b_spline_detail.hpp`. Validate finiteness
and pass begin, end, origin −1, step 1/2 and explicit derivatives
1/4 and −3/4. Call `operator()` and `prime`. The two bases represent
the same clamped interpolant. Use the C38 numerical rule allowing
for the different linear systems. A missing Boost derivative
requests an estimate. Natural or mixed ends, rounded unequal
widths, invalid arguments and n=2 are native coverage only.

At n=3,17,257,4097,65537 take C37 observation variants 0 then 1
divided by 32768. Emit pairs at each knot then two sets of 4,096
queries q=j/128−1. Use the upper generator word modulo 64(n−1)+1
with seed 20261222, then j=⌊64i(n−1)/4095⌋ for i=0…4095. For
n=3…33 take the same scaling on variant 2 with endpoint slopes
s and −s for s=−1,0,1. Append pairs at q=i/32−1 for i=0…16(n−1).
Compare 247,131 pairs. [Time](interpolation.md#c39--uniform-cubic-spline)
the alternating setup, two random operations and ordered values
as in C38. Keep v and accumulate the integer part of (v+16)×65536+0.5.

### C40 · Barycentric rational interpolation

Use `boost::math::interpolators::barycentric_rational` from
`math/interpolators/barycentric_rational.hpp` with
`detail/barycentric_rational_detail.hpp`. Supply the explicit
degree, checking finite increasing knots and finite observations
for the double version. Compare the selected native path with
Boost double and the independently scaled path with Boost long
double rounded back to double. Use C38 bit encoding and a scaled
tolerance of 5×10⁻¹² for conditioning and different sum orders.
Check extreme spacing, cancellation diagnosis and errors natively.

For n=8,31,256,4097 take C38 knots, d=0,3,7 and C39 scaled variants
0 then 1. Emit pairs on every knot then 256 probes. Restart with
seed 20261222. Choose k by the high word modulo n−1. For i mod 4
equal to 0 take the next representable number above xₖ, for 1
take xₖ, otherwise take xₖ+j(xₖ₊₁−xₖ)/64 with j one plus the
low word modulo 63. Append n=2…13 using scaled variant 2, every
degree 0…n−1 and per interval the inward neighbors of both ends
then the 15 interior sixteenths. Compare 44,872 pairs.

[Time](interpolation.md#c40--barycentric-rational-interpolation)
max(2,min(256,⌊16384/(n(d+1))⌋)) alternating constructions,
consuming the first value, and max(1,⌊256/n⌋) cycles of the probe
set for variant zero. Use C39 consumption. The external timing uses
the double constructor with borrowed arrays copied into the object.
Boost does not provide Kiln's denominator check.

### C41 · Sampled trapezoids

Use `boost::multiprecision::cpp_int` in `multiprecision/cpp_int.hpp`
to form the direct panel products in units of 2⁻²¹⁴⁹. Round their
sum once by integer division, remainder comparison and `ldexp`.
Compare the signed result bits with +infinity marking overflow.
The adaptive `boost::math::quadrature::trapezoidal` in
`math/quadrature/trapezoidal.hpp` accepts a callable. Separately
check the first 516 paths by applying it in long double to each
panel's linear y(t) over [0,1], multiplying by its signed width
and summing. This is a partial correspondence. Time only the exact
integer adapter against the native sample operation.

For each n=0…128 take modes 0 and 1, variants v=0 then 1.
Use C37's recurrence and seed. Start a position at zero, update it
per point by the upper 32-bit word modulo eight in mode 0, or
modulo 17 minus eight in mode 1. Set x=position/4 and
y=((state>>52)−2048)/16. Then for r=0…4095 draw 2+(r mod 31)
pairs of consecutive generator words with a single initial seed of
20261222. For x use mode r mod 4 and for y use ⌊r/4⌋ mod 4.
Mode 0 keeps the word. Modes 1,2,3 apply AND 0x87ffffffffffffff,
OR 0x7f00000000000000 or AND 0xbfffffffffffffff respectively.
Clear the low exponent bit if all exponent bits are set.
Reinterpret as binary64.

Finally emit the 30 [timing paths](quadrature.md#c41--composite-trapezoids)
at n=2,17,257,4097,65537 with both variants of the two position
modes above and a third cancellation mode. At zero-based i use
x=⌊(i+1)/2⌋ and, according to ⌊i/2⌋ mod 4, y cycles through
the largest finite value, (1+v)/8, the negative largest value
and (1+v)/8. Compare all 4,642 answers. Alternate variants for
max(2,min(512,⌊65536/n⌋)) calls. Consume the XOR of the low and
high 32-bit halves of each answer.

### C42 · Gauss–Legendre rules

Use `boost::math::quadrature::gauss<double,k>::integrate` in
`math/quadrature/gauss.hpp`. Emit the monomial integrals on [−1,1]
and [0,1] in pairs, using repeated multiplication for each degree
0…2k−1 at orders k=1…16. Then for k=2,4,8,16 emit pairs for
x²+2x+3 and exp(x) on 256 intervals per order. Use the C29
recurrence from 20261222, taking one step per interval. Take
a=((state>>56)−128)/64 and b=a+(1+(state mod 8))/16. Restart for
each order. Compare all 2,592 results using the C38 bit protocol
and 3×10⁻¹⁴ scaled tolerance for differences in coefficient
generation, sample ordering and summation.

[Time](quadrature.md#c42--gausslegendre-integration) the last two
functions independently over 128/k cycles of the intervals per
order. Reuse prepared coefficients. Consume the nearest integer to
65,536 times each positive result, ties upward. Extreme bounds,
nonfinite evaluations, callback order and failures are native tests.

### C43 · Finite double-exponential integration

Use `boost::math::quadrature::tanh_sinh<double>` from
`math/quadrature/tanh_sinh.hpp`. Reuse the default instance and
call `integrate` on [0,b] with each relative tolerance 10⁻⁶,
10⁻¹⁰,10⁻¹³. Set native absolute tolerance to zero. For each
tolerance in order, use 1/√x, log(x/b), 1/√(x(b−x)) and exp(−x).
For the third use the two-argument callback. On Boost take d as
the absolute signed endpoint complement and evaluate
1/(√d √(b−d)). The native callback receives both distances.
Use b=i/8 for i=1…256 within each function. These integrands
have fixed sign, so a relative test against the integral of
absolute values has the same scale.

Require native convergence. Compare 3,072 finite values via
C38 bit encoding with 5×10⁻¹² scaled tolerance, a separate fixed
target even for the loose setting. [Time](quadrature.md#c43--finite-double-exponential-integration)
eight cycles of the first 32 inputs per group. Use prepared
rules after preflight, including the native direct-coefficient
baseline. Consume ⌊65536|v|+1/2⌋. Compare values and end-to-end
costs for these inputs only. Callback order, evaluation counts,
stopping policies, validation and error indicators differ.

### C44 · Semi-infinite integration

Use `boost::math::quadrature::exp_sinh<double>` in
`math/quadrature/exp_sinh.hpp` with its default constructor and
explicit infinite bound. Use C43's order of tolerances and b=i/8,
i=1…256. Evaluate exp(−x/b), exp(−x/b)/√x and (1+x/b)⁻² on the
positive ray from zero. Evaluate exp(x/b) on (−∞,−1]. Use the
default native scale. Their answers are b, √(πb), b and b exp(−1/b).
Check convergence and compare the two native coefficient paths.
Use [C43's timing protocol](quadrature.md#c44--semi-infinite-integration).

The original fixed 5×10⁻¹² scaled difference check missed 67 of
3,072 matching-tolerance comparisons. Preserve that diagnostic.
Require both implementations to meet the requested relative
tolerance against the analytic answer. Require the paired gap
to be at most twice that tolerance times the answer. Independently
check every native output against the Boost 10⁻¹³ run using the
original fixed threshold. No divergent fixtures are timed or passed
to Boost. Hard callback limits, convergence status, scale choice
and failure handling are native coverage.

### C45 · Borrowed matrices

C45–C48 use Boost.uBLAS headers under `numeric/ublas/` in Boost's
include tree. Build with `BOOST_UBLAS_CHECK_ENABLE=1`. For C46–C48
set `BOOST_UBLAS_TYPE_CHECK=0` to avoid redundant internal reference
products. Check complete results independently. Use `matrix.hpp`
and `matrix_proxy.hpp`, with `matrix_expression.hpp` for `trans`.
Use row-major `matrix<int64_t>`, `matrix_slice` and `slice` for
C45. Compare valid mapped access. Rejecting invalid layouts,
arbitrary physical strides and lifetime rules are native checks.

For rows n=0…18, columns m=0…15, padding p=0…3 take a physical
n×(m+p) matrix with C37 generator variant p. Emit dimensions then
all elements in logical row order, first for the unpadded slice
and then its transpose. When nonempty, also emit the slice starting
at the last row and column with steps −2 and −3 down through valid
indices. Write 101i+j through each such logical cell and emit all
physical values including padding. Then at each timed size below
for variants 0 and 1 emit dimensions and values for the original
logical view, transpose and decimated view. Compare 1,504,210 lines.

For n=1,7,32,129,512 set m=n+3 and p=1+(n mod 8).
[Time](dense-matrix.md#c45--borrowed-matrix-views) 16,384 view
constructions alternating matrices and consuming first and last
elements. Separately time full row-order sums on the first input
using the original view, transpose, and a view starting at zero
with steps 2,3. Repeat max(2,min(4096,⌊262144/cells⌋)) times for
each logical shape.

### C46 · Dense multiplication

Use `block_prod<matrix<double,row_major>,32>` from
`numeric/ublas/operation_blocked.hpp`. Project logical ranges from
row-major matrices with the stated pitches. Transpose the second
range in the third mode. Check dimensions and scan inputs and
outputs for finite entries in the adapter. Keep uBLAS's default
panel caches. Kiln's reduction uses fused updates. The adapter can
round separate products and combine panel sums. Restrict exact
comparison to dyadic data where every product and partial sum is
exact. Cover cancellation and floating reduction order natively.

Form m×k and k×p data with pitches k+mode and p+mode. For each
physical entry, padding included, take the C37 generator with the
given variant and use ((state>>58)−32)/8. Kiln additionally shifts
the start by one element. For m,k=0…7 and p=0…9 use mode 1
with variants 1 and 2. At each timing size n=3,7,17,31,32,63,64,
127,192,256, take modes 0,1,2. Mode 0 is square. Mode 1 takes
m=max(1,⌊n/3⌋), k=n+5, p=n+7. Mode 2 is square with the
transposed right operand. Use variant pairs (0,1) and (2,3) in
each case. For each product emit dimensions then values times
64 in row order. Compare all 615,700 lines. Check each of the
four blocked variants against the native direct result as well.

[Time](dense-matrix.md#c46--dense-matrix-multiplication) complete
calls on preformed views, alternating variants for
max(2,min(1024,⌊262144/(mkp)⌋)) products. Retain the output and
consume the sum of its first, middle (index ⌊mp/2⌋) and last values
times 64. Time native finite scans separately with an existing
output. Use identical input sequences for the five native variants.

### C47 · Triangular solves

Use `inplace_solve` on a copy of the input vector with
`lower_tag`, `upper_tag`, `unit_lower_tag` and `unit_upper_tag`
from `numeric/ublas/triangular.hpp`. Enable
`BOOST_UBLAS_SINGULAR_CHECK`. Check shapes and finiteness of
the right side, active coefficients and result. For n=0…65,
129,512,1025 take the four modes in the listed order. Start
the C29 recurrence at 20261222+n and advance once per cell
in row order. Store ((state>>60)−8)/8192 in active off-diagonal
cells. A stored diagonal alternates 4 and −2, beginning at 4.
Use NaN for every unused cell, including implicit unit diagonals.

For v=0,1 take xᵢ=((17i+5+3v) mod 29)−14 and form the right
side independently as Ax. Compare each solution exactly with x
and emit the length and integer entries. For n≤10 and stored
diagonals, separately zero each pivot and solve for an all-ones
right side. Match the singular exception to a native failure and
check its index natively. Compare 31,150 lines including 110
failures. The exact fixtures avoid differences between fused
and separate multiply and subtract.

[Time](dense-matrix.md#c47--triangular-systems) complete solves
at n=1,7,32,129,512,1025 with alternating right sides,
max(2,min(4096,⌊524288/n²⌋)) calls. Consume the sum at indices
0, ⌊n/2⌋ and n−1. Also time validation alone on the native side.

### C48 · Partial-pivot LU

Use `lu_factorize`, `permutation_matrix` and `lu_substitute` in
`numeric/ublas/lu.hpp`. Copy square inputs, check finite data and
the default relative pivot test against original column peaks.
Apply the recorded exchanges in order to the identity permutation
to get Kiln's row map. Reconstruct L with a unit diagonal and U
with zeros below its diagonal. Check the right side and solution
for finiteness. Restrict exact comparison to inputs with known
dyadic factors and unique pivots. Other inputs can differ due
to uBLAS's reciprocal multiplication, separate updates and pivot
ties. Numerical rejection and tiny pivots have native tests.

For n=0…33,64,129,256 take the following ordered then cyclically
shifted matrices. For each, take C37 variants v=0,1. Generate a
packed matrix with ((state>>60)−8)/1024 off diagonal, stepping
also on the diagonal. Set diagonal to 2 on even rows, −2 on odd
rows. Interpret it as L and U. Form A=LU and, for the shifted
case, rotate its rows left by one. Emit n then for each factor
row emit the original row index followed by all (L,U) entry pairs
times 1,024 as integers. As in C47, construct and solve both
right sides and emit the integer solution entries. For n≤16
also replace each diagonal entry in turn on an identity matrix
with zero. Convert the uBLAS one-based failure position to a
zero-based index. Compare 407,612 lines, including 136 failures.

At n=1,4,16,33,64,129,256 [time](dense-matrix.md#c48--partial-pivot-lu)
alternating constructions, consuming 1,024 times the sum of the
top right U and bottom left L entries. For matrix variant zero
alternate right sides with the C47 consumption rule. Measure
solving with saved factors separately from rebuilding for each
solve. Use max(2,min(512,⌊524288/n³⌋)) iterations for both groups
involving factorization and C47 counts for reused solves.

### C44 follow-up · Ambiguous zero samples

Repeat C43 followed by C44, including their two tolerance policies,
all 6,144 values and 24 timing groups. Compare the concatenated
reference and native streams separately to their previous versions.
No previously matched numeric output changed. The status distinction
and recovery examples in the [wave 12 review](horizon.md#wave-12-numerical-review)
are native checks. No external status equivalence is claimed.

### C49 · Compressed rows

In uBLAS `matrix_sparse.hpp`, use row-major `coordinate_matrix<double>`,
`append_element`, `sort()` (sums duplicates), then transfer nonzeros
via `compressed_matrix<double>::push_back` and `complete_index1_data()`.
Check bounds and finite inputs, use zero-based indexing and enable
uBLAS checks. Disable expression type checks as in C46. Emit shape
and nnz, every row boundary and every (column, signed value bits)
pair. Use all 13×14 shapes beginning at zero, empty and, on positive
axes, k=0…3rc+10 triples ((7k+1)%r,(13k+2)%c,(k%9−4)/8).
Only compare uBLAS sums on exact small dyadics.

Also emit all [timing fixtures](sparse-matrix.md#c49--from-triples-to-compressed-rows).
For n=7,63,511,4095,32767, take r=max(8,⌈n/8⌉), c=r+3.
Use C29's recurrence, initially 20261222 or 20261239, one step
per k from 0 to n−1. Ordered uses i=⌊k/8⌋, j=i%(c−7)+k%8 and
v=(1+(state>>56))/8. Scattered uses (state>>32)%r, (state>>16)%c,
((state>>56)−128)/8. Skew uses the latter with moduli 4 and 5.
For cancellation replace k%8 in ordered by ⌊(k%8)/2⌋ and use the
opposite of the preceding weight on odd k. Alternate seeds over
max(2,min(4096,⌊65536/n⌋)) operations, consuming nnz plus the
middle column and eight times the last value, zero when empty.

For 4,096 single-cell trials use Boost.Multiprecision `cpp_int`
as in C41. Sum integer counts of 2⁻¹⁰⁷⁴, round once and emit bits
or overflow. Use C41's four bit generators consecutively from
20261222 with j=0…1023 per mode and 1+j%39 weights. Every third
trial from zero also appends all opposite weights and one new draw.
Replay all C41 results after factoring the exact-product helper out.

### C50 · Materialized transpose

Use the C49 uBLAS inputs and compile options with
`matrix_expression.hpp` and `matrix_sparse.hpp`. See also `detail/matrix_assign.hpp`
for the sparse row-major assignment loop. Construct a new
row-major `compressed_matrix<double>` from `trans(a)` with initial
capacity `a.nnz()`, then complete the row boundary array. Emit the
entire result and its similarly materialized transpose using C49
encoding. [Time](sparse-matrix.md#c50--linear-transpose) only
the first materialization per iteration with prebuilt inputs and
the C49 schedule and consumption. This excludes lazy view creation
as a standalone substitute for producing sorted row storage.

### C51 · Scaled CSR merge

Use uBLAS `matrix_expression.hpp` scalar multiplication and addition
on C49 inputs, materializing `alpha*a+beta*b` as a row-major compressed
matrix then copying nonzeros into a fresh one. Complete both row
boundary arrays. For the C49 small shapes split positive-axis triples
between A (k divisible by three) and B (others). Emit entire CSR
results for α=0,1,5/8,−1 and β=1−α. For C49 timing sizes alternate
A and B from the two seeds. Use ordered and skew with (5/8,−11/8),
scattered and ordered with (1,−1), and an ordered input subtracted
from itself. [Time](sparse-matrix.md#c51--scaled-addition) these
five groups including zero filtering, with C49's checksum and
iteration rule using 32768 in place of 65536. The separate products
and additions in these fixtures are exact.

Separately check 8,192 trials by C41's Boost.Multiprecision
`cpp_int` reference in units of 2⁻²¹⁴⁸. Starting from 20261222
draw α,x,β,y in that order with C41 modes given by the four lowest
base-four digits of trial k, least significant first. For k mod 5
equal to 1 set α=−1, for 2 set β=1, for 3 set β=−α and y=x.
Compute αx+βy exactly then round once. Emit overflow or signed bits
with either zero canonicalized to +0. The direct uBLAS comparison
excludes this extended domain.

### C52 · Banded products

Use uBLAS `banded.hpp`, `operation.hpp`, row-major
`banded_matrix<double>` and `vector<double>(prod(a,x))`.
Clear the storage and fill only in-band entries with
((17i+31j+19v)%97−48)/16 for variant v. Generate x from the C49
seed for v, one step per component with ((state>>58)−32)/8.
Emit r,c,l,u and the count of in-band positions. Follow each row's
values times 16 with the signed bits of the corresponding output.
For C52's small shapes emit dense rows (v=0). For every timed shape
emit the in-band cells only, both v=0 and 1. Exact dyadic products
and sums avoid differences from FMA contraction. Native mutation
errors, huge dimensions and invalid vector values are outside this
comparison.

For each C49 size n use n×(n+3) with bands (0,0), (1,1), (2,5)
and (min(15,n−1),1). [Time](sparse-matrix.md#c52--packed-band-matrices)
each group on alternating variants with max(2,min(4096,⌊65536/s⌋))
iterations for s stored native values. Consume 16 times the sum
of the two extreme diagonal values after building, and 128 times
the sum of first, middle and last outputs after multiplication.
uBLAS stores n(1+l+u) cells including corner padding. Its adapter
assumes finite operands. Native validation is included in complete
call timings.

### C53 · Embedded trials

C53–C56 use Boost.Odeint headers under `numeric/odeint/stepper/`
and `std::vector<double>`. With `runge_kutta_dopri5.hpp`, use
`runge_kutta_dopri5::do_step` taking input state and initial
derivative, output state and final derivative, signed step and
error vector. Compare the candidate and signed error, including
the second step with the preceding endpoint derivative. Stage
arithmetic and fused combinations differ. Use the C38 bit protocol
and an 8×10⁻¹⁵ scaled tolerance for the bounded single and double
steps, allowing several dozen binary64 rounding units. No claim
covers failed callbacks, nonfinite states or extreme clocks.

For k=0…2047 set n=1+k%17, t=(k%31−15)/8 and h=(1+k%23)/128,
negating h on odd k. Apply h then h/2. For variant v=k draw y
from the C29 recurrence starting at 20261222+17v, one step per
component with yᵢ=((state>>52)−2048)/1024. The coupled rate at i
is (yⱼ−2yᵢ)/4+t(i%5−2)/8 where j=(i+1)%n. Also compare both
trial inputs below. Emit 45,582 pairs of signed bit patterns.

[Time](time-stepping.md#c53--embedded-rungekutta-trial) the diagonal
field −(1+i%7/8)yᵢ for n=1,2,7,32,257,4096 with variant zero.
Alternate h=1/16 and −1/32 from time zero without accepting. Use
max(2,min(4096,⌊65536/n⌋)) trials. Include the first derivative
on both sides and reuse stage buffers. Separately time native
construction, rebuilding per call and caching the first derivative.
Consume the first, middle and last candidate plus the first error,
scaled by 65536 and rounded to nearest, ties upward.

### C54 · Controlled advances

Use `controlled_runge_kutta<runge_kutta_dopri5<…>>` in
`controlled_runge_kutta.hpp` with the default error checker, both
state and derivative weights one and no step cap. Drive `try_step`
until accepted or the retry budget expires. Count RHS calls.
For k=0…1535 use C53's coupled equation and generator with v=k,
n=1+k%16, t=(k%31−15)/8 and h=(1+⌊k/16⌋%16)/8 negated for odd
⌊k/256⌋. Choose both tolerances from (10⁻⁴,10⁻⁶,10⁻⁸) by k%3
and retries from (0,1,2,8) by ⌊k/4⌋%4. Then use C53's diagonal
system for 16 four-component trajectories with v=0…15, t=0,
h=−1 on even v and +1 otherwise, both tolerances 10⁻⁶, eight
retries, eight accepted advances with derivative reuse and each
suggestion feeding the next step.

Also emit all [timed fixtures](time-stepping.md#c54--controlled-steps).
For C53 timing sizes alternate v=0 and 1 from t=0, h=1.5 and 1
respectively. Both tolerances are 10⁻⁸. Compare immediate acceptance
(h divided by 64, no retries), immediate rejection (unscaled, no
retries) and retries (unscaled, budget eight). Include copying
initial data, setup and disposal. Repeat
max(2,min(1024,⌊32768/n⌋)) times. Consume attempt count plus the sum
of final time and middle component scaled by 1024, rounded as C53.

Emit one row per component. Require identical acceptance indicators,
attempts and callback counts. Use C38 scaled limits of 2×10⁻¹⁰ on
time and state and 2×10⁻⁹ on proposals. Comparing step sizes is
more sensitive because small estimates are divided by scales down
to 10⁻⁸ before fractional powers and subsequent feedback. Retain
maxima and check exact rollback independently. No equivalence near
arbitrary decision thresholds or on stalled clocks is implied.

### C55 · Continuous extension

Use C53's `runge_kutta_dopri5.hpp` directly for `calc_state`,
the continuous extension used by the dense output stepper.
Preserve the accepted old and new states and derivatives and the
internal stages. Evaluate immediately after a single `do_step`.
For k=0…255 use C53's first coupled trial with dimension 1+k%11.
Sample both endpoints and the intervening 15 equally spaced times.
Also use the C53 timing sizes and diagonal field from t=0 with
h=1/16, variant zero and 33 equally spaced times including endpoints.
Compare 170,943 values using the C53 tolerance, which allows for
different polynomial bases and stage arithmetic.

[Time](time-stepping.md#c55--dense-output) the latter fixtures
with indices 1 through 31 cyclically for
max(32,min(4096,⌊65536/n⌋)) vector queries. Allocate the returned
vector in both cases. Sum first, middle and last entries with C53
scaling and rounding. Native snapshots own coefficients and survive
later advances. The external stepper depends on current stages.

### C56 · Velocity Verlet

Use `velocity_verlet.hpp` with `velocity_verlet<std::vector<double>>`
and a pair of position and velocity vectors. Ignore the velocity
argument in the acceleration callback. Use C53's initial generator
with variants v for position and v+2 for velocity, from t=0.
For v=0…127 take n=1+v%16 and C53's coupled derivative as acceleration.
Use h=−1/128 when v%3=0, otherwise +1/128, and take 64 steps.
For even variants reverse direction halfway. Also emit every
position and velocity from the timing fixtures. Count one more
acceleration than the number of steps. Compare all 544,252 pairs
at C38 scaled tolerance 2×10⁻¹². This allows for the different
kick and drift evaluation orders over up to 4,096 steps. The
clock grids and signed steps are exact dyadics.

[Time](time-stepping.md#c56--velocity-verlet) C53's six dimensions
for a=−q and h=1/64. Advance 2 max(8,min(2048,⌊32768/n⌋)) steps
with variant zero forward throughout or variant one reversing
halfway. Begin each batch with prepared storage and uninitialized
acceleration. Warm the Odeint workspace before
resetting the cached acceleration and restoring the state. Include
the first acceleration evaluation in both timings. Consume position
at zero and ⌊n/2⌋ plus the last velocity, scaled by 4096 and rounded
as for C53. Native failure checks have no external equivalent.

### C57 · Segmented prefixes

Use Algorithm `cxx17/inclusive_scan.hpp` once per maximal segment,
from its first element to just before the next nonzero flag. Apply
`std::plus<int64_t>` from 9 into a reserved vector via a back
inserter. The segmentation loop belongs to the adapter. Emit length
and every prefix for all masks through length 12 (flag 255, value
(7i+5)%13−6 at zero-based i) and both offsets of all driver inputs
through 65,539. Compare scalar and all four SIMD widths.

For [timing](streaming.md#c57--segmented-inclusive-scan), n is
1, 7, 32, 257, 4,095, 65,539 or 1,048,579. Generate n+2 entries
from seed 20261222, stepping C29's recurrence once per i from zero.
Take (state>>48)−32768. In order, use flags 0, 2, 128 at i%31=30
only, or the top byte for even states with the two high bits zero,
zero elsewhere. Alternate starts 1 and 2 over
max(2,min(4096,⌊524288/n⌋)) calls, retain the result and consume
the last value plus index (97k)%n on call k from zero. Check all
prefixes outside timing with a seeded left fold on each side.

### C58 · Paired transform reduce

Use Algorithm `cxx17/transform_reduce.hpp` with both binary
operations and the default multiply-add overload. The inspected
revision loops left to right. Compare dot products for widths
1, 2, 4, 8 and 16, followed by the ordered operation
acc ← (x−y)−acc. For reordered dots explicitly gather each
lane's strided operands into vectors, fold each from zero,
add partials to the seed in order and apply the default overload
to the tail. Omit empty calls. Emit all six signed bit patterns.

For n=0…1,024 draw consecutive pairs from one C29 recurrence
starting at 20261222. After each step take ((s>>39)−2²⁴)/113
and (((s>>8)&65535)−32768)/17. Seed the reduction with 1/8.
Also emit both offsets of all timed inputs, then [1e16,1,−1e16,1]
paired with ones from zero. [Time](streaming.md#c58--paired-transform-and-reduction)
only the contiguous ordered default overload against native variants.
Use C57's sizes, starts, update rule and schedule, resetting to
20261222 per size. Generate n+2 pairs ((s>>56)−128)/8 and
(((s>>40)&255)−128)/16, start the fold at 3 and consume the result
times 128. Check against integer arithmetic and native materialization.

### C59 · Copying selected elements

Use Algorithm `cxx11/copy_if.hpp` on increasing indices from
start through n−1 with a predicate testing the corresponding
flag. Emit next index, count and the entire prefix that fits.
The limit and next index come from the adapter. Compare all
flag masks of lengths 0…9, all starts, capacities 0…n+1,
values 10+3i and flag i+1 for each selected bit. Also compare
C57 timing fixtures through 65,539 at both offsets with capacities
0, 31 and n from zero. Add a fifth flag schedule, 255 for
nonnegative values and zero otherwise.

[Time](streaming.md#c59--bounded-mask-compaction) only full-capacity
queries against `copy_if` directly on values. The predicate takes
the current element by reference and uses its position for the
flag. Use all seven C57 sizes, offsets and iteration schedule
with the five flag patterns and a reusable output starting at
offset 1. Consume count plus the middle and last outputs if any.
Both sides check complete outputs against a streaming filter.
Boost does not provide this resume contract.

### C60 · Finding any byte

Range `algorithm/find_first_of.hpp` with `iterator_range.hpp`
for both inputs. Convert an iterator to its offset from the whole
input or −1 on miss. For data (71i)%256 over i=0…255, compare
all 257 starts against two copies of each byte in turn and each
prefix of that data of length 0…256. Also compare both variants
of every [timing fixture](streaming.md#c60--reusable-byte-membership).

Use C57's first six sizes. In order take m=1,4,32,64,8 and use
needles 0…m−1 in forward and reverse order for variants v=0,1.
For each size and mode initialize C29's generator at 20261222+17v.
Discard the first step, then take one step per byte on a window
starting at offset 1. For the first four groups use 64+((s>>32)%192),
forcing a final m−1 for m=4 and an initial m−1 for m=64. For m=8
use the high byte instead. Alternate variants, consuming the index
or −1, for 4,096 iterations for m=64,8 and
max(3,min(4096,⌊1048576/(nm)⌋)) otherwise. Time the range search
without preprocessing. On the native side construct the table
alone over 4,096 alternating inputs consuming its cardinality,
then also measure scalar reconstruction plus lookup.

### C61 · Telemetry ingestion

Combine Charconv `src/from_chars.cpp` (C13) with the
[Accumulators immediate policies](#boostaccumulators-streaming-moments)
for the two channels. Use 24 bytes of pending line storage, LF
framing, optional CR, independent prefix checks and atomic
admission after two successful decimal conversions. The adapter
implements framing and recovery. Trace the status, start, next,
error offset and signed result bits of every record. Compare
counts exactly and both final means and population variances
within 10⁻¹² times max(1,|Boost|), allowing rounding in different
incremental formulas on these small dyadic workloads. No external
check of overflow recovery in the moments, snapshots, offset
limits or unterminated final rows.

For [timing](workloads.md#c61--bounded-telemetry-reader), use n=8,
256, 4096 rows, clean then mixed inputs, each in chunks of 1, 31
and 4096 bytes. Alternate variants v=0,1 over 8192/n streams per
batch. For row i from zero take k=i+v. Write k%43−21 followed by
`.25,`, then (3k)%29−14 followed by `.5`. For mixed data replace
the payload for k%17=0…4 respectively by `bad,5`, `1,3x`, `4|5`,
`1,1e999` or 26 nines. Append CRLF if k%5=0, LF otherwise. Time
reset, all chunks and finalization, keeping both summaries and
summing start+next+offset+4(x+y) per row plus both sample counts.
The C++ reader buffers lines bytewise. Its moment policies have
no matching transactional overflow checks.

### C62 · Streamed object members

Use JSON `stream_parser.hpp`, built with the C17 sources and
depth limit 8. Reset, write every chunk, finish, release the
document and read each object's `id` and `v` as signed integers.
Emit (record, selector, value) in that order. Compare valid
unique-key documents with small exact integers. Raw byte slices,
streaming output, duplicate selection, invalid offsets and
retained-capacity bounds are native-only checks.

For [measurements](workloads.md#c62--selecting-json-fields-as-chunks-arrive)
alternate variants v=0,1. Emit a compact array with 1,16,128 or
1,024 records. For record i set k=i+v and use
`{"id":K,"skip":[{"id":999}],"\u0076":V}` with K replaced by k
and V by (13k)%97, using a single JSON backslash in the key.
For the wide case append integers 0…31 to the skipped array.
Use 7- and 4,096-byte chunks in each case. Run
max(2,min(1024,⌊32768/N⌋)) documents per batch for N input bytes
in variant 0. Sum i+(1+selector)×value for each match. Repeat
variant 0 through 16,384 records outside timing to compare peak
native selector capacity with just the owned tree's node array.
Read the capacity after each feed, as both retained scratch lists
grow without shrinking.

### C63 · Ordered Hermite evaluation

Use C38's `math/interpolators/cubic_hermite.hpp`, grids, ordinates
and slopes at n=2,17,257,4097,65537. Subdivide each interval into
64 parts, globally numbering positions from 0 to M=64(n−1).
Alternate v=0,1. Single takes M−v. Sparse and spread take q=17
and 4096 positions min(M,⌊Mi/(q−1)⌋+v) at i=0…q−1. For knots,
repeat each knot min(n−1,⌊(n−1)j/63⌋+v) 64 times for j=0…63.
Compare all 82,100 value and first derivative pairs by signed
binary64 bits. These exact dyadic fixtures do not establish an
error bound on arbitrary curves.

[Time](workloads.md#c63--sorted-hermite-queries) values only,
calling the interpolator point by point after finite, domain and
order checks in the adapter. Reserve q outputs and consume the
middle and last scaled by 2²⁰ and individually truncated. Use
max(2,min(256,⌊8192/q⌋,⌊65536/n⌋)) batches. The Boost wrapper
supplies no corresponding cursor or sorted traversal.

### C64 · Batched substitution

Use C48's shifted matrix (variant 0) for n=4,16,64,129,256 and
k=1,3,8,17,64 right-hand sides. Set Xᵢⱼ=(17i+5+3j+7v) mod 29−14
for v=0,1. Form B=AX outside timing. Apply the matrix overload of
`lu_substitute` in `numeric/ublas/lu.hpp` to an owned row-major
copy of B using the same pivot checks and macros as C48. Check
input and output finiteness. Compare all 87,234 values to X and
across implementations by exact integer output after asserting
exact equality. These dyadic fixtures avoid conflating different
rounding orders with permutation or layout errors.

[Time](workloads.md#c64--multiple-right-hand-sides) alternating
variants with max(2,min(512,⌊524288/(n²(n+k))⌋)) solves. Consume
the first, middle and last output entries. The native driver
also rebuilds factors per batch, gathers and scatters individual
C48 solves and exercises widths 2,4,8.

### C65 · Tail ranks

Use `range/algorithm/lower_bound.hpp` and
`range/algorithm/upper_bound.hpp` on a vector of integer tail
values. At every insertion emit the zero-based rank and resulting
vector length. In the native trace find the newest position in the
table of tail indices recomputed on that prefix. Require exact
equality on all 21,664 rows. This checks only bound semantics.
Witness validity and optimality are checked natively.

For variants v=0,1 start the C29 recurrence at 20261222+17v and
step once per element i. Use the high 32 bits for random, i+v for
increasing, n−i+v for decreasing and the high two bits for ties.
Test both policies on n=1,7,64,257,1025. [Timed runs](sequences.md#c65--increasing-subsequences)
compare native length and witness calls. No complete Boost solver
comparison is claimed.

### C66 · Longest common subsequence

For C66–C68 compare optimal values with Boost.Graph
`graph/adjacency_list.hpp` and `graph/dag_shortest_paths.hpp`.
For every m,n=0…6 and every x=0…2ᵐ−1, y=0…2ⁿ−1 take the
binary words low bit first. Materialize the grid of vertices
(i,j) for the prefix lengths. Horizontal and vertical moves
advance one prefix by one at unit cost. For C66 allow a
diagonal step of cost zero only on equal symbols. Any path
of cost d therefore pairs (m+n−d)/2 symbols in order. Apply
`dag_shortest_paths` from the origin to recover the optimum
from the distance at (m,n). Compare both native lengths and
validate every returned projection for equality, range and
strict increase. See the [native full tables and checks](sequences.md#c66--longest-common-subsequence).
The graph comparison does not impose a tie rule or model
linear scratch. No graph timings are compared.

### C67 · Levenshtein cutoff

Use the [C66 grid](#c66--longest-common-subsequence), adding
a diagonal of cost one for unequal symbols. Path cost now
counts unit edits. Compare the full distance, then each cutoff
k=0…7, expecting the distance if at most k and −1 otherwise.
This checks every result without a banded external algorithm.
[Native checks](sequences.md#c67--banded-levenshtein-distance)
include a full shortest-path model and narrow bands.

### C68 · Edit script

Use the same [edit graph](#c67--levenshtein-cutoff) to
check the cost after replay, including final cursor positions,
equal kept symbols, unequal replacements and exact target
reconstruction. No comparison of nonunique paths or tie order.
[Native replay](sequences.md#c68--minimum-edit-script)
checks every coordinate and optimal cost.

### C69 · Predecessor search

Use Range's `range/algorithm/upper_bound.hpp`. Order job indices
by (finish,start,index). Before appending each finish to a vector
of previous finishes, emit the job index and the first offset above
its start. Compare with Kiln's order and compatible prefix length.
Require exact agreement on 139,848 rows. No external optimum or
solver timing is claimed.

Use n=7,64,1025,16385 and variants v=0,1. Step the C29 recurrence
once per job from 20261222+17v. Number bits from zero at the low
end. Random starts take bits 56…63 and durations 40…42. Touching
uses start n−1−i and duration one. Conflicting uses [0,1] for
all jobs. Instantaneous uses random starts with zero duration.
Rewards take bits 32…37 minus 16. [Time](planning.md#c69--weighted-interval-scheduling)
max(2,min(4096,⌊32768/n⌋)) native calls per batch.

### C70 · Room releases

Use C69 fixtures without rewards. Stable-sort by start, ignore
empty bookings and drive Boost.Heap's `heap/d_ary_heap.hpp`
with arity two and `std::greater` on (finish,room) pairs.
If the top finish permits reuse, pop it and reuse the room.
Otherwise use the old heap size. Push the new release. Compare
the final heap size and each original room assignment, including
−1 for empty bookings, on all 139,848 rows. The adapter supplies
the scheduling policy. Only heap operations have a Boost
counterpart. Use the same native [timing](planning.md#c70--half-open-room-assignment)
schedule as C69.

### C71 · Matrix-chain costs

For n=1…7 take all n+1 dimensions in {0,1,3}, low ternary
digit first. Use [Boost.Graph](#c66--longest-common-subsequence)
to find the shortest path on subsets of the n−1 remaining
interior boundaries. Removing boundary j multiplies adjacent
blocks bounded by the nearest remaining i<j<k, permanently
retaining 0 and n. The edge weight is dᵢdⱼdₖ. Every valid
product order is a path from the full set to the empty set
and each path is executable. Compare optimal cost and replay
the native postorder by deleting matching boundaries. The
exponential graph is a small-case oracle with no timing or
overflow comparison. Check [native costs and product order](planning.md#c71--matrix-chain-parenthesization)
by exhaustive enumeration and replay.

### C72 · Grid distances

Use Graph's `graph/adjacency_list.hpp` and
`graph/dag_shortest_paths.hpp` with directed edges, vector vertex
storage, signed 64-bit weights and PropertyMap's
`property_map/property_map.hpp`. Number vertices in row-major
order. Connect each open cell to each open right and bottom
neighbor with the destination weight. An extra source pays for
cell zero when open. Compare distance to the final cell, emitting
99887766 for no route (outside this fixture range). Exclude
overflow and exact witness choice from external comparison.

For each of the 9,418 C72 masks use (37i+7mask) mod 29−14 at
index i. Add n×(n+3) grids for n=1,3,7,16,65,257 with v=0,1
and the C69 generator stepping once per cell. Use high six bits
minus 32 as cost. Test open, mixed and completely blocked middle
row. Mixed blocks low-three-bit zeros except on the top row
and rightmost column. A fourth case sets all weights to v and
opens all cells. Compare 9,466 distances. [Time](planning.md#c72--signed-monotone-grid-paths)
n=3,16,65,257 with max(2,min(4096,⌊131072/(n(n+3))⌋)) native calls.

### C73 · Squared-error segmentation

For every length n=1…7 and every ternary word (low digit
first, mapped to −1,0,1), use [Boost.Graph](#c66--longest-common-subsequence)
on states (number of segments, prefix length). An edge from
(k,i) to (k+1,j) consumes [i,j), m=j−i>0, with integer cost
(420/m)·(mΣx²−(Σx)²). Each length divides 420. Find minimum
costs from (0,0) to (k,n) for all 1≤k≤n. Check the returned
native cuts by summing squared differences over unordered pairs
in each block, multiplied by 420/m. Require exact agreement of
these scaled costs and absolute error at most 2×10⁻¹⁴ in the
unscaled Float64 value, as in the [native enumeration](partitions.md#c73--constant-segments-by-squared-error).
This checks objectives, without constraining a choice among
equal-cost partitions. No graph timings are compared.

### C74 · Palindromic slices

For each end from left to right, then each start through that
end, compare the native rolling predicate with
`boost::algorithm::is_palindrome` on a pair of vector iterators
in `algorithm/is_palindrome.hpp`. Emit a bit per nonempty slice.
Use all binary words of lengths 1…10, plus the following driver
families through n=129. No external optimum is assumed.

[Time](partitions.md#c74--minimum-palindrome-partition) n=7,32,129,513
using v=0,1. Generate random entries with C29's recurrence at
20261222+17v, taking the high two bits after each step. For flat,
alternating and distinct take v, (i+v) mod 2 and i+v respectively.
Use max(2,min(4096,⌊262144/n²⌋)) calls. Consume the number of pieces.

### C75 · Palindrome radii

Use the C74 Boost.Algorithm iterator protocol and all 165,734 of
the same slices. For a length L slice at i test the appropriate
radius at i+⌊L/2⌋ against ⌊L/2⌋. This checks every radius-derived
predicate without requiring a matching longest-substring API.
[Time](partitions.md#c75--longest-palindromic-substring) C74's four
families at n=7,32,129,1025,65539. Use max(2,min(4096,⌊65536/n⌋))
calls. Consume start plus three times stop.

### C76 · Forward jump graph

Use Graph's `graph/adjacency_list.hpp` and
`graph/breadth_first_search.hpp`, with vector storage and directed
edges in increasing destination order. Add each edge by comparing
the positive difference to the limit. Use a tree-edge predecessor
visitor. Emit −1 for unreachable, otherwise edge count and every
path vertex. Use all 87,380 nonempty four-symbol words through
length eight and 64 length-64 arrays of ones, each with a different
single Int.max entry. Graph construction is in the adapter.

[Time](partitions.md#c76--shortest-forward-jumps) native calls as
for C75 and consume edge count or −1. With the C74 generator take
one plus the top four bits for random, one throughout for unit,
⌊n/3⌋+v for wide and ones with a zero at ⌊n/2⌋+v for blocked.

### C77 · UTF-8 validation

Use Locale's `locale/utf.hpp` and
`boost::locale::utf::utf_traits<unsigned char>::decode` on
whole buffers. Remember the iterator before each decode for
either illegal or incomplete input. Score a successful call by
scalar count and a failed call by −1 minus the valid prefix byte
length. Compare every single byte and every pair followed by
zero, one or two 80 hex bytes, plus both variants of each timed
fixture. Native checks use whole, single-byte and seven-byte
chunks. Boost receives a contiguous buffer.

For [timing](stream-text.md#c77--strict-incremental-utf-8)
produce n scalars. At i=0…n−1 put j=i+v with variant v=0,1.
ASCII uses j mod 128. Mixed uses that ASCII value, U+00A2,
U+20AC, U+10348 according to j mod 4. For malformed append
ED A0 80 or F0 90 respectively to mixed. Include complete
validation and scoring. Pinned checks count codepoints after
validation on success.

### C78 · UTF transcoding

Use Locale's `locale/encoding_utf.hpp` and
`boost::locale::conv::utf_to_utf` with `stop` and explicit
lengths. Enumerate U+0000 through U+10FFFF excluding surrogates.
Convert from char32_t to char16_t to char, then back to char16_t.
Compare complete units packed in base 65536 and bytes in base
256 per scalar. Separately require `conversion_error` for each
isolated surrogate.

[Time](stream-text.md#c78--bounded-utf-transcoding) the valid
C77 inputs. Compare fresh outputs per call with a score of
unit count plus first, middle (⌊count/2⌋) and last unsigned
unit. Boost returns a basic_string with its own reservation
and growth rules. Native fresh storage zeroes one UInt16 per
input byte or three UInt8 per input UInt16. Reuse an existing
2n-unit or 4n-byte sink for native whole and five-unit paged
calls. Check all resulting units outside the timer.

### C79 · Scalar boundaries

Walk C77's valid fixtures for both variants with Locale's
`utf_traits<unsigned char>::decode` in `locale/utf.hpp`.
Emit the byte iterator difference before each decode and the
returned scalar. Append total bytes and −1 for the end.
The adapter supplies no sampled index.

For [native timing](stream-text.md#c79--sampled-utf-8-positions)
use variant zero with max(32,min(4096,⌊1048576/n⌋)) lookups.
Start at UInt64 20261222 and update by multiplying by
6364136223846793005 and adding 1442695040888963407 modulo
2⁶⁴. Use high 32 bits modulo n. Consume the sum of scalars.
Compare strides 1, 32, 256 and pinned codepoint slices. Time
construction at stride 32 separately with the usual alternation
and consume scalar and sample counts.

### C80 · Line boundaries

Use Boost.Regex `regex.hpp` and an `sregex_iterator` with
the ordered alternatives CRLF, CR, LF on the complete byte
sequence. Append the EOF record even after a terminator. Use
every length 0…7 and ascending base-four words with digits
(low first) indexing bytes 0,255,13,10. Feed Kiln one byte
at a time with an empty feed after every byte. Compare all
record starts, terminators (0=LF, 1=CR, 2=CRLF, 3=EOF),
lengths and payloads, packing the latter big-endian into up
to 56 bits. This comparison checks the boundaries and data.
No matching streaming API or external timing is implied.

For the [native driver](stream-text.md#c80--lossless-line-reader)
let n count bytes. At each position i take k=(i+v) mod 17.
Use ASCII A+k for long lines. For mixed replace k=0,6 with CR
and k=1,13 with LF. For empty lines use CR on even k and LF
otherwise. Cross-check pinned `splitlines(keepends=True)`
with the extra final empty record where needed. Compare whole,
single-byte and 31-byte chunks including construction, delivery
and destruction. Keep each payload and sum start, length, one,
first byte when present and terminator byte sum.

### C81 · Z array

Use Boost.Range `range/iterator_range.hpp` and
`range/algorithm/mismatch.hpp`. For each n=0…9 enumerate all
ternary words low digit first. Compare the length and every
Z value to the position of the first mismatch between a suffix
and an equally long prefix. A complete match gives the suffix
length. This oracle can take quadratic work on repeated symbols.
No matching linear Z-array implementation was identified.

[Native driver](search-replace.md#c81--z-array)
uses n=1,17,257,1025,4097. Four-symbol inputs take the top two
bits after each C79 generator step seeded with 20261222+17v,
v=0,1. Equal and periodic inputs take v+(i+v) mod p at p=1,5,
with the modulo applied before adding v. Use max(2,min(4096,
⌊65536/n⌋)) calls per batch, further capped at max(2,⌊1048576/n²⌋)
for p=1,5. Compare complete vectors with independent literal
scans and check the equality budget. Sum first, middle and
last lengths.

### C82 · Rotation offsets

Use Range's `range/algorithm/rotate.hpp` and
`boost::range::rotate` on a fresh copy at each pivot. Enumerate
all pairs of length n=0…8 over {0,1} in low-bit-first order.
Include pivot zero on empty input. Emit count and every matching
offset. This checks the contract via exhaustive rotations.

[Time native searches](search-replace.md#c82--all-matching-rotations)
using C81's generators and batch sizes at n=5,65,255,1025,4095.
Rotate the target left by ⌊n/3⌋+v. For the four-symbol case
with v=1 set its last symbol to −1. Compare all offsets and
equality budget against direct modular scanning. Consume count
plus first and last offsets if present.

### C83 · Rolling wildcard matching

Use Boost.Regex `regex.hpp` and whole-string `regex_match`
on a one-to-one relabeling of seven Unicode scalars. Assign
letters a through g to a, β, ?, *, backslash, LF and 😀 in that
order. Enumerate pattern lengths 0…4 over the first five and
text lengths 0…3 over all seven, using ascending codes with
the least significant digit first. Translate an unescaped
question mark to `.` and an unescaped star to `.*`. Relabel
literals including escaped symbols, consuming the escape. Use
an invalid marker for a trailing escape. Compare all decisions
and those markers. This checks scalar semantics over the finite
alphabet. Regex byte handling, error offsets and reuse costs
are outside this comparison.

[Native driver](search-replace.md#c83--reusable-wildcard-patterns)
uses C77 sizes and batch counts. Match star plus escaped question
mark against n−1 copies of β and a question mark or exclamation
mark. Match 32 copies of star-a followed by star-Z against n−1
copies of a followed by Z or z. Finally match 129+v stars against
n copies of a or b. Check results by construction and consume
the Boolean. Time compiling and matching together against reuse
with a fresh row per match.

### C84 · Range replacements

Use Algorithm's `algorithm/string/replace.hpp` and
`boost::algorithm::replace_range` with Range's
`range/iterator_range.hpp`. Recompute iterators before each
reverse-order replacement. On the first n ASCII lowercase letters,
n=2…12, enumerate all 0≤a<b≤c<d≤n. Replace [a,b) by empty
or é and [c,d) by empty or U+1F600 followed by NUL. Emit length
and every unsigned byte.

[Time native edits](search-replace.md#c84--original-offset-edits)
against rebuilding a String for every reverse splice. Use C81
periodic batch sizes and n. Cycle ASCII lowercase from variant
v. At multiples of eight replace up to three bytes with é,
insert a then β at the same offset, or delete up to six bytes.
Copy the initial String in both paths and consume length plus
first byte if present.

### C85 · Incremental CSV

Compare valid rows with Boost.Regex `regex.hpp`. For each
ordered triple of fields join the wire tokens with commas.
The unquoted choices are empty and a. The quoted choices
encode empty, b, `a,b`, `a"b`, CR, LF, CRLF and one
double quote (ASCII 34). Use unquoted empty, quoted empty,
unquoted a and the remaining quoted choices in order.
Try LF, CR, CRLF and no final terminator. Feed one byte at a
time in Mojo. In the adapter use `regex_search` with
`match_continuous` on each complete field, matching a quoted
sequence of nonquotes or doubled quotes, or a run of nonspecial
bytes. Verify the delimiters. Strip enclosing quotes and use
`regex_replace` to undo quote doubling. Compare record starts,
[C80 ending codes](#c80--line-boundaries), field counts and
all original field starts, lengths and packed bytes. Malformed
input and incremental delivery have no corresponding check here.

[Native driver](record-formats.md#c85--quoted-csv-input)
repeats a CRLF row n=1,17,257,4097 times. Plain fields are a
(or b), empty, c. Quoted fields are a,b (or a,c), x followed
by quote then y, and u followed by CRLF then v. Empty rows
contain seven or eight empty fields. Verify every decoded byte
and record start before timing. Use max(2,min(4096,⌊8192/n⌋))
calls per batch. Consume starts, field counts, lengths and
first bytes. Compare whole and seven-byte chunks with reader
setup and teardown.

### C86 · Bounded CSV writer

For ordered triples of empty, a, space, `a,b`, `x"y`, CR, LF,
CRLF, two double quotes and backslash followed by a, use
Boost.Regex `regex.hpp` to detect the four special bytes by
`regex_search`. For a match, double quotes by `regex_replace`
and enclose in quotes. Join via Boost.Algorithm
`algorithm/string/join.hpp` and append CRLF. Compare lengths
and complete bytes to Kiln at sink widths 1,3,7. This checks
encoding only. No bounded writer or streaming timing is assumed.

[Native driver](record-formats.md#c86--bounded-csv-output)
uses C77 sizes and batch counts. Surround an n-byte field of
A or B with two empty fields. Leave intact, replace the last
byte with comma or CR, or replace even positions with quotes.
Check every output byte before timing. Include writer creation
and reuse a 2n+6 byte destination. Compare one span against
five-byte pieces and consume size plus middle byte.

### C87 · Bounded INI

Use PropertyTree's `property_tree/ptree.hpp` and
`property_tree/ini_parser.hpp`, with `boost::property_tree::read_ini`
on an istringstream using the classic locale. No empty named
sections or lone CR breaks in the shared domain. Compare root
child count and every section, key and value. Prefix each of
five failures with 0…32 CRLF comment lines. Compare line numbers
for a duplicate key, repeated populated section, missing equals,
empty key and missing closing bracket.

[Time](record-formats.md#c87--bounded-ini-sections) n=1,17,257,1025 entries
with max(2,min(512,⌊2048/n⌋)) parses per batch. Start with a
semicolon comment. Use tab-prefixed k followed by i=0…n−1,
space-equals-space then v followed by i+variant, equals-x and
space CRLF. Use flat input or add a padded LF header s followed
by ⌊i/8⌋ every eight entries. Include stream or reader setup,
dictionary or tree allocation and release. Keep the tree and
count top-level keys and named sections. Only native enforces
the configured limits.

### C88 · JSON Lines

Use JSON's `json/parse.hpp`, `json/serialize.hpp` and
`json/src.hpp` with Charconv's `src/to_chars.cpp` as for C18.
Split at LF, removing a CR immediately before LF. Apply
`boost::json::parse` with error code per row and `serialize`
plus LF on success. Compare starts, line numbers, LF flags,
validity and all emitted bytes. For i=0…256 use an object with
id i and s containing a, escaped LF and b. Follow with an array
with trailing comma, blank, array of true and null separated by
comma and CR, quoted β and two objects on one line. End with
unterminated false. Native input widths 1,2,7,31,4096 with a
three-byte output sink. Error categories, duplicate handling
and arbitrary numeric spellings remain native checks.

[Time native reading and emission](record-formats.md#c88--json-lines)
for n=1,17,257,1025 records. Use a single member i with value
index+variant. For mixed records substitute a comma alone in
an array at index mod 4 equal to variant. Use LF or CRLF and
leave the last line unterminated. Compare whole input and 32-byte
sinks with 11-byte input and three-byte sinks. Sum starts, line
numbers and emitted lengths plus LF value, or subtract one on
error. Use max(2,min(1024,⌊2048/n⌋)) batches of work per sample.

### C89 · Signed radix

Reuse the [Sort revision and headers](#boostsort-integer-keys).
Check sign-normalized UInt64 with spreadsort integer_sort and
original indices by signed key with flat_stable_sort. Check
key agreement before emitting n then signed keys and original
indices in stable order. Use n=0,1,2,17,257,4097,65539. Generate
as C81, interpreting each state as signed 64-bit for random
or top three bits minus four for ties. Cycle from offset v
through Int.min, zero, Int.max, −1, one, Int.min+1 and Int.max−1
for extremes. Descending uses n−i, ascending uses ⌊i/3⌋.

[Time](ordering.md#c89--reusable-signed-radix-sort) all except
descending at n=1,17,257,4097,65539. Use max(2,min(4096,⌊32768/n⌋))
calls per batch. Copy inputs then sort with fresh scratch,
reserved scratch, pinned stable sort or flat_stable_sort.
Consume n plus the low 16 bits of first, middle and last.

### C90 · Inversions

Use Range's `range/algorithm/merge.hpp` and
`range/algorithm/lower_bound.hpp`. Recursively sort each half
of the original indices. For each sorted left index add its
lower-bound position in the right half under the value order.
Use `boost::range::merge` on those halves. Emit n and the count
then all indices on C89's differential fixtures. This combines
two operations in the adapter.

[Time native counting](ordering.md#c90--inversion-counts)
against enumeration plus pinned stable index sorting. Use
random, ties, descending and ascending at n=1,17,257,1025,4097,
with max(2,min(4096,⌊1048576/n²⌋)) calls per batch. Consume
the count and middle index. Check full index order, count and
comparison bound before timing.

### C91 · Several ranks

Use Range's `range/algorithm/nth_element.hpp` on new indices
for each rank with value then original-index ordering. Use C89
nonempty differential inputs. Request n−1, zero, ⌊n/2⌋ twice,
then (179i+11) mod n for i=0…16. Compare both index and value.

[Time native selection](ordering.md#c91--several-stable-ranks)
against pinned stable sorting at C89 timing sizes and batch
counts. For k=3 or 63 on random and k=63 on ties request
⌊((17i mod k)n)/k⌋ for 0≤i<k and add ⌊n/2⌋ twice. Check all
indices and count comparisons. Consume first and last indices.

### C92 · Stream heads

Use Heap's `heap/d_ary_heap.hpp` with arity two and a minimum
tuple of value, source and position. For k=0,1,2,7,31 and
v=0…10, source s has (7s+3+v) mod 11 values ⌊i/2⌋+(s mod 5).
For every output limit compare accepted triples, completion and
all final cursors. Cancellation is implemented in the adapter.

[Time native merging](ordering.md#c92--stable-cancellable-merge)
against scanning all heads. Use C89 timing sizes and batches.
Assign i to source i mod k with value ⌊(i+v)/8⌋. Use k=1,8,64
to exhaustion and k=64 stopping at ⌊n/4⌋ accepted elements.
Include cursor initialization. Keep final positions and consume
the accepted count plus sum of accepted triples.

### C93 · Earliest extrema

Use Range's `range/iterator_range.hpp` and
`range/algorithm/{min,max}_element.hpp`. Rebuild each clipped
trailing range for widths 1,2,3,7,32,63,256,1026 and compare
both absolute positions and both values. Generate 1,025 items
per fixture for v=0,1. Starting at 20261222+17v, advance a
wrapping UInt64 by multiplying by 6364136223846793005 and
adding 1442695040888963407. Use high 16 bits minus 32768,
high three bits minus four, i+v, or i mod 31 with positive
sign for odd i+v and negative otherwise.

[Time native windows](rolling.md#c93--earliest-extrema) against
fresh scans at n=1,17,257,4097,65539. Alternate v across
max(2,min(4096,⌊4096/n⌋)) streams per batch, including setup
and teardown. Use random width 1, ties 31, random and sorted
255. Consume both indices and values after each insertion.
The Boost checks in C93–C95 compare reconstructed windows only.

### C94 · Central pairs

Rebuild every C93 comparison window as a vector of doubles
and use Math's `math/statistics/univariate_statistics.hpp`
median. Compare twice that result with the sum of the two
central sample values. All intermediates here are exactly
representable. This checks only the average of the pair.

[Time native medians](rolling.md#c94--exact-central-pair)
with C93's recipe through n=4097 and replace width 255 by
256. Compare with sorting a fresh window in a reused buffer.
Consume both members of every pair.

### C95 · Frequencies

Count each C93 comparison window from scratch in Unordered's
`unordered/unordered_flat_map.hpp` using signed 64-bit keys
and counts. Compare size and count of the newest key.

[Time native distinct counts](rolling.md#c95--distinct-counts)
at C94 sizes, widths and distributions. Rebuild a fresh stdlib
Set per window in the comparison. Sum all distinct counts.

### C96 · Time windows

Check the inclusive boundary with Boost.Range
`range/algorithm/lower_bound.hpp`, `range/iterator_range.hpp`
and `range/numeric.hpp`. Retain the complete timestamp and
value prefixes. Locate the first time at least now−duration
and use `boost::accumulate` on the corresponding suffix each
time. Use Boost.Multiprecision `multiprecision/cpp_int.hpp`
and `int128_t` for timestamp subtraction and aggregation. Emit
live count, sign bit, then quotient and remainder of the
magnitude by 2⁶³.

Use durations 0,1,17,100,Int.max. For i=0…1024 use
⌊i/3⌋+1000⌊i/257⌋−1000 except for the first six times
(Int.min+⌊i/3⌋) and last six (Int.max−⌊(1024−i)/3⌋).
Use four value streams, all Int.max, all Int.min, alternating
from Int.min, and ((17i+5) mod 31)−15. Compare the result
after advancing to each time and again after insertion, then
advance once to Int.max. The external check covers totals,
multiplicity and inclusion, with no streaming time, space
or rejection comparison.

[Time native aggregation](rolling.md#c96--inclusive-time-windows)
using C93 sizes and batches. Set time to ⌊i/3⌋+1000⌊i/257⌋.
Use durations 0,17,100 and random, tied, random inputs respectively.
Compare with backward scans to the first excluded timestamp.
Sum all totals, which fit Int on these bounded fixtures.

### C97 · Reservoir draws

Use Random's `random/uniform_int_distribution.hpp` on [0,i−1]
for sample positions i=k+1 through n. Generate UInt32 engine words
from the high half of the C93 recurrence with v=0,1. The native
adapter uses buckets of size ⌊2³²/i⌋, rejecting out-of-range
quotients. Compare every draw and final reservoir slot to the
first k entries of a full list after swapping each new element
with the selected index. The engine adapter and swaps are local
models. Boost supplies the uniform distribution.

[Time native sampling](resampling.md#c97--single-pass-reservoir)
at n=1,17,257,4097,65539 with k=1,min(n,17),max(1,⌊n/2⌋).
Use input 0 through n−1. Alternate precomputed draws across
max(2,min(4096,⌊65536/n⌋)) streams. Include construction,
sample transfer and disposal for the reservoir and full swap
model. Consume both endpoint slots and k.

### C98 · Integer alias tables

Use Random's `random/discrete_distribution.hpp` with int outcomes
and unsigned 64-bit weights. Multiply the decoded integral
`probabilities()` entries by n and compare to native ticket counts
reconstructed from every cut and alias. Check all nonzero weight
vectors over 0…3 through length six plus the timing fixtures for
n>1. This covers categorical mass. Internal table layouts and
engine consumption can differ.

[Time native draws](resampling.md#c98--exact-integer-alias-sampling)
on C97 sizes with weight 1+(17i mod 31), either dense or zero
unless i is divisible by seven. Compare building per batch with
reuse. For j=0…256 use column (71j+v) mod n and ticket (97j+13v)
mod T. Alternate v across max(2,min(128,⌊65536/n⌋)) batches and
sum all returned categories. These deterministic queries test cost.

### C99 · Bootstrap statistics

For n=1,2,3,7,32 and B=1…257, generate B rows of n draws
using the high 32 bits of the continuous C93 generator at v=0
modulo n. Use observation 3i−7 and sum each resample. Compare
the minimum, doubled median and maximum against Range extrema
as in C93 and Math median as in C94. Modulo inputs are replay
fixtures. Boost covers the summaries only.

[Time native bootstrap quartiles](resampling.md#c99--bootstrap-percentiles)
for n=8,64 at B=1,17,257,4097. Restart the generator per size.
All quartile ranks are integral here. Compare to materializing
all B rows and sorting their sums with default sort. Include
allocation and disposal. Sum both endpoints across
max(2,min(512,⌊32768/(nB)⌋)) intervals per batch.

### C100 · Omission estimates

Rebuild each omitted list at n=3,7,32,63,257,1025 using
observation (71i mod 23)−7 with shift zero or 2⁴⁴. Subtract
the known shift before calling Math's
`math/statistics/univariate_statistics.hpp` mean and variance.
Restore the shift for rounding, then compare both means relative
to that origin and both population variances. See the
[measured discrepancies](resampling.md#c100--leave-one-out-mean-and-variance).

For an independent rounding check on the shifted means, sum the
unshifted integers except the omitted observation to obtain t.
Let d=n−1. Adjacent binary64 values have spacing 1/s on this
fixture, with s=256 above 2⁴⁴ and 512 below. For each recorded
centered mean u verify that su is integral and 2|d(su)−ts| ≤ d
using integer arithmetic. Equality means a tie. The shift in
grid units is even, so use the parity of su for ties to even.
For the variances compare with (dq−t²)/d² where q is the sum
of squares of the retained unshifted integers. These numerators
and denominators fit exactly in binary64 before division.

Time both shifts at n=2,17,257,1025 against n separate native
RunningStats passes. Check every omission and consume a rounded
checksum of first centered mean and last variance. Include output
allocation. Use max(1,min(512,⌊65536/n²⌋)) runs per batch.

### C101 · Summation

Use Math's `math/tools/compensated_arithmetic.hpp` internal
`detail::two_sum_error` to accumulate correction terms in
serial order with finite and overflow checks. Record every
rounded corrected prefix as a signed 64-bit bit pattern. This
internal helper may change upstream. At n=1,17,257,4097,65539
generate n triples. Let v=((17i mod 19)−8)/16. Use (v,v,v)
or (2⁵⁸,v,−2⁵⁸). Time serial accumulation including validation
and consume 16 times the final sum. Also measure the native
32-term partition merged left to right.

[Wave 26 timings](numerical-stability.md#c101--mergeable-compensated-sums)
use max(2,min(4096,⌊65536/n⌋)) calls per batch at these same
sizes. Prepare input before timing and include result disposal.

### C102 · Normalization

Use Boost.Math `math/special_functions/logsumexp.hpp` and
`boost::math::logsumexp(first,last)` on 1,542 nonempty inputs
with finite maximum. For each n=1…257 take bᵢ=((17i+5) mod
53−26)/4 and test b, b+10,000, constant −10,000, b with
negative infinity at indices 1 mod 4, zero followed by
−50s, and alternating −10¹⁰⁰ and 10¹⁰⁰. Bound absolute error
by 10⁻¹³ times max(1,|reference|), covering the accumulation
of up to 256 exponentials and the final log and addition.
For nonempty −50 tails also require positive mass on the log
scale and relative error at most 10⁻¹³. This checks only log
mass. Empty input, infinite maxima, NaNs and softmax including
splitting at multiple infinities remain outside this comparison.

[Time native softmax](numerical-stability.md#c102--stable-exponential-weights)
with the C101 sizes and batches. Generate (17i mod 21)−10 plus
zero or 10,000. Compare to allocating weights from exp(x−log_sum_exp(x)).
Check every entry within 2×10⁻¹², keep both lists and consume the
rounded sum of first and last weights times one million.

### C103 · Norms

Use Math's `math/tools/norms.hpp` l1_norm and l2_norm for
n=1…257, v=0…3. Generate xᵢ=s((17i+v mod 53)−26) where
the remainder applies to 17i+v, at s=1,10²⁰⁰,10⁻²⁰⁰.
Compare norms divided by s. Also evaluate L2 on x/s. Record
all direct underflows separately from the other comparisons.

[Time L2](numerical-stability.md#c103--scaled-vector-norms)
on C101 sizes and batches at v=0 with finite input and output
checks. Omit the mismatching scale from paired measurements.
Also time native repeated hypot for all three scales. Consume
the rounded norm divided by s times 100.

### C104 · Central differences

Compare Math's `math/differentiation/finite_difference.hpp`
finite_difference_derivative of order two, requesting an error
estimate, on t³−2t+1 and exp(t) for t=i/1024, i=−4096…4096.
Scale differences by max(1,|reference|). Automatic steps differ.
Check estimates for finiteness and sign only.

[Time native cubics](numerical-stability.md#c104--central-differences)
with C101 sizes and batches at t=((i mod 65)−32)/8. Compare
automatic and fixed 2⁻¹⁶ steps. Keep estimates and consume
rounded 100 times the slope plus 300, and the evaluation count.

### C105 · Positive definite systems

Use uBLAS `numeric/ublas/{matrix,vector,triangular}.hpp` with
row-major doubles and checked lower and upper inplace_solve.
Generate L with diagonal 2 and first subdiagonal 1/4. Use
b=LLᵀx where xⱼ=(17j+v mod 13)−6 for v=0…4, n=1…64.
Compare solution bits after normalizing zero signs. Only
substitution is covered externally.

[Time native solves](linear-systems.md#c105--cholesky-factorization)
at n=1,4,16,64,128 for all-ones solutions. Include the factorization
in the rebuild path. Consume both endpoint values and n. C105–107
use max(2,min(4096,⌊32768/n²⌋)) calls per batch.

### C106 · Compact QR

Although no matching compact unpivoted QR was identified, check
the thin factors and both applications with Boost.uBLAS
`numeric/ublas/matrix.hpp`, `numeric/ublas/matrix_expression.hpp`
and `numeric/ublas/operation.hpp`. Let d be 2,4,8 and m=d².
Take n=1,m−1,m and v=0,1. Start with the first n columns of
the m×m Walsh matrix U. Its entry (i,j) is (−1) raised to the
number of ones in the bitwise AND of i and j, divided by d.
Negate rows with (i+v) mod 3=0. Distinct columns are orthogonal
by pairing rows differing in a bit on which the columns disagree.

Use an upper triangle R with diagonal (2+i mod 4)/2 and
strict upper entries (((5i+3j+v) mod 7)−3)/64. Native code
forms A=UR by direct sums. The adapter uses `prod` for UR,
UᵀA, Uy and Uᵀx, with yⱼ=((31j+v) mod 13)−6 and
xᵢ=((17i+3v) mod 11)−5. All reference sums are exact dyadics.
Normalize each native Q column and corresponding R row by the
sign of its diagonal to select the unique positive-diagonal
thin QR. Compare the m×n thin Q by applying Q to basis vectors,
all of R, Qy with trailing zeros in y and the first n entries
of Qᵀx, adjusting signs consistently. Require 2×10⁻¹² absolute
agreement for up to 64 reflections of these bounded vectors.
This comparison excludes the choice of orthogonal complement
and rank-deficient inputs.

[Time applying Qᵀ](linear-systems.md#c106--compact-householder-qr)
to ones, with or without rebuilding. Use C105 batches through
n=64. For m=2n set Aᵢⱼ=((17i+31j+ij) mod 23−11)/128 plus two
on the diagonal. Consume length and 1,000 times the endpoint sum.

### C107 · Least squares

Compare the one-predictor case with Boost.Math
`math/statistics/linear_regression.hpp` and
`statistics::simple_ordinary_least_squares`. For n=2…129 use
the four predictors xᵢ=i−⌊n/2⌋, (i mod 5)−2, 2(i mod 2)−1
and n−1−i. Index these choices by v=0…3. Set yᵢ=3xᵢ−9+
((11i+v) mod 5). Compare intercept and slope for all 512 fits,
also checking against independent integer normal-equation sums
on this bounded full-rank domain. Require absolute coefficient
differences at most 10⁻¹², allowing for rounding during reduction,
reflection and substitution. The Boost routine uses covariance,
so it does not check the QR representation, rank threshold or
general multi-column solve. A25 is absent from this branch.

[Time native least squares](linear-systems.md#c107--least-squares-with-reusable-qr)
using the C106 matrices and batches with right-hand side A times
ones. Check each coefficient within 10⁻¹² and consume results
as in C106. Compare reuse against constructing fresh factors.

### C108 · Tridiagonal systems

Compare with pivoted uBLAS `lu_factorize` and `lu_substitute` in
`numeric/ublas/lu.hpp` on a dense copy, with type checks off
and index checks on. For n=1…65 and v=0…3, set diagonal i to
4+(i+v) mod 3 and bᵢ to (17i+5v) mod 23 − 9. Use lower −1.25
for odd v and 1 otherwise, upper 0.5 for v<2 and −1 otherwise.
Compare all solution entries with tolerance 10⁻¹³ times
max(1,|LU|) and require each absolute native residual below 10⁻¹³.
The row dominance margin is at least 1.75. Index-specific no-pivot
failure requires a separate native check.

The [native driver](linear-systems.md#c108--tridiagonal-elimination)
uses diagonal 4, adjacent diagonals −1 and a right-hand side
for the all-ones solution. Check each element within 10⁻¹⁴.
Use C101 sizes and batch counts and consume 100 times the sum
of endpoint values rounded to an integer. No timing claim.

## Kiln comparison protocol on Mojo 1.3

The following comparisons use the [Boost superproject HEAD on 2026-12-21](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
at `0a88d6c4156283adb7e9333321bae8c9824a443c` and its module gitlinks.
Keep the checkout, Boost Software License 1.0, notices and C++ adapters
under ignored `sources/`. From the superproject run
`git submodule update --init --depth=1 --jobs=4 libs`. Pass every
`libs/*/include` and `libs/numeric/*/include` directory with `-I` and
check the compiler dependency file for stray system Boost headers.
Use the [Mojo 1.3.0 stdlib](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
at `10bc34d0f7556a865a901890a862fc7d1e4fe06b`, Apache 2.0 with LLVM
Exceptions. File paths below are relative to that stdlib or the indicated
Boost module's `include/boost/`. The collection and algorithm package
initializers identify the public stdlib overlap. The
[Mojo manual](https://mojolang.org/docs/manual/metaprogramming/) and
[metaprogramming article](https://www.modular.com/blog/metaprogramming)
inform compile-time policies. Verify syntax with Mojo 1.3.0 (421b1046).

For each component use an independent pair of drivers in
`experiments/<component>/tests/boost_trace.mojo` and
`sources/<component>/compare.cpp`. Build from the project root using
`pixi run --locked mojo build -O3 --fp-mode contract=off -I src` and
`g++ -std=c++17 -O3 -ffp-contract=off -DNDEBUG` with the includes above.
Write decimal integers separated by spaces and LF after each row. Keep
the outputs under `profiling/<component>/`. Unless specified otherwise,
compare with `cmp`. Each random step below advances unsigned 64-bit state
as `s = 6364136223846793005*s + 1442695040888963407` modulo 2⁶⁴ before
using it. The native suite runs without any comparison files.

### Single-thread measurements

The component tables below and in the linked contracts use Linux x86-64
logical CPU 3 (`taskset -c 3`) under the powersave governor. Intel is a
Core Ultra 7 255H performance core with AVX2. AMD is a Ryzen Threadripper
PRO 9955WX core with AVX-512, sharing a core with logical CPU 19.
The Intel runs held the shared CPU lock. Clock frequency, background load
and sibling activity were uncontrolled. Each host built locally with
Pixi 0.85.0, the same source and lockfile, and the trace flags above.
Mojo targets the host by default. GCC 16.2.1 (Intel) and 13.3.0 (AMD)
use their default x86-64 targets. Treat external timings as context given
the different compilers and ISA defaults. Compare a native optimization
with its same-host scalar baseline. ARM64 Linux and Apple Silicon remain
unverified.

Unless specified otherwise use two warmup batches and nine timed batches,
a monotonic nanosecond clock, setup and validation outside the timed region,
and report median (minimum–maximum). Consume each timed result and compare
checksums before interpreting times. Store scratch drivers in
`experiments/<component>/bench.mojo` and `sources/<component>/bench.cpp`,
raw samples in `profiling/<component>/{intel,amd}/`. Rebuild both as for
the traces and use one worker per run. Timings cover only the recorded
input distributions and sizes.

### Boost.Histogram regular axis

[Histogram](https://github.com/boostorg/histogram/tree/f9017f94684583eeef80eb230768c932a8a6e76c)
`f9017f94684583eeef80eb230768c932a8a6e76c` supplies
`histogram/axis/regular.hpp`, `histogram/make_histogram.hpp` and
`histogram/histogram.hpp`, with bulk fill in `histogram/detail/fill_n.hpp`.
Use `axis::regular<double>` with default flows
and `make_histogram_with(std::vector<uint64_t>{}, axis)`. Use unit fills
and zero-based indices, mapping underflow to −1 and overflow to B only
in the trace. The native suite uses `collections/counter.mojo` to count
independently derived labels, `collections/list.mojo` and
`collections/span.mojo` for ownership and input, and `utils/numerics.mojo`
for neighbors. See the [contract](histogram.md).

1. Seed once with 20261221. For B in 1, 2, 3, 7, 16, 31, 64, 257, use
   (low, high) in (0,1), (1,17), (−1,1), (0,2), (3,203), (7,8), in order.
   Emit `axis B low high`.
2. Begin with −∞, −0, +∞, NaN. For i from 0 through B append the predecessor,
   value and successor of `low + (high-low)*i/B` in binary64. Append 4096
   values `low + (high-low)*(Int(s>>48)-16384)/32768`, one step each.
3. Emit `value index` per observation. Fill Kiln in a batch and Boost with
   each observation. Emit `count frequency` for slots −1 through B. Check
   every stored count against its own index stream before comparing streams.
4. Both CPUs agreed on all 203,802 labels within each engine. Across engines
   203,786 agreed. For each B, the predecessor of 0 on [0,2) normalized to
   negative zero in Boost (first bin) and the predecessor of 1 on [−1,1)
   normalized to one (overflow). Kiln uses the original endpoints and
   classified those values as underflow and last bin respectively. The
   16 differences explain all differences in the 2,382 counts. Complete
   output SHA-256 values were
   `7f369b0a50f6a0c362aef9441f88276ae09d396c8c95c9ded9003d1d44f82417`
   for Kiln and
   `e2cd96f74608c3c05ba84c9307f425b30dfa0b25c18259e52a03cf2636c115dc`
   for Boost.

### Boost.Container static vector

[Container at 4b9cff56](https://github.com/boostorg/container/tree/4b9cff56a71d530eb17156edb66cea3f33dfd64c)
`4b9cff56a71d530eb17156edb66cea3f33dfd64c` supplies
`container/static_vector.hpp`, `container/vector.hpp`, `container/options.hpp`
and `container/throw_exception.hpp`. Follow the
[Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
Use `static_vector<int64_t,N,static_vector_options_t<throw_on_overflow<true>>>`
and `StaticVector[Int,N]`. Mojo inspection covers
`collections/{list,array,span,optional}.mojo`,
`memory/{maybe_uninit,memory,pointer}.mojo` and `iter/__init__.mojo`.
See [StaticVector](static-vector.md) for lifetimes and measurements.

1. For N = 0, 1, 3, 17, 65 start empty, seed 20261221. At steps 0 through
   3999 advance once. With current length n, set op = (s >> 32) % 13,
   x = Int(s % 1001) − 500 and i = (s >> 16) % (n + 1).
2. For op < 7, skip if full. Otherwise insert x at i for op < 3 or append x.
   For 7 ≤ op ≤ 10, skip if empty. If i = n, pop last. Otherwise if op = 10
   assign step at i, else remove i. Save the selected value before erasing
   in C++. For op = 11 copy, clear and move back. For op = 12 clear.
3. After each step emit the removed value (999 when absent), size, then
   values in order. Separately clear and append 0 through N−1. Test one
   checked push when full as in Boost's `test/static_vector_test.cpp`.
   Catch `boost::container::bad_alloc` or the native append error. Emit the
   rejection flag in place of the removed value, followed by size and values.

Both targets matched byte for byte on all 20,005 lines, including all
five rejections. SHA-256
`944fe7c584f5ea7c988a1dfd8a6028eb57962486c62bf9dd5af37b33f88582b3`.

### Boost.MultiIndex two views

[MultiIndex](https://github.com/boostorg/multi_index/tree/ba30d1e16e3623c4f17c6b4f089cadb68901fa35)
`ba30d1e16e3623c4f17c6b4f089cadb68901fa35` supplies
`multi_index_container.hpp`, `multi_index/{hashed_index,ordered_index,member}.hpp`
and `multi_index/detail/ord_index_impl.hpp`. Follow the
[Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
Inspect `collections/{dict,list,span}.mojo` and `builtin/sort.mojo`.
Use a `multi_index_container` of three signed 64-bit fields with
`hashed_unique` on id followed by `ordered_non_unique` on priority.
Use insert, hash find, replace through that iterator, erase by id, and
two ordered lower bounds. See the [native contract](multi-index.md).

1. Run twice from empty, once with each engine's default hash, once with
   constant 3. Seed each with 20261221. Advance once for step 0 through
   4095. Let f(b,m) = (s >> b) % m. Set old = f(0,127), new = f(8,127),
   op = f(16,5), p = f(24,17) − 8, lo = f(32,23) − 11, hi = f(48,23) − 11.
   For steps < 160 force op = 0 and new = step % 127. From 3900 force
   op = 4 and old = step % 127.
2. For op < 2 insert (new,p,step). For op = 2 or 3 replace old with this
   record, setting new = old for op = 3. A missing target fails.
   For op = 4 erase old.
3. Emit step, success (0 or 1), size, then the code for each present
   id in 0…126. Code = ((priority + 8) × 127 + id) × 4096 + stamp,
   where stamp is the insert or replacement step. For both [−9,9) and
   [lo,hi) append count then codes, treating reversed bounds as empty.
   Check monotone priorities before sorting codes within equal priorities.
   This normalizes Boost ties, which can differ after replacement.
4. Both hosts matched all 8,192 rows, SHA-256
   `2e84730fb53080ed4fac15530d292faf592d940ad69df5a9f274621304e49be9`.

### Boost.CircularBuffer

[CircularBuffer](https://github.com/boostorg/circular_buffer/tree/6b36a49b8dd625c77501e71f20bc1bc1189a917d)
`6b36a49b8dd625c77501e71f20bc1bc1189a917d` supplies
`circular_buffer.hpp`, `circular_buffer/base.hpp` and
`circular_buffer/details.hpp`. Follow the
[Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
Inspect `collections/{deque,list,span}.mojo`,
`memory/{alloc,maybe_uninit,pointer}.mojo` and `iter/__init__.mojo`.
Use `boost::circular_buffer<int64_t>` and `CircularBuffer[Int]`.
The [native contract](circular-buffer.md) covers ownership separately.

1. For C in 0,1,2,3,7,16,17,31,64,129 start empty with seed 20261221.
   Advance once per i in 0…4999. Set op = (s >> 32) % 23. For
   i < 3C force 0, for 3C ≤ i < 6C force 1 and for 6C ≤ i < 9C force i % 2.
2. Default the result to 5000. For op < 16 push i, for 16…19 pop.
   Even selects the back, odd the front. Before a full push save the old
   opposite end as the result, or i for C = 0. Boost discards that input.
   On pop emit the removed value. For empty pop skip Boost's invalid call
   and check that Kiln raises, emitting 5001.
3. For op 20 or 21 on a nonempty ring select s % size. Assign −i for
   op 20 or return the value for 21. For op 22 clear twice. Emit C, i,
   result, size and all values in front-to-back order after each step.
4. Both hosts matched all 50,000 lines byte for byte. SHA-256
   `855ad39509a26dfb350d50d8773b8443f12b9b8100ab1ebcd379e83b8cbd4c2a`.

### Boost.Bimap two unordered sides

[Bimap](https://github.com/boostorg/bimap/tree/87f5f8105191fdd334cdfd20c680933f00ab2e24)
`87f5f8105191fdd334cdfd20c680933f00ab2e24` supplies `bimap.hpp`,
`bimap/bimap.hpp`, `bimap/unordered_set_of.hpp`,
`bimap/views/unordered_map_view.hpp` and `bimap/detail/map_view_base.hpp`.
It uses [MultiIndex](#boostmultiindex-two-views) at the same gitlink
`ba30d1e16e3623c4f17c6b4f089cadb68901fa35`. Follow the
[Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
Inspect `collections/{dict,_swisstable,list}.mojo` and `hash/hash.mojo`.
Use `boost::bimap` with `unordered_set_of<int64_t,H>` and
`unordered_set_of<int64_t,G>`. See the [native contract](bimap.md).

1. Run from empty using the engines' default hashes, constant 17 only
   on the left, only on the right, and on both sides. Reset seed to
   20261221 for each run. Advance once per i in 0…3199. Let
   f(b,m) = (s >> b) % m. Set l = f(0,97), r = f(8,97),
   op = f(16,9), new = f(32,97). For i < 97 use op = 0, l = i and
   r = 96−i. At i = 1400 clear twice and return 0. For i ≥ 3000
   use op = 6 and l = i % 97.
2. For op < 4 insert (l,r). Use Boost's two find results before insertion
   to distinguish inserted, same pair, left conflict, right conflict and
   cross conflict (codes 0…4). Verify its insertion flag agrees.
   For op 4 or 5 use the corresponding view's `replace_key` to rename
   l or r to new, failing if absent. For op 6 or 7 erase by l or r.
   Emit 1 on successful rename or erase, 0 on failure. For op 8 emit
   98 × (right partner of l + 1) + (left partner of r + 1), using −1
   for absent partners.
3. Emit i, result, size and all present left and right pairs in ascending
   left order, probing 0…96. Check each inverse and the count. Both hosts
   matched all 12,800 lines. SHA-256
   `630fc04795f04cb3cac2c0abbbc13bc618a45cff20face75fd1f462aca4dcf8d`.

### Boost.Graph point-to-point A*

Use [Boost.Graph fca983ec9ddb07bfc89c8da391757e09ca95bdfd](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd),
`graph/adjacency_list.hpp` and `graph/astar_search.hpp`, under the
[common protocol](#kiln-comparison-protocol-on-mojo-13). Use directed
vecS vertices and out-edges, signed 64-bit weights and distances, original
edge indices, and a visitor saving the last relaxed edge per destination
and stopping on examination of the goal. Reconstruct in forward order.
Use small weights so all sums fit. Kiln alone checks overlarge costs.

Start the common generator at 20261221. For t = 0 through 2047 set
n = 1+t%127, source = 17t%n, goal = (31t+1)%n. For j from 0 to
(t%11)n exclusive, advance once, take u = s%n, v = (s>>16)%n,
d = abs(floor(u/4) − floor(v/4)), and append u → v with weight
d + (s>>32)%6. When j%13 = 0 append the same arc with weight d too.
Run mode 0 then 1 with h(x) = mode × abs(floor(x/4) − floor(goal/4)).
Write t, mode, edge count, cost (−1 unreachable), vertex count,
vertices and edge indices. Regenerate edges and check both paths for
endpoints, unique vertices, arc identity and sum, empty on failure.
Require equal costs across modes and libraries. On both CPUs all 4,096
queries agreed, including 914 unreachable and 80 trivial. There were
28 different valid optimal paths. See [measurements](astar.md).

### Boost.Geometry nearest boxes

Use [Boost.Geometry f39de8c30322067d0ed2c99b52ab9a140ea53c66](https://github.com/boostorg/geometry/tree/f39de8c30322067d0ed2c99b52ab9a140ea53c66)
and the [common protocol](#kiln-comparison-protocol-on-mojo-13).
Include `geometry.hpp` and `geometry/index/rtree.hpp`. Pair Cartesian
double boxes with integer IDs, use `quadratic<8,4>`, insert sequentially
and call `query(nearest(point,k), back_inserter(hits))`. Kiln uses
`RTree[Int,2,8]`. Restrict this comparison to small integer coordinates
with exactly representable squared distances. Boost admits arbitrary
cutoff ties. The native oracle uses `builtin/sort.mojo` on an independent
live list. The queue adapter uses `collections/binary_heap.mojo`.

Seed the common generator with 20261221. At i = 0 through 2999,
clear before each multiple of 250, advance once, take x = (s>>16)%31
and y = (s>>32)%29. Insert ID i from (x,y) to (x+s%4,y+(s>>5)%3).
If (i%250)%3 = 2 remove the oldest live record. Query (y,x) for
k = 1, 7, 23 in that order. Write i, k, then returned IDs in library
order. Recreate live records, rank by squared clamped gaps then ID,
require Kiln's exact prefix and check Boost for unique live IDs and
the same sorted distance multiset. This includes every record strictly
inside the cutoff. All 9,000 queries passed on both hosts, with 1,085
different eligible tie sets. See [measurements](r-tree.md#nearest-closed-boxes).

## Kiln blue1 expansion and Horizon

The [expansion appendix](blue1/references.md) records the original Boost
comparisons. The [entry audit](blue1/audit.md) and
[full-output replay](blue1/references.md#horizon-audit-replay) revisit B01–B32.
The [Horizon appendix](blue1/horizon.md) records D-series contracts, matched operations, replay procedures and comparison gaps.

## Boost.Integer: extended-range integer factors

E001 uses the [common factor contract and comparison procedure](e-series/integer-factors.md)
with the pinned Boost.Integer module and the native signed-domain extension.

E002 extends this module with [signed Bézout certificates](e-series/bezout.md)
and compares positive inputs against Boost's extended Euclidean operation.

E003 uses [checked integer power bounds](e-series/integer-bounds.md) and
compares the positive-input logarithm against Boost.Integer.

E004 uses [compile-time bit field masks](e-series/bit-field-masks.md) and
compares their values with the pinned Boost.Integer mask templates.

## Boost.QVM: fixed vector and matrix policies

E005 uses [borrowed fixed vector adaptation](e-series/fixed-vector.md), with
std::array trait comparisons at the pinned QVM revision.

E006 uses [alias-safe vector permutations](e-series/vector-swizzle.md), with
Boost.QVM swizzle proxies assigned through an independent snapshot.

E007 uses [signed cross products](e-series/cross-product.md), with exact wide
integer and checked floating arithmetic policies compared on small inputs.

E008 uses [fixed-shape row and column vector transformations](e-series/vector-matrix.md)
with QVM fixed rectangular matrices and matched native coordinate policies.

E009 uses [compile-time strided matrix adapters](e-series/static-matrix.md),
with a custom QVM affine-layout trait compared against native fixed layouts.

E010 uses [writable row/column deletion views](e-series/minor-matrix.md),
compared with QVM's fixed matrix deletion mappings.

E011 uses [small fixed determinants](e-series/small-determinant.md), with
checked arithmetic and QVM comparison on representable 2x2–4x4 matrices.

E012 uses [checked small inverses](e-series/small-inverse.md), with fixed
matrix reconstruction and tolerance-checked QVM inverse comparisons.

E013 uses [quaternion Hamilton arithmetic](e-series/quaternion.md), comparing
moderate finite products and scaled inverses against Boost.QVM.

E014 uses [axis-angle rotations](e-series/axis-angle.md) with scaled axis
normalization and QVM `rot_quat` comparison on matched finite inputs.

E015 uses [quaternion vector rotations](e-series/rotate-vector.md), with
normalized inputs, exact row-product accumulation and QVM finite-domain comparisons.

E016 uses [short-arc quaternion interpolation](e-series/slerp.md), with
sign-aligned QVM `slerp180` comparisons on the matched domain.

## Boost.Random: local random engines

E017 uses [parameterized congruential engines](e-series/lcg.md), comparing
explicitly seeded integer streams and independent copied states with the
pinned Boost.Random module.

E018 uses [MT19937](e-series/mt19937.md), comparing the scalar-seeded stream
and block-boundary copy/skip behavior with Boost.Random.

E019 uses [integer lagged Fibonacci engines](e-series/lagged-fibonacci.md),
comparing ring recurrence, explicit seeds and copied streams with the pinned
Boost.Random block recurrence.

E020 uses [integer subtract-with-carry engines](e-series/subtract-with-carry.md),
comparing native ring updates and scalar seeds with Boost.Random and testing
full-width borrow by an independent widened model.

E021 uses [block-decimating engine adapters](e-series/discard-block.md),
with exact draw-count contracts and copied-base Boost.Random comparisons.

E022 uses [unbiased bit packing](e-series/independent-bits.md), with borrowed
and owned engine entry points, exact chunk rejection and Boost.Random streams.

E023 uses [shuffle table engines](e-series/shuffle-order.md), with exact
selection arithmetic and a documented full-width Boost divergence.

E024 uses [shifted XOR engine composition](e-series/xor-combine.md), comparing
emitted words with Boost.Random and documenting conservative shifted bounds.

E025 uses [seed material expansion](e-series/seed-sequence.md), comparing the
word mixing recurrence across size thresholds with pinned Boost.Random.

E026 uses [Sobol digital-net points](e-series/sobol.md), with configurable
native direction policies and exact Boost.Random matched integer coordinates.

E027 uses [Faure prime-base points](e-series/faure.md), comparing the native
Pascal transform and radical inverse with pinned Boost.Random under a
predeclared floating-point budget.

E028 uses [Niederreiter base-two points](e-series/niederreiter.md), generating
irreducible binary polynomials and matching Boost.Random coordinates without
shipping upstream direction tables.

E029 uses [triangular continuous sampling](e-series/triangle-sampler.md),
replacing categorical AliasSampler overlap. Matched inverse transforms and
independent fixed-seed frequency panels compare the Boost.Random law.

E030 adds [piecewise constant sampling](e-series/piecewise-constant.md).
Kiln accepts density heights, so multiply by each interval's width
before passing the corresponding masses to Boost.Random.

E031 adds [piecewise linear sampling](e-series/piecewise-linear.md)
with a density at each knot and a common scaled prefix search.

E032 adds [uniform directions](e-series/sphere.md) with a fixed result
dimension and a selectable number of simultaneous normal pairs.

### Continuous sampling panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13),
[Boost.Random](https://github.com/boostorg/random/tree/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random)
at `edf1d832230b608ab633d9e0756469a309430b68` and the headers linked
by each contract. For each configuration restart [MT19937](e-series/mt19937.md)
from 20261223 on both sides. Match the laws and inputs. The samplers
consume different numbers of words. Keep native and Boost outputs in
separate files under `profiling/`. A passing panel only covers these
fixtures and statistical limits.

* E030 and E031 use knots [0,1,2,5]. In order, the constant densities are
  [2,0,1], [1,1,1] and [0,2,0]. Linear densities at the knots are
  [2,0,0,1], [1,1,1,1] and [0,2,0,1]. For each, count 65,536 draws in
  ten bins of width 1/2 from zero, including the endpoint 5 in the last bin.
  Print mode, bin and count in order from zero. Integrate each clipped
  interval by its width times its constant height or mean endpoint height,
  then normalize by the total area. Require zero counts at zero mass,
  count errors ≤650 from expectation and pairwise differences ≤900.
  Each batch's sample mean must be within 0.04 of the analytic mean and
  the two means within 0.08. The analytic means in order are 2.3, 2.5,
  1.5 for E030 and 38/15, 2.5, 16/7 for E031.
* E032 uses 32,768 points in each of 1, 2, 3 and 8 dimensions. Print
  dimension, coordinate, mean, second moment and fraction positive.
  Append a row with coordinate −1, mean product of the first two
  coordinates (zero in one dimension), maximum absolute squared-length
  error and a trailing zero. Require finite values and absolute errors
  ≤0.02 from 0, 1/d, 1/2 and 0 respectively for the moments and sign
  fraction. Require squared-length errors ≤10⁻¹⁴ and pairwise differences
  ≤0.04. Each timed batch must sum squared coordinates to 32,768 within
  10⁻⁸ + 10⁻¹²·32768. Also consume the first coordinate and check its mean.

Time complete draws and checksum accumulation after setup. Run each
[constant](../benchmarks/piecewise_constant.mojo),
[linear](../benchmarks/piecewise_linear.mojo) and
[sphere](../benchmarks/sphere.mojo) driver on one core. Build Mojo
against `-I build` and the comparison with the additional GCC flag
`-march=x86-64-v3` on Intel. Use two warmups and seven samples per
invocation, three invocations alternating program order. Use full-precision
decimal output for floating checks. The sphere driver also times dimensions
17, 64 and 65 and compares widths 1, 2, 4 and 8 above dimension three.
Boost uses its ordinary sampler at every dimension. See the
[wave review](e-series/review-wave08.md) for results.

### Polynomial panels

[Owned polynomials](e-series/polynomial.md), [division](e-series/polynomial-divmod.md),
[monic GCD](e-series/polynomial-gcd.md) and [Estrin evaluation](e-series/estrin.md)
use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
The external reference is [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10`, with Boost Software
License 1.0. The comparison checkout uses
[Boost 0a88d6c](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c).
The [2026-12-23 HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
points to the same Math and
[Integer](https://github.com/boostorg/integer/tree/875463847808ac12696ea9f5d879b1c5b5d20918)
revisions. Only the unrelated Context gitlink differs between those
two sets of library revisions. Use the same include roots and dependency audit as the
sampling panels. On Intel add `-march=x86-64-v3` to the GCC flags.
For packaged runs, replace `-I src` with `-I build`.

All indices below start at zero. Use increasing powers. Print leading
zeros beyond the degree to preserve each fixed row shape. For E033–E035
iterate s from 0 through 255. Print s and coefficient index k followed
by the specified results. Compare the integer records byte for byte.

* **E033** uses [polynomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/polynomial.hpp)
  with signed 64-bit integers. Take seven aᵢ = (17s+3i) mod 11 − 5
  and five bᵢ = (5s+7i) mod 13 − 6. Emit the sum, difference and
  product at k = 0 through 10, then the three evaluations at x = 2
  with k = −1. All intermediates here fit on both sides.
* **E034** calls `quotient_remainder` in the same header. Supply an
  external residue type with canonical values 0 through 100, operations
  modulo 101 and division by multiplication with b⁹⁹ modulo 101 for
  nonzero b. Use the non-integer field path. For seven aᵢ = (17s+3i)
  mod 101 and four bᵢ = (5s+7i) mod 101, set b₃ = (s mod 100)+1.
  Emit quotient and remainder coefficients for k = 0 through 6.
* **E035** uses [polynomial_gcd.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/polynomial_gcd.hpp).
  Multiply the common factor [s+1, 2s+1, 1] by [1,1] and [2,1] separately
  over the same field. Call `boost::integer::gcd_detail::Euclid_gcd`
  and divide the result by its leading coefficient. Print the monic
  coefficients at k = 0 through 3. This compares the internal Euclidean
  routine. The public overloads select integer-content or floating-point
  domains and exclude this exact bounded field.
* **E036** calls `evaluate_polynomial_estrin` on a fixed double array
  in [estrin.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/estrin.hpp).
  For n in [1,3,16,33,128], s in [0,31] and j in [0,128], use n
  coefficients ((17s+3i) mod 31 − 15)/16 and x = (j−64)/64.
  Emit length index, s, j and the value. Match keys, require finite
  values and bound absolute error by 10⁻¹² + 10⁻¹² × |Boost|.

#### Polynomial timings

Use the linked Mojo drivers and separate C++ programs. The machine,
affinity and timing protocol follow the [sampling review](e-series/review-wave08.md#measurements).
Exclude input setup. Keep the same input array and query order. Each
program accumulates a checksum and prints it with nanoseconds per operation.
Require exact checksums for E033–E035. E036 uses finite checksums within
10⁻⁸ + 10⁻¹² × |Boost|.

* E033 multiplies arrays of length n = 4, 16 or 64 with coefficients
  (i mod 7)−3 and (i mod 11)−5 and both leading entries set to one.
  E035 uses a common factor of length n with (17+3i) mod 101 and
  leading one, then the same two linear multipliers as above. Use
  floor(65,536/n²) calls. Consume coefficient i mod (2n−1) of each
  product or i mod n of the monic GCD.
* E034 uses (n,m) = (8,4), (32,16), (64,32), the s = 1 formulas above,
  and leading coefficients one and three. Use floor(65,536/(nm)) calls.
  Consume quotient coefficient i mod (n−m+1) and remainder coefficient
  i mod m. The arithmetic, division and GCD panels include result
  construction and destruction.
* E036 uses the same five lengths, s = 1, and cycles through the 129
  evaluation points. Time 16,384 single calls. Separately time batches
  of m = 1, 17 or 4,099 points, repeated floor(16,384/m) times. Start
  each point span one double into storage. Allocate a fresh initialized
  output list or vector per batch. Consume all results in index order.
  Compare each width with the same scalar Boost loop. Fixed-size
  polynomial scratch is local to the evaluator on both sides.

### Real root solver panels

Follow the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
The [Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and Kiln's [inventory](#boost-module-inventory) pin the same
[Boost.Math tree](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use local module includes and inspect compiler dependency files for
unexpected Boost headers. The [pinned stdlib](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
has `math` square roots, `nextafter` in `utils/numerics.mojo` and SIMD
operations, but no matching bracket or all-real-root API was identified.
Use its square roots on the common quadratic and biquadratic fixtures.

For each panel use binary64, indices i = 0 through 127 and 17 significant
decimal digits or shortest round-trip output. Join by operation, family
and index, retaining each native variant. Require absolute estimate
difference ≤ 10⁻¹⁰ + 10⁻¹⁰|reference| and report exceptions. Check each
side's residual independently. Timing uses the same families. Require
each common checksum to agree within 10⁻⁷ + 10⁻¹⁰|reference|. See the
[wave review](e-series/review-wave10.md) for all differences and costs.

**E037–E038.** Set t = (i+1)/17. Use x²−t on [0,4], (x−t)(1+x²)
on [−1,10] and x³−t on [0,4]. Compare against √t, t and ∛t. Require
absolute residual ≤ 10⁻⁹ + 10⁻¹⁰|t|. Check the returned Kiln endpoint
values, signs, call limit of 128, and width ≤ 10⁻¹² + 10⁻¹² times the
larger endpoint magnitude. Time 4,096 calls per family cycling i, consuming
the sum of estimates and tracking the native callback count.

- E037 uses [toms748_solve.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/toms748_solve.hpp)
  with the same width predicate, both initial values supplied and 126
  remaining calls. Select the lower-residual endpoint on both sides.
  The C++ driver evaluates the two final residuals again since it only
  receives the two coordinates. Require identical intervals, evaluations
  and estimates across native widths 1, 2 and 4.
- E038 uses [roots.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/roots.hpp)
  with `newton_raphson_iterate` and `halley_iterate`. Use the same
  analytic derivatives on both sides. Boost starts at the midpoint,
  requests 40 binary digits and allows 128 iterations. Kiln caches
  derivative samples at the endpoints and stops on bracket width. Compare
  numerical answers and retain thrown evaluations separately. Exclude an
  entire family from the affected Boost timing if any of its calls throw.

**E039–E040.** Set t = 1 + (i+1)/128. Use the coefficient rows in
[cubic_roots.mojo](../benchmarks/cubic_roots.mojo) and
[quartic_roots.mojo](../benchmarks/quartic_roots.mojo). Pass coefficients
in descending order to Boost.Math
[cubic_roots.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/cubic_roots.hpp)
or [quartic_roots.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/quartic_roots.hpp).
Discard only NaN padding and sort finite reference values. Require exact
counts, bit-identical native widths and |P(x)| ≤ 10⁻⁹ Σ |cⱼ| |x|ʲ
where cⱼ multiplies xʲ. Compare to the independent factorizations too.
For timing, solve all 128 inputs once per sample. Accumulate the total
number of roots and sum of (rank+1) times each returned value.

| Family | Cubic | Quartic |
|---|---|---|
| Factored | (x+3)(x−t)(x−4) | (x+4)(x+2)(x−t)(x−5) |
| Single power | x³−t | x⁴−t |
| Mixed | (x+3)(x²−t) | (x²−9)(x²−t) |
| Empty | — | x⁴+t |

The external families have separated roots and normal leading
coefficients. The native tests separately check exact multiplicities,
large scale differences, subnormals, midpoint ties and leading zeros.
The Boost quartic implementation treats a sufficiently small leading
coefficient as a degree reduction. Kiln removes only exact zeros.

### Fraction and series panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the [inventory](#boost-module-inventory) use the same
[Boost.Math revision](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Compile against those local headers and check generated dependencies
for other installations. The
[pinned stdlib](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
has `math.gcd`, elementary functions and `SIMD.reduce_add`. Use these
on the common rational, closed-form and exactly additive dyadic
fixtures. The indexed stopping rules, checked histories and Cohen
transform require independent models.

Use zero-based indices. Require identical metadata, generator call
counts and integer records. For binary64 estimates require finiteness
and absolute deviation at most 10⁻¹² + 10⁻¹² × |reference|. Compare
widths directly. For accumulated timing checksums use
10⁻⁸ + 10⁻¹¹ × |reference|, exact integers and counts. Keep typed
failure cases, unsupported domains and convergence policies with
different stopping criteria in the native tests.

**E041.** For [fraction.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/fraction.hpp)
compare `continued_fraction_b` and `continued_fraction_a` with finite
positive truncations of 2, 7, 12 and 18 terms. For each seed s from
0 to 1,023 generate

    aᵢ = 1 + ((s + 17i) mod 251) / 512
    bᵢ = 1 + ((11s + 23i) mod 127) / 256

Use both tolerances zero in Mojo and pass Boost a zero factor and n−1
remaining steps after its initial sample. Count generator calls directly.
The Boost method updates a multiplicative correction. It can stop early
if this rounds to one. Require exactly n invocations on this panel.
Evaluate the same finite nested expressions from the inside in rational
arithmetic and round once. Test widths one and two. The native recurrence
can cross a pole without substituting a small value for a zero denominator.

**E042.** For [simple_continued_fraction.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/simple_continued_fraction.hpp)
take (d+i)/d for d in 1, 8, 64, 256 and i from 0 to 4,095.
These are exactly representable. Read `partial_denominators()` from
`simple_continued_fraction<double, std::int64_t>`, reconstruct
convergent numerators and denominators from adjacent pairs and compare
every triple at widths one and two. Kiln takes exact integers with a
budget of 128. Check the canonical quotients with Euclidean division
and the final fraction by reduction. The Boost coefficient finder
starts from a floating value and applies its own termination heuristic.
No claim extends to arbitrary rational inputs rounded to binary64.

**E043.** For [series.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/series.hpp)
make 64 rows and 3, 67 or 1,031 columns. Start one Float64 into storage.
At row r and column j, take

    x = (1 + ((131j + 17r) mod 1024) / 1024) × 2^(−(1 + j mod 3)r)

Negate x when both indices are odd. Use initial value 0.25, absolute
tolerance zero and relative tolerance zero or 10⁻¹². No term vanishes.
Compare `sum_series` and `PlainSeries` with one qualifying term,
counting calls separately because the Boost counter changes after
the stop test. Also compare `CompensatedSeries` with the correctly
rounded exact dyadic sum of each consumed prefix. Run the callback
and every column width 1, 2, 4 and 8. Later values in inactive lanes
are outside the mathematical sum.

**E044.** For [cohen_acceleration.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/cohen_acceleration.hpp)
supply identical nonnegative magnitudes
1 / (1 + (1 + s mod 5)i + s/64) at lengths 8, 16, 22, 32 and 40,
seeds 0 through 1,023. Pass the count explicitly. Boost builds
floating coefficients at runtime. Kiln generates integer coefficients
at compile time. Compare single spans and a transposed table, each
at offset one, with widths 1, 2, 4 and 8. Independently reconstruct
the [binomial weights](series-summation.md#cohen-acceleration)
and apply them exactly to the binary64 inputs before rounding.

See [wave 11](e-series/review-wave11.md) for measurements and scope.

### Derivative panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the [inventory](#boost-module-inventory) use the same
[Boost.Math revision](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Compile against those headers and audit generated dependencies. Keep
the C++ drivers outside the package. Check [stdlib math](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/math/math.mojo)
on the shared elementary functions. Use analytic derivatives and
independent small least-squares calculations for propagated values.

Use Float64 and C++ double, strict evaluation without contraction,
no fast math, zero-based indices, CSV with decimal round-trip precision
and one LF per record. Compare all values at widths 1, 2, 4 and 8. Reject
nonfinite results. Require exact agreement on dimensions and discrete
data for shared policies. Numerical budgets below use absolute difference.

**E045** uses [autodiff.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/autodiff.hpp).
Take `make_fvar<double,6>(x)` at x = (j − 512)/512 for 0 ≤ j < 1,024.
For each function in order evaluate all points and record mode, j and
derivatives 0 through 6. Use (x²+x)(x−1), (x+1)/(x+3), exp(x)sin(x),
log(x+2)+√(x+2) and sin²(x)+cos²(x). Prepend width to each native
row. Compare with Boost and analytic derivatives within
2e−11 × (1 + |reference|). Include the phase shift kπ/4 and multiplier
2^(k/2) for derivative k of exp(x)sin(x).

**E046** uses [autodiff_reverse.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/autodiff_reverse.hpp).
Rewind the reference tape per point. Make two `rvar<double,1>` variables
at x = −1 + floor(j/64)/32 and y = 1 + (j modulo 64)/32, j = 0 through
4,095. Use (xy+x)²+y, (x+y)/(y+1), sin(x)exp(y), log(y)+√y+cos(x) and
(xy)²−xy+x. Materialize the reused terms. Emit mode, j, primal value,
x adjoint and y adjoint from `grad`. Prepend native width. Compare
with Boost and analytic gradients using the E045 budget. The native
tape has explicit ownership and the reference uses a thread-local
active tape. Compare derivatives, leaving graph storage independent.

**E047** uses [finite_difference.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/finite_difference.hpp).
Compare one centered level of `finite_difference_derivative` with its
error pointer enabled for p = 2, 4, 6 and 8. For each p apply z³−3z+1,
sin(z), exp(z), 1/(2+z) and the constant 1 on the E045 grid. Record p,
mode, j, sample count, step, derivative and estimated error. Use the
nearest sampled displacement for the reference step. Check p+2 samples
and step agreement within 2e−16 + 2e−15 |step|. Require slope agreement
within 2e−10 × (1 + |reference|). Check that both error estimates are
finite and nonnegative. They use different local error models.

For a separate native check use the same five functions at j/64 with
−64 ≤ j < 64, for each order and each side. Start at step 1/16, budget
160 and absolute tolerance 1e−8 with zero relative tolerance. Require
a tolerance stop, valid evaluation counts and absolute error at most
2e−8 against analytic derivatives. On both grids compare independent
centers in SIMD groups with scalar centers. Require equal steps, counts
and reasons and the one-level numerical budget for values and estimates.

**E048** uses [lanczos_smoothing.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/lanczos_smoothing.hpp).
Instantiate `discrete_lanczos_derivative<double,d>` for d = 1 and 2 at
spacing 0.125. For r = 3, 5, 9 and 18, degrees 3, 4 and 5, and n = 2r+1,
2r+10 and 257, use five inputs. At j let u = (j − floor(n/2))/n. Use u,
(0.5u²−1)u, u plus noise, 1.5 and sin(3u). For noise set a UInt64 state
to 20261224 + n, then multiply by 6364136223846793005 and add
1442695040888963407 modulo 2⁶⁴ before each draw. Divide the high 24 bits
by 2²⁴ and subtract 1/2. Offset native input by three doubles. Record d,
r, degree, n, mode, j and values from both whole-signal and indexed
operations. Check all samples including both endpoints within
2e−9 + 2e−10 |reference|. Check plain and compensated native policies,
both indexed and bulk. The degree-two acceleration extension has an
independent five-point calculation in the native suite.

See the [wave 12 review](e-series/review-wave12.md) for measurements.

### Shape interpolation panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
selects [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Audit dependency files against the pinned checkout. The Mojo
[math](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/math)
and [algorithm](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/algorithm)
modules supply elementary functions and iteration. They have no
equivalent curve constructors or query API. Use independent polynomials
and the existing [cubic interpolation](interpolation.md#c38--cubic-hermite-curves)
where operations overlap. All coordinates and outputs are Float64 or
C++ double with contraction disabled. Emit round-trip decimal CSV in
order of n, mode, endpoint option, query index, x and increasing
derivative order starting at zero. Require exact agreement on indices
and coordinates. Reject nonfinite results on the shared domain.

For n in 4, 5, 8, 9, 17, 33, 65 and 257 set x₀ = −3 and
hᵢ = (2 + (37i + 3) mod 9)/8. Add each hᵢ to obtain xᵢ₊₁.
Use queries xᵢ + jhᵢ/8 with j = 0…7 in each interval followed by
the final knot. Require the supplied knot data exactly in Kiln.
Check point and batch calls at widths 1, 2, 4 and 8 against scalar
results, including offset query spans for the higher orders.

**E049 and E050** use [pchip.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/pchip.hpp),
[makima.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/makima.hpp) and [detail/cubic_hermite_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/cubic_hermite_detail.hpp).
Use constant 2, x/4−3, floor(i/4), i mod 2, sin(x) and J(i,0)
where J(i,j) = (((179i + 54 + 71j) mod 101) − 50)/16. For each
mode compare default slopes and then overrides −0.5 and 1.25. Check
values and first derivatives within 2e−11 × (1 + |reference|).
Verify the default PCHIP results stay between neighboring values and
the local slope has the interval's direction within roundoff. The
native extensions for two and three knots use independent tests.

**E051 and E052** use [quintic_hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/quintic_hermite.hpp),
[detail/quintic_hermite_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/quintic_hermite_detail.hpp),
[septic_hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/septic_hermite.hpp) and [detail/septic_hermite_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/septic_hermite_detail.hpp).
Use nonuniform constructors with moved vectors. Begin with sin(x) and
then (x/256)³ − x/512 + 1 and their physical derivatives. Use a third
fixture with columns i mod 2, i mod 3 − 1, (i mod 5 − 2)/2 and
(i mod 7 − 3)/4. Finish with J(i,j) for column j. Retain the first
three columns for quintic and all four for septic. Compare through
second order for quintic. The nonuniform Boost septic implementation
returns NaN for `double_prime` on this pin and exposes no third
derivative. Confirm that limitation separately, then compare the
shared value and first derivative. Use 8e−10 + 2e−10 |reference|
for all higher-order comparisons.

Independently treat the binary64 inputs as rationals. For cubics,
derive slopes with the [local formulas](shape-interpolation.md#cubic-slope-rules)
directly, including the two extrapolated slopes on each side for
modified Akima. For every degree 2k + 1 fit on [0,1] with monomial
coefficients. The first k+1 coefficients are the left derivatives
times hʲ/j!. Subtract their derivatives at 1 from the rescaled right
observations and solve the remaining k+1 equations with rational
elimination. Differentiate the resulting polynomial and divide
derivative d by hᵈ. Check all native orders, including septic orders
two and three, against this model with the same budgets.

See the [wave 13 review](e-series/review-wave13.md) for timings.

### Parametric and cardinal panels

Follow the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
selects [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use this gitlink, also present in the inventory checkout at
`0a88d6c4156283adb7e9333321bae8c9824a443c`. Build isolated C++17
drivers and check compiler dependency files for header provenance.
The pinned [Mojo math module](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/math)
supplies elementary arithmetic and phase reduction. No matching
curve, FFT interpolator or sinc reconstruction API was found.

Generate [these inputs](../benchmarks/curve_inputs.mojo) independently
in each language. Use double and Float64 with contraction off. Write
round-trip comma-separated decimals in the following loop order. Match
the integer fields exactly. Reject nonfinite results. For other fields
use absolute difference divided by max(1, absolute reference), bounded
by 2×10⁻¹² for E053, 10⁻¹¹ for E054 and 5×10⁻¹¹ for E055 and E056.
Within each native program check scalar results against all query
widths 1, 2, 4 and 8. Also exercise all four FFT widths.

**E053 and E054** use dimension d in 2, 3. Within each point count n
take seeds s = 0, 1, 7, 23. At point i starting at zero set coordinate
zero to i/8 + ((3i+s) mod 7)/128. For coordinate k > 0 use
((i²(k+3) + i(13+2s) + s(k+1)) mod 67 − 33)/16. Emit d, n, s,
closed flag, query index, coordinate, parameter, value coordinate,
tangent coordinate. Loop over coordinates inside queries.

- For E053 use [bezier_polynomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/bezier_polynomial.hpp)
  with [bezier_polynomial_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/bezier_polynomial_detail.hpp).
  Use n = 2 through 33, closed flag zero, t = j/128 for j from 0
  through 128 inclusive. Require exact parameters. Compare both
  `operator()` and `prime` to [Bézier paths](parametric-curves.md#bézier-evaluation).
- For E054 use [catmull_rom.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/catmull_rom.hpp)
  with α = 0.5. Take n = 4, 5, 7, 11, 16, 19, 32, 63, 67, each
  first open then closed. On each interval [a,b] take the eight
  parameters a + (b−a)j/8 for j from 0 through 7 using each
  implementation's own knots. Append the final parameter once.
  Compare every parameter and position. At the closed endpoint take
  Boost's tangent at zero. The final parameter leads to an out-of-range
  i+2 access in this revision of `prime`. Check the native seam directly.
  Record every raw tangent discrepancy. The reference's first interior
  quadratic blend differs between value and derivative. Retain the
  original budget and independently check all derivatives with the
  [reconstruction procedure](e-series/review-wave14.md#catmullrom-tangents).
  Direct tangent timings cover shared knot behavior only.

**E055 and E056** use n = 1, 2, 3, 4, 5, 7, 8, 11, 16, 19, 32, 63,
64, 127, 128, 257. In order use ((3i²+17i+5) mod 71 − 35)/8,
alternating +1.5 and −1.5, a single 2 at floor(n/2) amid zeros,
and constant 1.25. For each mode use origin −3.5 and steps 0.25, 1.5.
For j from 0 through 256 take normalized coordinate n(j−96)/64,
then append all original sample positions. Emit n, zero-based mode,
step index, query index, time, value and first derivative. Require
exact query times.

- E055 uses [cardinal_trigonometric.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cardinal_trigonometric.hpp),
  [cardinal_trigonometric_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/cardinal_trigonometric_detail.hpp)
  and [fft.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/fft.hpp). Append second derivative, integral,
  squared L² norm and period, requiring exact periods. Use the same
  cosine convention for an even Nyquist frequency. Check values,
  derivatives and period integrals against analytic waves in Mojo.
- E056 uses [whittaker_shannon.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/whittaker_shannon.hpp)
  and [whittaker_shannon_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/whittaker_shannon_detail.hpp).
  Compare the finite sum and physical derivative on the same axis.
  Native tests add the removable singularity, tiny offsets, large
  signed coordinates and compensated summation.

See [uniform sample conventions](cardinal-interpolation.md) and
the [wave 14 review](e-series/review-wave14.md) for measurements.

### Integration panels

Follow the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
selects [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
This is also the Math gitlink in the local inventory at
`0a88d6c4156283adb7e9333321bae8c9824a443c`. Use double and Float64
with contraction off. Compile separate C++17 programs with these
Boost include directories and check the emitted dependency files.
The [pinned stdlib](https://github.com/modular/modular/tree/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std)
has `collections/binary_heap.mojo`, SIMD and elementary math. It does
not supply the four quadrature algorithms.

Recreate [the integrands](../benchmarks/integration_inputs.mojo)
in both languages. In each loop let i run from 0 to 127, β = (i+1)/16
and s = (−1)ⁱ. Set nominal tolerance 10⁻¹², using both absolute and
relative targets in Mojo. Retain the C++ driver and comparison CSVs
under `sources/E0NN/` and `profiling/E0NN/intel/` respectively.
Emit round-trip numbers in loop order. The first column N is the
order for E057 and E058, zero for E059 and the cosine flag for E060.
Follow it with the adaptive flag, mode, i, result, point count and
reported error (zero for E058). Native rows insert the evaluation
width after i (0 for a scalar callable, then 1, 2, 4 and 8) and
append the panel or level count and status (1 and `fixed` for E058).

- **E057** uses [gauss_kronrod.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/gauss_kronrod.hpp),
  [gauss.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/gauss.hpp) and [legendre_stieltjes.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/legendre_stieltjes.hpp).
  For N = 15, 21, 31 run one panel, then adaptive, over [−s,s].
  Compare `gauss_kronrod<double,N>::integrate` at depths 0 and 15
  against budgets N and 24,577 respectively. Modes 0–2 are
  exp(β(x−1)), cos(4βx) and k/(1+(k(x−p))²), with
  k = 4+3(i mod 64) and p = ((i mod 17)−8)/16. Check adaptive
  solutions against exponential, sine and arctangent primitives.
- **E058** uses [gauss_hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/gauss_hermite.hpp).
  Compare `gauss_hermite<double,N>::integrate` for N = 7, 10, 15, 32, 63.
  Modes 3–5 are exp(βx/4), cos(βx) and 1/(1+βx²). The weight exp(−x²)
  is implicit. Match the fixed rule even when its discretization
  error is large. Check polynomial exactness separately.
- **E059** uses [sinh_sinh.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/sinh_sinh.hpp) and
  [detail/sinh_sinh_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/detail/sinh_sinh_detail.hpp). Reuse a default
  `sinh_sinh<double>` with `integrate(f,1e-12)`. Native calls use
  center zero and unit scale. Modes 6–8 are exp(−(βx)²),
  β/(1+(βx)²) and β/(1+(βx)²)², with integrals √π/β, π and π/2.
- **E060** uses [ooura_fourier_integrals.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/ooura_fourier_integrals.hpp) and
  [detail/ooura_fourier_integrals_detail.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/detail/ooura_fourier_integrals_detail.hpp). Reuse
  `ooura_fourier_sin<double>` then `ooura_fourier_cos<double>`
  with eight initial levels at ω = sβ. Both use modes 9 and 10,
  exp(−x) and 1/√x. The respective sine results are ω/(1+ω²) and
  s√(π/(2β)). Cosine gives 1/(1+ω²) and √(π/(2β)). Finish sine
  with mode 11, 1/x giving sπ/2, and cosine with mode 12,
  1/(1+x²) giving π exp(−β)/2.

Match all keys and reject nonfinite estimates. Bound absolute
difference divided by max(1, |reference|) by 5×10⁻¹² against Boost,
the scalar callable and each available analytic target. Demand a
converged status and an error indicator within target on the native
adaptive panel. For fixed rules require exactly N evaluations in
both programs. Adaptive policies, stopping estimates and work need
not coincide. See [integration contracts](integration.md) and
[wave 15 results](e-series/review-wave15.md).

### Inference panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the inventory revision `0a88d6c4156283adb7e9333321bae8c9824a443c`
select the same [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use [univariate_statistics.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp) for the reference
mean, sample variance and median. Tail and continued-fraction references
include [beta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/beta.hpp), [gamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gamma.hpp),
[normal.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/normal.hpp), [students_t.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/students_t.hpp)
and [chi_squared.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/chi_squared.hpp). Use the locked Mojo
build with `-O3 --fp-mode contract=off -I build -I benchmarks` and
C++17 with `-O3 -march=x86-64-v3 -DNDEBUG -ffp-contract=off` on Intel.
Inspect compile dependencies for stray system Boost headers.

Generate both streams separately as in [inference_inputs](../benchmarks/inference_inputs.mojo).
Use n in [5,8,17,31,64,127,263,513], j from 0 to 127, and m = n+j mod 5
with the remainder taken before addition. Left and right have n and m
entries and initial UInt64 states j+17 and j+371. Advance before each
zero-based i by s ← 6364136223846793005s + 1442695040888963407 modulo
2⁶⁴. Set v = ((s >> 32) mod 33)−16. If j mod 3 = 1 set every i mod 3
= 1 to zero. If j mod 3 = 2 add 3((i mod 9)−4). Finally fix the first
three values to [−5,0,9] on the left and [−3,7,−4] on the right.
Divide by 8 on both sides, multiplying the right by 2^(j mod 4).
Use µ = ((j mod 13)−6)/16.

Emit one row per (n,j,mode) for Boost double and one per key and width
1, 2, 4 and 8 for Mojo. Preserve the signed statistic, two-sided
probability (upper for E064), degrees of freedom or exact count key
and raw reference probability where different. Compare statistics
and degrees within 3×10⁻¹²(1+|reference|), probabilities within
3×10⁻¹² absolute, and all discrete outputs exactly. Require finite
values and the same bounds against width one.

- **E061** uses [t_test.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/t_test.hpp). In order compare
  `one_sample_t_test` with null µ, `paired_samples_t_test` on n pairs,
  `two_sample_t_test` on n and m with adaptive pooling, then the
  `detail` Welch and pooled implementations on those group summaries.
  Recompute degrees from the sample variances, using Welch when one
  sample standard deviation exceeds twice the other in adaptive mode.
- **E062** uses [z_test.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/z_test.hpp) with population
  variances v = (1+j mod 17)/4 and u = 2+j mod 7. The public one-sample
  summary takes the square root of v in its second slot, because it
  divides that input by √n directly. Supply µ as the null. The
  two-group `detail::two_sample_z_test_impl` takes both variances
  without transformation. Keep the two returned scores and raw
  probabilities. These constructors set the reference normal location
  to d = n−1 or n+m−1. Check that behavior separately against
  erfc((|z|+d)/√2). Compare Kiln's p to twice the Boost **standard**
  normal upper tail at |z|. A minimal diagnostic has mean equal to
  the null, n = 5, variance one and score zero. The raw code evaluates
  2Φ(−4) where the standard law gives one.
- **E063** uses [runs_test.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/runs_test.hpp). Test above and below
  zero, µ and the sample median in that order. Drop ties. Count runs
  independently and encode 10⁶ × above + 10³ × below + runs. All
  three fields are below 1,000. For fewer than two surviving rows the
  native contract raises. Those cases go in the separate model suite.
- **E064** uses [ljung_box.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/ljung_box.hpp). Compare 1, default,
  min(8,n−1) and min(31,n−1) lags. Subtract j mod 4 degrees in the last
  two cases. Keep raw 1−CDF results and compare to the direct Boost
  complement at the same score. Count positive tails rounded to zero
  by subtraction.

For a separate **probability grid** use Boost long-double complement
functions, double arguments and double output. Take absolute Student
statistics i/16 for i = 0…768 and powers of two at exponents −1074,
−1022, −600, −100, −50, −25, −10, 10, 20, 30, 40, 50, 100, 200,
300, 400, 500, 550, 600, 700, 800, 900, 1000 and 1023. Set the
smallest positive Float64 explicitly. Test df = 1, 1.00001, 1.25,
1.5, 2, 2.1, 3, 7, 9.25, 15.75, 31, 32, 63.99, 64, 64.0001, 128,
1000, 65535, 10⁶, 10¹⁰, 10¹⁵, 10¹⁸. Test normal scores i/128 for
i = 0…5040. Compare twice the smaller tail for both laws. For
chi-square degrees d in [1,2,3,4,5,6,7,8,11,22,32,63,64,65,123,128,
511,1024,32767,65536,1000000] take nonnegative d+i√(2d)/10 for i
from −400 through 400, followed by i²/4 for i from 0 through 100.

With U = 2⁻¹⁰⁷⁴ and p the reference, allow normal absolute error
10⁻¹²p+4U. For Student and chi-square use 4×10⁻¹¹p at p ≥ 10⁻³⁰⁰
and 5×10⁻¹⁰p+64U below that. See [wave 16](e-series/review-wave16.md)
for rejection details and the same-process timing controls.

### Model check panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the inventory revision `0a88d6c4156283adb7e9333321bae8c9824a443c`
pin [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10` under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use the same compiler flags, widths, n and j as the
[inference panels](#inference-panels). Generate both streams at length
n, called x and r below. See [model_inputs](../benchmarks/model_inputs.mojo).
Emit n, j, mode, native width if applicable and every result in
binary64 round-trip decimal. Require finite values and full, unique
coverage. Allow |native−reference| ≤ 3×10⁻¹²(1+|reference|).

- **E065** calls `simple_ordinary_least_squares_with_R_squared` in
  [linear_regression.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/linear_regression.hpp). It uses
  [bivariate_statistics.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/bivariate_statistics.hpp) and
  [univariate_statistics.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/univariate_statistics.hpp). For modes 0…3 regress
  1.25+x/2+r/16, 2x−7, constant 3.25 and r respectively on x.
  Emit intercept, slope and R².
- **E066** uses [chatterjee_correlation.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/chatterjee_correlation.hpp) and
  [detail/rank.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/detail/rank.hpp). Set xᵢ = ⌊i/(1+j mod 2)⌋. Draw
  b = (s >> 32) mod 8191 from the left state at i, overriding with
  i for j mod 4 = 0 or n−1−i for j mod 4 = 1. Use yᵢ = bn+i+1.
  Mode 0 calls `chatterjee_correlation`. Modes 1…5 use
  `chatterjee_correlation_mnn` at 1, min(n,16), min(n,17),
  min(⌈n/2⌉,257) and min(n,1024). Emit the coefficient. Use distinct
  responses throughout the Boost comparison. The pinned rank helper
  removes duplicate values before writing results at their original
  positions, so it cannot serve as a tied-response oracle.
  The native tied case uses the mathematical definition in Sourav
  Chatterjee, [A new coefficient of correlation, version 4, p. 2](https://arxiv.org/pdf/1909.10140v4).
  Its [arXiv distribution terms](https://arxiv.org/licenses/nonexclusive-distrib/1.0/license.html)
  apply to the paper. No paper text or source code is included.
  Hold encounter order fixed for equal predictors when checking
  direct counts.
- **E067** sorts x in advance. Use
  [anderson_darling.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/anderson_darling.hpp) with
  [erf.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/erf.hpp). Call
  `anderson_darling_normality_statistic` with omitted arguments
  and with mean zero and SD two. Emit the unadjusted statistic.
  Check tails beyond the reference's finite range separately.
- **E068** uses [signal_statistics.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/signal_statistics.hpp) on x and
  x+r/16. Emit `oracle_snr` and `oracle_snr_db` for mode 0, and
  `mean_invariant_oracle_snr` with its dB counterpart for mode 1.
  In mode 2 record `sup_norm` and `l2_norm` from [norms.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/norms.hpp)
  on x. Compare crest factor with peak times √n divided by the norm.
  No direct crest-factor implementation was identified in Boost.Math,
  Accumulators, Histogram or uBLAS. Defer that external timing.

See the [model contracts](model-checks.md) and [wave 17](e-series/review-wave17.md)
for independent checks, extreme inputs and timing variants.

### Gamma family panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
[Boost HEAD of 2026-12-23](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and the inventory revision `0a88d6c4156283adb7e9333321bae8c9824a443c`
pin [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10` under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Use the [inference flags](#inference-panels), binary64 input and default
Boost policies. Keep the upstream and C++ driver under ignored
`sources/`. Read back 17-digit records as binary64.

- **E069** uses `lgamma(x, &sign)`, `tgamma_ratio(x,y)` and
  `tgamma_delta_ratio(x,d)` from [gamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gamma.hpp).
  Emit (log magnitude, sign) for mode k = 0. For k = 1, set y to
  the rounded binary64 sum x+d. Emit the two ratios in the order
  given and the natural logs of both results. Compare these last
  two fields only where both ratios are positive and finite.
- **E070** and **E071** use `digamma` and `trigamma` from
  [digamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/digamma.hpp) and [trigamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/trigamma.hpp) at k = 0 and k = 1.
- **E072** uses `polygamma(k,x)` for k = 2…16 in
  [polygamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/polygamma.hpp) with [detail/polygamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/polygamma.hpp).

Generate i = 0…1,026 for each input j with
[gamma_inputs](../benchmarks/gamma_inputs.mojo). Define v = (2((109i+11)
mod 4096)+1)/64, h = (13i+9) mod 251 + 1, e = (−1)ⁱ⁺¹ 2⁻³⁰,
s = 1 + (i mod 16)/16 and d = (−1)ⁱ ((3i mod 8)+1)/8.
Use the following arrays in order, with j starting at zero.

| Group | Inputs |
|---|---|
| Unary | v, −v, e−h, 1/2−h, s·2^(1+(i mod 61)), 1/2−h+e/1024 |
| Ratio (x, offset), j = 0 | ((i+1)/32, (((19i+3) mod 1536)+1)/32 − x) |
| j = 1 | (s·2^(4+(i mod 49)), 4d) |
| j = 2 | (s·2^(60+(i mod 931)), d) |
| j = 3 | (s·2^(−20−(i mod 960)), 5/4) |

Match on i, k, j and the native width in 1, 2, 4 and 8. Use a
one-element prefix before each native span. Require complete, unique
keys, finite outputs and exact signs for E069. Allow
|test−reference| ≤ 3×10⁻¹²(1+|reference|). For the two positive
ratios also require |test−reference| ≤ 3×10⁻¹²|reference| + 4·2⁻¹⁰⁷⁴.
The second and third ratio groups distinguish separately rounded
arguments from retained offsets. For j = 2 the rounded inputs
are equal even when the ratio with a retained offset is far from one.

See the [public API](gamma-functions.md) and [wave 18](e-series/review-wave18.md)
for independent precision checks, scaling limits and timings.

### Incomplete integrals and normal tails

Follow the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13)
and the [inference flags](#inference-panels). The
[Boost HEAD inspected on 2026-12-24](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and inventory tree `0a88d6c4156283adb7e9333321bae8c9824a443c`
select [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10` and
[Boost.Multiprecision](https://github.com/boostorg/multiprecision/tree/a585504efa59a27ab9c1a2d4f1daca6b152f6588)
at `a585504efa59a27ab9c1a2d4f1daca6b152f6588` under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Keep Boost and the separate C++ programs under ignored `sources/`.

Generate inputs independently as in
[probability_inputs](../benchmarks/probability_inputs.mojo), i = 0…1026,
mode j = 0…6 except E075, which stops at 5. All inputs are binary64.
For E073 and E074 set p = `probability(i,j)`. The two inverse
checks use the same supplied probability on opposite sides.

- **E073** emits (a,x,p) from `gamma_point` and the lower and upper
  normalized integrals `gamma_p`, `gamma_q` followed by `gamma_p_inv`
  and `gamma_q_inv`. See [gamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gamma.hpp),
  [detail/igamma_large.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/igamma_large.hpp) and [detail/igamma_inverse.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/igamma_inverse.hpp).
- **E074** emits (a,b,x,p) from `beta_point`, then `ibeta`, `ibetac`,
  `ibeta_inv` and `ibetac_inv`. See [beta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/beta.hpp) and
  [detail/ibeta_inverse.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/ibeta_inverse.hpp).
- **E075** emits (p,q) from `error_point`, then `erf_inv(p)`
  and `erfc_inv(q)` from [erf.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/erf.hpp) and [detail/erf_inv.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/erf_inv.hpp).
- **E076** emits (h,a) from `owen_point` and `owens_t(h,a)` from
  [owens_t.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/owens_t.hpp).

Prefix each record with (i,j) and add width on the native side.
Use 17 significant digits for C++ output. Under
`profiling/E0NN/intel/` keep `boost.csv` with default policies,
`mojo.csv` with widths 1, 2, 4 and 8 over one-element-offset spans
and all raw discrepancies. Require every key exactly once, equal
inputs and finite outputs. For each value v and reference r test
|v−r| ≤ 4×10⁻¹²|r| + 2·2⁻¹⁰⁷⁴, also comparing widths against
width one. Require probabilities in [0,1] and absolute error no
larger than 2.23×10⁻¹⁶ for each pair's sum against 1.

Retain the default-policy disagreements. For the entire E073 j = 4
group also use [cpp_bin_float_quad](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
with the same inputs, round once to binary64 on output and check the
two forward tails by an independent Poisson series. Keep this group
as `quad.csv` and replace just j = 4 in a separate `reference.csv`.
For both inverse answers in E074 j = 5 check the exact zero-rounding
criterion and record the Boost floor separately. See the [wave 19
review](e-series/review-wave19.md) for both discrepancies and stress
cases. The [API guide](probability-kernels.md) specifies endpoint
limits covered by native tests.

### Real special function panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13),
[inference build flags](#inference-panels) and the [pinned Boost.Math
and Boost.Multiprecision revisions](#incomplete-integrals-and-normal-tails)
from the same HEAD and inventory gitlinks. Both are under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Keep comparison sources under ignored `sources/E077` through `sources/E080`.

Use the [argument generators](../benchmarks/transcendental_inputs.mojo)
directly on the native side. Reproduce the integer permutations, binary
scaling and adjacent bit patterns independently on the C++ side. For
each group j = 0…6 evaluate i = 0…1026. In Mojo, start one slot into
a list and run widths 1, 2, 4 and 8. Emit i, j, native width if
applicable, inputs and outputs in the order below. Use round-trip
binary64 text. Require exact agreement on keys and inputs and a full
set of 7,189 points per operation and width.

| ID | Input function | Output order and external calls |
|---|---|---|
| E077 | `lambert_point` | W₀ of the first input, W₋₁ of the second, from [lambert_w.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/lambert_w.hpp) |
| E078 | `integral_point` | `expint(x)` on the first input, then `expint(m,y)` on the second at orders 0, 1, 3 and 37, from [expint.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/expint.hpp) |
| E079 | `zeta_point` | Compensated and plain zeta, both compared with `zeta(x)` from [zeta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/zeta.hpp) |
| E080 | `sine_point` | Normalized value, normalized derivative and radian value, using [sinc.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/sinc.hpp), [sin_pi.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/sin_pi.hpp) and [cos_pi.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/cos_pi.hpp) |

For E080 the direct Boost `sinc_pi(x)` takes radians. To normalize,
use `sinc_pi<T>(T(πx))` for |x| < 1/4 and `(sin_pi(x)/π)/x` elsewhere.
For the derivative, use (cos_pi(x) − normalized value)/x except near
zero. Put z = πx. For |x| < 0.001 use
−πz(1 − z²/10 + z⁴/280 − z⁶/15120)/3. This derivative is an adapter
composed from Boost primitives. Preserve its original results. For a
second double replay and the timings, extend that cutoff to 1/64.

Run double and a separate
[`cpp_bin_float_quad`](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
pass with 113 significand bits. Promote the actual binary64 inputs
and round each result once to binary64. For the direct radian comparison
retain Boost double in both passes. Record reference exceptions as
missing answers and include them in the discrepancy count. Reject any
nonfinite answer in the matched pass.

| Output | Acceptance before rounding allowance |
|---|---|
| E077 | 2·10⁻¹³ relative |
| E078 | 3·10⁻¹³ relative, except 8·10⁻¹⁶ absolute for abs(Ei) < 1/8 |
| E079 | 10⁻¹² relative |
| E080 | 4·10⁻¹⁴/(1+abs(x)) absolute |

Add two minimum subnormals to each allowance. Preserve the double,
higher-precision and native streams separately. Check the
[defining equations and thresholds](e-series/review-wave20.md)
independently. The shared reduction also requires replaying the
[QVM interpolation panel](e-series/slerp.md), the [cardinal series](cardinal-interpolation.md)
and the [inverse normal integrals](#incomplete-integrals-and-normal-tails).

### Orthogonal basis panels

Follow the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13)
and [inference flags](#inference-panels). The
[Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
and inventory have the [same two gitlinks](#incomplete-integrals-and-normal-tails)
for Boost.Math `4786dccb6968cc60996879e6eefd19bcc8ad0f10` and
Boost.Multiprecision `a585504efa59a27ab9c1a2d4f1daca6b152f6588`.
Both use the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Keep comparison sources under ignored `sources/E081` through `sources/E084`.

Use the [degree and coordinate generators](../benchmarks/orthogonal_inputs.mojo)
in Mojo and generate the same dyadic inputs independently in C++.
For group j = 0…7 use degree n = 0, 1, 7, 16, 31, 64, 127 and 192
respectively. For i = 0…1026 put h = (421i+13+73j) mod 1027. The
first three h values give u = −1, 0, 1. At h = 3…42 use
abs(u) = 1−2^(−34−⌊(h−3)/2⌋) with positive sign for odd h.
Otherwise use u = (2h−1069)/1024.

| ID | Input x | Modes 0, 1, 2, 3 in order |
|---|---|---|
| E081 | u | [legendre.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/legendre.hpp) ordinary `legendre_p`, then orders min(n,3), −min(n,3), ⌊n/2⌋ |
| E082 | 32(u+1) | [laguerre.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/laguerre.hpp) ordinary `laguerre`, associated order 4, second derivative at α = 2 using order 4 and degree n−2, then α = −1/2 by the Hermite identity |
| E083 | 4u | [hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/hermite.hpp) physicists' `hermite`, probabilists' value, second derivative of H, first derivative of He |
| E084 | u | [gegenbauer.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gegenbauer.hpp) `gegenbauer` with λ = 1/2, −1/4, 9/4, then `gegenbauer_derivative` with λ = 3/2 and order 2 |

For E082 mode 3, Boost's associated Laguerre uses an unsigned order.
Compute (−1)ⁿH₂ₙ(√x)/(4ⁿ n!) by dividing successively by −4k,
k = 1…n. Use `long double` for this adapter in the default pass
to accommodate H₃₈₄. For E083 use Heₙ(x) = 2^(−n/2)Hₙ(x/√2),
H″ₙ(x) = 4n(n−1)Hₙ₋₂(x) and He′ₙ(x) = n Heₙ₋₁(x).
Derivatives above degree give zero.

Record i, j, native width if applicable, x and the four returned
values in round-trip binary64 text. In each reference stream append
the same four outputs at degree n−1, holding order, shape and
derivative fixed. Use zero for invalid predecessor degree or order.
Keep Boost double separate from the
[113-bit reference](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp),
which promotes the exact binary64 inputs and rounds each result to
binary64. Start the Mojo span one element into the allocation and
use widths 1, 2, 4 and 8. Require unique keys, identical coordinates
and agreement across native widths.

For a finite reference y and its predecessor p use
S = max(abs(y),abs(p)), setting S = 1 when both are zero. The
preset bound on the absolute difference from y is
2·10⁻¹² abs(y) + 6·10⁻¹⁴ S + 2·2⁻¹⁰⁷⁴. This allows for the
neighboring scale near a zero. Retain the original streams on
a mismatch. For E081 discrepancies also evaluate Rodrigues'
finite polynomial expansion using exact factorials and 256
decimal digits at the exact binary inputs. See the [wave review](e-series/review-wave21.md)
for independent tests, endpoint fixtures and the timing procedure.

### Spectral panels

Follow the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13)
and the [inference flags](#inference-panels). Use the same
[Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
gitlinks as the [orthogonal panels](#orthogonal-basis-panels),
Boost.Math `4786dccb6968cc60996879e6eefd19bcc8ad0f10` and
Boost.Multiprecision `a585504efa59a27ab9c1a2d4f1daca6b152f6588`,
both under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Keep C++ inputs and harnesses in `sources/E085` through `sources/E088`.
Generate inputs independently using the [dyadic grid](../benchmarks/orthogonal_inputs.mojo)
and [spectral parameters](../benchmarks/spectral_inputs.mojo).

For E085, E087 and E088 use the same i, group g, coordinate u
and degree n as the orthogonal panels. Record i, g, native width
when applicable, all coordinates and the four results in order,
splitting complex outputs into real then imaginary parts. For
E085 and E087 also record the four results at degree n−1 in the
reference files. Use zero below degree zero and keep the same
coefficient list for the Clenshaw column. Start native spans at
element one. Use widths 1, 2, 4 and 8. Require unique keys, exact
input agreement and round-trip binary64 text.

| ID | Input | Modes 0 through 3 in order |
|---|---|---|
| E085 | u | [chebyshev.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/chebyshev.hpp) `chebyshev_t`, `chebyshev_u`, `chebyshev_t_prime` and `chebyshev_clenshaw_recurrence` on [−1,1] with coefficients ((17j+5) mod 23 − 11)/(j+1) for j=0…n rounded to binary64 first |
| E087 | u | [jacobi.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/jacobi.hpp) `jacobi` with (α,β) = (0,0), (−3/4,5/4), (5/2,−1/2), then `jacobi_derivative` with (1,2) and order three |
| E088 | θ = 1−abs(u) for abs(u)>0.999 and 5u otherwise, φ = ((337i+41g) mod 653 − 326)/16 | [spherical_harmonic.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/spherical_harmonic.hpp) `spherical_harmonic` with order 0, min(n,3), −min(n,3), n |

Keep separate double and [113-bit](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
streams. Promote the actual binary inputs and round each reference
result once to binary64. For E087 and E088 also run `long double`
on x86-64. Mark a rejected Boost invocation as nonfinite. For
finite reference y use the [orthogonal tolerance](#orthogonal-basis-panels)
with predecessor scale for the individual real polynomials. For
E085 mode 3 replace that scale by Σ abs(c[j]). For both E088
components use √((2n+1)/(4π)). Retain disagreements for analysis
with independent exact and high-precision expansions.

E086 uses [chebyshev_transform.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/chebyshev_transform.hpp), including the
[FFT implementation](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/fft.hpp)
and [cos_pi.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/cos_pi.hpp). Compare these eight functions on [−1,1]
in order, numbered 0 through 7.

| Modes | Functions |
|---|---|
| 0, 1, 2, 3 | 1+2x, x², exp(x), 1/(1+25x²) |
| 4, 5, 6, 7 | sin(32x), cos(313x), cos(611x), sin(1000x) |

For g=0…7 use n=1, 7, 16, 31, 64, 127, 256, 1,027. Give
`detail::dct_ii<double>(n)` the samples f(cos_pi((2j+1)/(2n)))/n
at j=0…n−1. Use `execute` in place. For g=8 construct
`chebyshev_transform<double>` on [−1,1] with relative tolerance
10⁻¹² and four grids. Collect `coefficients()`. Record g, mode,
native width when applicable, coefficient count and all coefficients
in ascending order. In the reference files insert a peak sample
magnitude after the count, using zero as the placeholder in the
ordinary Boost stream.

For the independent 113-bit calculation evaluate T_k at the exact
angle grid rounded to 113 bits and sum each column against 2f/n,
without an FFT. For g=8 repeat at n=256, 512, 1,024 and 2,048
until the trailing ten coefficients are strictly below the same
relative threshold. Discard the full small tail. Require equal
counts. The coefficient tolerance is 2·10⁻¹² times the maximum
absolute sample on the accepted grid plus 2·2⁻¹⁰⁷⁴. Use all
four native widths. The [wave review](e-series/review-wave22.md)
gives the independent checks and timing workloads.

### Wave function panels

Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13)
and [inference flags](#inference-panels). The
[Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
gitlinks pin [Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10` and
[Multiprecision](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
at `a585504efa59a27ab9c1a2d4f1daca6b152f6588`.
Both use the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Keep the C++ panels under `sources/E089` through `sources/E092`.
The public functions are in [bessel.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/bessel.hpp),
[bessel_prime.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/bessel_prime.hpp) and [airy.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/airy.hpp).
The relevant implementation files include
[detail/bessel_jy.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/bessel_jy.hpp),
[detail/bessel_jy_asym.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/bessel_jy_asym.hpp),
[detail/bessel_ik.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/bessel_ik.hpp) and
[detail/bessel_derivatives_linear.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/bessel_derivatives_linear.hpp).

Generate both implementations' samples from the
[wave input specification](../benchmarks/wave_inputs.mojo).
Use 31 cylinder groups and 10 Airy groups. For each group g and
0 ≤ i < 513 use j = (313i + 97g + 53) mod 513. Linear grids use
lower + (upper−lower)·(j/512). Power grids use 2 to the power
lower + floor((upper−lower)·j/512). Run the native code on a span
starting at offset one at widths 1, 2, 4 and 8. Require exact
matching inputs and unique (ID,g,i,width) keys. Preserve round-trip
binary64 text.

| ID | Fields in order |
|---|---|
| E089 | J, Y |
| E090 | I, K, exp(−x)·I, exp(x)·K |
| E091 | x derivatives of J, Y, I, K |
| E092 | Ai, Bi, Ai′, Bi′ |

Retain a default Boost double panel, including failures and
intermediate overflow in the adapter's scaling factors. For
the accuracy reference use `cpp_bin_float<113, digit_base_2>`
with its broad default exponent range, scaling before rounding
once. For every field require absolute error ≤ 2·10⁻¹² times the
following scale plus eight minimum subnormals. Start with the
absolute reference and take maxima as applicable.

- For ordinary waves with x ≥ abs(v), include
  1/√max(1,x). For an ordinary derivative include abs(v·Fᵥ/x).
  For negative orders include the sum of absolute contributions
  in the reflection identity from the [API guide](wave-functions.md).
- For negative-order I, include the sum of absolute contributions
  of the positive-order I and K terms. Apply the same exponential
  scaling or differentiation as for the requested function.
- For Airy functions on x ≤ 0 include max(1,−x) to power −1/4
  for values and +1/4 for derivatives.

For tail checks take the Cartesian product of the following
orders and positive arguments. Use 140 binary digits and compute
derivatives from neighboring orders to avoid subtracting one from
a tiny order. Require the exact overflow verdict at the midpoint
(1−2⁻⁵⁴)·2¹⁰²⁴ and the same finite budgets.

- Orders are `0, 0.125, -0.125, 0.25, -0.25, 0.5, -0.5, 0.75, -0.75, 1, -1, 1.25, 1.5, 2, -2, 2.25, 2.75, 3, 3.5, 5.25, 9, 13, 16.125, 23.5, 51.25, 127, 192, 512, 1024, -1024, -192.125, -0.49999999999999994, -2.0000000000000004, 1e-10, -1e-10`.
- Arguments are `5e-324, 1e-323, 1e-320, 1e-310, 1e-302, 1e-295, 1e-250, 1e-214, 1e-160, 1e-155, 1e-123, 1e-119, 1e-115, 1e-110, 1e-104, 1e-101, 1e-95, 1e-85, 1e-50, 1e-34, 1e-26, 1e-12, 0.001, 0.125, 1.5, 1.9999999999999998, 2, 2.0000000000000004, 2.125, 4, 8, 12, 23.999999999999996, 24, 24.000000000000004, 34, 88, 233, 378, 525, 650, 679, 680, 681, 709, 711, 712, 713, 714, 742, 743, 744, 745, 746, 750, 800, 1024, 1110, 4096, 9000, 50000, 300000, 600000`.

For the transition panel bisect positive binary64 encodings,
bracketing I and I′ on [695,1350], Y, K, scaled K, Y′ and K′ on
[2⁻¹⁰⁷⁴,1200], and Bi and Bi′ on [104,110]. Where endpoint
verdicts differ, check the first changed input and up to six
neighbors on each side. Use orders 0, 1/8, 1/2, 1, 1.001, 1.25,
1.5, 2, 2.25, 3, 4.75, 8, 14, 21, 32, 64, 127, 192, 255.5, 512,
768 and 1024. Repeat the cylinder checks for i=1…128.

| i | Additional order |
|---|---|
| 1…8 | 2^(i−9) |
| 9…40 | 0.25 + (313i mod 16384)/1024 |
| 41…88 | 16 + (7553i mod 28160)/256 |
| 89…128 | 128 + (8837i mod 229376)/256 |

For the extreme negative Airy reference use Multiprecision with
560 **decimal** digits. For x = −a evaluate sin and cos at
2a√a/3 + π/4. Multiply by a^(−1/4)/√π. For derivatives use
negative cosine and sine with multiplier a^(1/4)/√π. Use a =
2³⁶, 10¹⁵, 10⁵⁰, 10¹⁰⁰, 10²⁰⁰, 10²⁵⁰, 10³⁰⁰, the maximum
finite binary64 value and, for i=8…508,
(1 + ((73i + 109) mod 1024)/1024)·2^(36 + ((29i + 773) mod 988)).
Round a to binary64 first, then promote exactly. This is an
independent leading-amplitude check in a region where the first
correction is below the preset envelope tolerance.

See [wave results](e-series/review-wave23.md) for timings, precision
differences and the independent native checks.

### Symmetric elliptic integral panels

Use [Boost HEAD](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
with its [Boost Software License 1.0](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
The Math revision is `4786dccb6968cc60996879e6eefd19bcc8ad0f10`.
Call [RC](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rc.hpp),
[RF](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rf.hpp),
[RD](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rd.hpp)
and [RJ](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rj.hpp).
Promote exact binary64 inputs to [Multiprecision](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
at `a585504efa59a27ab9c1a2d4f1daca6b152f6588`, using `cpp_bin_float_quad`
and rounding once at output. Keep the default double calculation separately.
Use the [Mojo 1.3 protocol](#kiln-comparison-protocol-on-mojo-13).
Keep adapters in ignored `sources/E093`.

Generate [groups 0 to 10](../benchmarks/carlson_inputs.mojo) at size
1,027 and compare all operations at widths 1, 2, 4 and 8. RC takes the
sign of p for y. Use a second scalar panel with 8,192 rows per group.
Advance an unsigned 64-bit state initially 20261226 by multiplying by
6364136223846793005 and adding 1442695040888963407 modulo 2⁶⁴ once
per coordinate x, y, z, p in order. With s the updated state, use

| Group | Coordinate |
|---|---|
| 0 | positive finite bits `1 + s % 0x7fefffffffffffff` |
| 1 | `2^((s % 641)−320)` |
| 2 | subnormal or smallest normal bits `1 + s % 2^52` |
| 3 | `2^((s % 1301)−650)` |
| 4 | `2^((s % 7)−3)`, then replace p by `(i+1)/4096` |
| 5 | index `s % 9` in the edge list below |

The edge list holds the two smallest positive values, greatest
subnormal, least normal, greatest finite, one, predecessor of one,
predecessor of greatest finite and two. Index i from zero in each
group, set x to zero every seventh row, and negate p for even i
and all of group 4. Resolve suspect finite negative-p RJ values
with `cpp_bin_float<750>` in decimal digits. The
[wave review](e-series/review-wave24.md) records the allowance,
disagreements, scale handling and timing procedure.

### Legendre and Jacobi panels

Use the [same Boost HEAD, license, Math, Multiprecision and compiler
settings](#symmetric-elliptic-integral-panels). The four headers are
[first kind](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_1.hpp),
[second kind](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_2.hpp),
[third kind](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_3.hpp)
and [Jacobi](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/jacobi_elliptic.hpp).
Keep adapters in ignored `sources/E097`. Generate each of the
[eight groups](../benchmarks/elliptic_inputs.mojo) at size 1,027.
Call complete and partial forms, then the triple at the same modulus.
Use exact promotion from double to `cpp_bin_float_quad`, repeat in
double and compare widths 1, 2, 4 and 8.

For very large arguments use `cpp_bin_float<750>` in decimal digits.
Cross the following lists with each other.

* k in 2⁻⁵¹², 1e−100, 1/64, 1/8, 1/2, 0.8, 0.99, predecessor and
  successor of one, 1.25, 2, 1e150, 1e300, largest finite binary64.
* u in −13.25, 2²⁰, 1e10, 2⁴⁴, 2⁵², 2⁵³, 1e80, −1e135, 1e230,
  1e300, largest finite binary64.

Use a = min(k,1/k). Subtract the nearest integer multiple of
`4 * ellint_1(a)` from `u * max(1,k)`. Call the Jacobi function with
this remainder. Above one divide sn by k and swap cn and dn.

For the additional arcs take i from 0 to 512 inclusive. Set
h = ((313i + 57) mod 1024)/1024 and t = ((73i + 1) mod 1027)/800.
In rows 0 and 1 step the binary64 arc to its predecessor for i mod 3 = 0,
successor for remainder 1, or leave unchanged otherwise.

| Group | k | v | phi |
|---|---|---|---|
| 0 | 1 + (1 + 137i mod 1001)/256 | −2^(i mod 60) | asin(1/k) |
| 1 | h | 1 + (1 + 443i mod 1001)/256 | asin(1/√v) |
| 2 | 1 | 1 for odd i, −12 otherwise | π/2 − 2^(−1 − i mod 52) |
| 3 | (1+h) 2^(147i mod 1024) | −2^(133i mod 1024) | (1/2+t/4)/k |
| 4 | h | −2^(113i mod 1024) | t 2^(−(31i mod 1000)) |
| 5 | h | 2^(113i mod 1024) | (1/2+t/4)/√v |
| 6 | 1 + 2^(−1 − i mod 52) | −2^(7i mod 117) | predecessor of asin(1/k) |

Form the original radicands in 210 decimal digits. Reject a negative
radicand, then a nonpositive third-kind denominator. Use the
[RF, RD and RJ expressions](elliptic-integrals.md#method-and-cost)
and round once. The [review](e-series/review-wave25.md) gives
thresholds, accuracy and benchmark details.

### Positive distribution panels

Use the [same Boost HEAD, license, Math and Multiprecision revisions](#symmetric-elliptic-integral-panels).
The Math headers under `boost/math/distributions` are
[exponential](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/exponential.hpp),
[gamma](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/gamma.hpp),
[Weibull](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/weibull.hpp),
[lognormal](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/lognormal.hpp)
and [normal](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/normal.hpp).
Keep C++ adapters in ignored `sources/E101`. For each of these five
laws take 257 rows from each group 0 through 7 in
[positive_inputs.mojo](../benchmarks/positive_inputs.mojo).
Evaluate `pdf(d,x)`, `cdf(d,x)`, `cdf(complement(d,x))`,
`quantile(d,p)` and `quantile(complement(d,p))`, first in double,
then with exact binary64 promotion to `cpp_bin_float_quad`. Round
the latter outputs to double. Test widths 1, 2, 4 and 8.

For an additional scalar panel take b in 1e−300, 1e−20, 1, 1e20, 1e300.
Use exponential rate b, lognormal location 2 and scale 0.5, then gamma
and Weibull scale b with each shape in 1e−6, 0.125, 0.25, 0.5, 0.99,
1, 1.001, 2, 3, 7.75 and 1,024. For i from 0 to 95 let
x = 2^(−1074 + (137i mod 2098)), p = 2^(−1 − (79i mod 1074)).
Set x to b for multiples of four and to b's predecessor for multiples
of eight. Set p to 0.5 and to the predecessor of one for remainders
one and two modulo five respectively. Form subnormal powers from
their bits. Use `cpp_bin_float<80>` in decimal digits. Where the
gamma quantile evaluation failed, use 400 decimal digits. For the
215 shape-one cases use `−scale * log1p(−p)`. For 25 cases at shape
1e−6, let h = 2⁻¹⁰⁷⁵/scale. The lower bound
`P(a,h) ≥ exp(a log(h) − h − log Gamma(1+a))` exceeded p in every
case, so each scaled quantile rounds to zero.

See [the review](e-series/review-wave26.md) for tolerances, disagreements
and timing details.

### Bounded distribution panels

Use the [same Boost HEAD, license, Math and Multiprecision revisions](#symmetric-elliptic-integral-panels).
Under `boost/math/distributions` use
[uniform](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/uniform.hpp),
[triangular](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/triangular.hpp),
[arcsine](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/arcsine.hpp)
and [beta](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/beta.hpp).
Adapters stay in ignored `sources/E105`. Generate 257 rows per group
0 through 7 with [bounded_inputs](../benchmarks/bounded_inputs.mojo).
Use parameters (a,b), except triangular (a,c,b). Compare the same
five functions and four widths as in the
[positive law panel](#positive-distribution-panels).

First evaluate double and `cpp_bin_float_quad` on all rows, with exact
input promotion. For triangular and arcsine groups 4, 5 and 6 repeat
with `cpp_bin_float<520>` in decimal digits. Repeat beta group 5 with
150 decimal digits. Independently bisect the 113-bit Boost CDF from
0 to 1 for every lower inverse in that beta group. Require both a CDF
bracket of the requested p and a final x interval no wider than 1e−27
times its upper bound. Use the rounded upper bound for comparison.
See [the review](e-series/review-wave27.md) for discrepancies and limits.

## Location and scale panels

Use the distribution headers
[logistic](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/logistic.hpp),
[laplace](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/laplace.hpp),
[cauchy](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/cauchy.hpp)
and [skew_normal](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/skew_normal.hpp).
Under ignored `sources/E109` use the [positive law procedure](#positive-distribution-panels)
with 257 rows per group from [location_inputs](../benchmarks/location_inputs.mojo).
Use groups 0 through 7 with (a,b) and add c for skew normal. Evaluate
all five quantities in both double and `cpp_bin_float_quad` with exact
input promotion.

Independently integrate 2φ(t)Q(at) for a positive skew shape a above
h = abs(z). Substitute y = √(1+a²)t and use 64-point Gauss integration
in long double up to √(y₀²+160), where y₀ is the lower limit. Reflect
negative shape and recover the other probabilities by normal symmetry.
Bisect each inverse over [−42,42] for 88 steps. Compare all five outputs
for every skew row. The [review](e-series/review-wave28.md) gives
thresholds and discrepancies.

## Classical inference panels

Use the distribution headers
[chi_squared](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/chi_squared.hpp),
[students_t](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/students_t.hpp),
[fisher_f](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/fisher_f.hpp)
and [inverse_chi_squared](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/inverse_chi_squared.hpp).
Use the [positive law procedure](#positive-distribution-panels) under
ignored `sources/E113` with 257 rows in each group 0 through 7 from
[classical_inputs](../benchmarks/classical_inputs.mojo). Use a degrees
for the first two laws, (a,b) degrees for F and (a,c) for the scaled
reciprocal. Promote the actual binary inputs exactly and evaluate all
five outputs in double and `cpp_bin_float_quad`.

For concentrated chi-squared laws also integrate the standardized
density with 40-point Gauss panels up to two standard deviations
wide, bounded at ±44 standard deviations, using the log gamma
normalization at 113 bits. Bisect each inverse for 70 steps.
Transform for reciprocal laws. At two degrees use the exponential
identity. See [the review](e-series/review-wave29.md) for tolerances,
discrepancies and the checks on infinite t quantiles.

## Discrete count panels

Use the distribution headers
[bernoulli](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/bernoulli.hpp),
[geometric](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/geometric.hpp),
[negative_binomial](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/negative_binomial.hpp)
and [hypergeometric](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/hypergeometric.hpp).
Under ignored `sources/E117` set the discrete quantile policy to
`integer_round_up`. Use 137 rows in each group 0 through 7 from
[count_inputs](../benchmarks/count_inputs.mojo). Promote the exact
binary inputs and use only feasible integer counts. Evaluate mass,
both tails and both inverses in double and `cpp_bin_float_quad`.
Independently bracket and bisect each integer step using the 113-bit
tail, checking both the candidate and predecessor. At a finite
support boundary supply the mathematical limit.

For very large counts k use the 113-bit regularized beta at shapes
r,k+1. Also integrate its density after centering at the mean and
scaling by its standard deviation. Divide the integrals below and
above p by their sum. Multiply the normalized density at p by
p/(r+k) for the mass. See the [review](e-series/review-wave30.md)
for limits and discrepancies.

## Extreme and radial panels

Use the distribution headers
[pareto](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/pareto.hpp),
[rayleigh](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/rayleigh.hpp),
[extreme_value](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/extreme_value.hpp)
and [generalized_extreme_value](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/generalized_extreme_value.hpp).
Apply the [positive law procedure](#positive-distribution-panels)
under ignored `sources/E121` to 257 rows of each group 0 through
7 in [extreme_inputs](../benchmarks/extreme_inputs.mojo). Use (a,b)
as Pareto scale and shape, a as Rayleigh scale, (a,b) as location
and scale for maxima and c as signed generalized shape. Promote
the exact binary inputs to `cpp_bin_float_quad` for the second
reference and round only the five outputs back to double. Use
[Wave 31](e-series/review-wave31.md) for tolerances and endpoints.

## Noncentral distribution panels

Use [non_central_beta](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_beta.hpp),
[non_central_chi_squared](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_chi_squared.hpp),
[non_central_f](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_f.hpp)
and [non_central_t](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_t.hpp).
Apply the [positive law procedure](#positive-distribution-panels)
under ignored `sources/E125`. Generate 97 rows in each group 0
through 7 of [noncentral_inputs](../benchmarks/noncentral_inputs.mojo).
Use (a,b,c) for beta and F, (a,c) for chi-squared and t.
Run both double and `cpp_bin_float_quad` on the same binary inputs.

For F upper inverses in groups 4 and 5 also evaluate
`quantile(complement(law,p))` with `cpp_bin_float<160>`. For t,
bound individual reference runs and retain any missing indices.
Compare all t rows with a separate long double integral. Substitute
the square of the integration coordinate for the radius after
scaling by hypot(x,√ν), integrate on sixteen intervals of width
0.5 by `boost::math::quadrature::gauss<long double,30>` and
bisect the smaller tail for up to 70 steps, doubling a bracket
from [−1,1]. For the extended grid use the
[log-radius check](e-series/review-wave32.md#additional-panels).

## Specialized distribution panels

Use [inverse_gamma](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/inverse_gamma.hpp),
[inverse_gaussian](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/inverse_gaussian.hpp),
[hyperexponential](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/hyperexponential.hpp)
and [von_mises](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/von_mises.hpp).
Apply the [positive law procedure](#positive-distribution-panels)
under ignored `sources/E129`. Take 97 rows in each group from
[specialized_inputs](../benchmarks/specialized_inputs.mojo).
Use the first two parameters for each distribution except the
mixture, where all three parameters are rates and the weights
are 1, 2 and 5. Use binary64 and `cpp_bin_float_quad` on the same
inputs. Invert the dimensionless inverse Gaussian separately and
bound the nearly uniform angular endpoints. For the extended
logarithmic, tail and moment checks also run `cpp_bin_float<80>`.
See [Wave 33](e-series/review-wave33.md) for formulas and bounds.

## Count sampler panels

E133–E136 use the [four distribution headers](../prompts/e-series.md#wave-34--count-generation)
in [Boost.Random](https://github.com/boostorg/random/tree/edf1d832230b608ab633d9e0756469a309430b68)
plus `independent_bits.hpp` and `mersenne_twister.hpp`. Use the
corresponding distribution names in [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10)
under `boost/math/distributions` and [Multiprecision](https://github.com/boostorg/multiprecision/tree/a585504efa59a27ab9c1a2d4f1daca6b152f6588)
`cpp_bin_float.hpp` for the log gamma replay. The linked commits
use the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).

In ignored `sources/E133` use `independent_bits_engine<mt19937,53,uint64_t>`
and signed 64-bit counts. Set seed 20261227 + zero-based row index
in the following order. Pair n or r and p by position.

| Law | Counts | Probabilities or means |
|---|---|---|
| Binomial | 1, 5, 21, 43, 60, 101, 1024, 10000, 10⁶, 2147483647 three times | 0.5, 0.875, 0.5, 0.25, 0.9, 0.4, 0.5, 0.997, 0.16, 0.5, 10⁻⁹, 0.00003125 |
| Negative binomial | 1, 2, 8, 9, 10, 50, 1800, 10⁶ | 0.5, 0.9, 0.01, 0.1, 0.925, 0.5, 0.06, 0.375 |
| Geometric | — | 0.5, 0.99, 0.00001, 0.4, 0.125, 0.99999, 0.003 |
| Poisson | — | 0.01, 0.5, 1, 9.999, 10, 11, 101, 2000, 65536, 10⁶, 10⁹, 2⁴⁰ |

For each row use double parameters. At the maximum rate also
run long double for the acceptance comparison. For r ≤ 8 replay
r geometric draws per count alongside the separate gamma mixture.
Evaluate the expected moments, mass and CDF with long double
at floor(mean + j standard deviations), j from −3 to 3, clipped to
support. Set `max_series_iterations<50000000>` for the largest
Poisson CDF, which exceeded the default iteration cap.
For [timings](../benchmarks/count_sampling.mojo) run
`pixi run --locked mojo run --fp-mode contract=off -I src benchmarks/count_sampling.mojo`.
See [Wave 34](e-series/review-wave34.md) for all thresholds,
stream differences and replay.

## Gamma sampler panels

E137–E140 use the [four distribution headers](../prompts/e-series.md#wave-35--continuous-generation)
in [Boost.Random](https://github.com/boostorg/random/tree/edf1d832230b608ab633d9e0756469a309430b68)
and `boost/math/distributions/{gamma,beta,chi_squared,fisher_f}.hpp`
in [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10).
Use the linked commits under the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
Build the `sources/E137` comparison separately with the [count
engine setup](#count-sampler-panels), seeding by zero-based row
across the following groups. Pair each column by position.

| Law | First parameter | Second parameter |
|---|---|---|
| Gamma | 0.0625, 0.125, 0.5, 0.99, 1, 1.005, 1.25, 4, 50, 10000, 10⁶ | 1, 10, 5, 0.1, 1, 1.5, 3, 7, 10, 0.01, 0.00017 |
| Beta | 0.1, 0.25, 0.5, 1, 1, 2, 2, 5, 10, 150, 5000 | 3, 0.5, 0.5, 1, 7, 1, 3, 10, 0.5, 200, 1000 |
| Chi squared | 0.25, 0.75, 1, 2, 3, 4, 7, 8, 8.5, 50, 4096 | — |
| Fisher F | 0.25, 0.5, 1, 2, 2, 5, 5, 11, 101, 500, 5000 | 1, 2, 1, 5, 7, 10, 25, 30, 20, 500, 1000 |

Generate binary64 samples. For F use the mean test at denominator
degrees above four and both moments above eight. Check the
[specified bins and tails](e-series/review-wave35.md#statistical-comparison)
in all cases. Run `pixi run --locked mojo run --fp-mode contract=off -I src benchmarks/gamma_sampling.mojo`
for the [timings](../benchmarks/gamma_sampling.mojo).

## Tail sampler panels

E141–E144 use the [four distribution headers](../prompts/e-series.md#wave-36--tail-generation)
in [Boost.Random](https://github.com/boostorg/random/tree/edf1d832230b608ab633d9e0756469a309430b68)
and `boost/math/distributions/{students_t,weibull,inverse_gaussian,extreme_value}.hpp`
in [Boost.Math](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10).
Use the linked commits under the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
Build the `sources/E141` comparison separately with the [count engine setup](#count-sampler-panels).
Seed by zero-based row across groups. Pair columns by position.

| Law | First parameter | Second parameter |
|---|---|---|
| Student | 0.125, 0.25, 0.5, 1, 1.5, 2, 3, 5, 8, 50, 10000 | — |
| Weibull | 0.125, 0.25, 0.5, 1, 1, 2, 2, 5, 10, 150, 500 | 3, 0.5, 0.5, 1, 7, 1, 3, 10, 0.5, 200, 1000 |
| Inverse Gaussian | 0.125, 0.5, 0.5, 1, 2, 3, 4, 7, 8, 50, 1000 | 1, 0.05, 1, 1, 1, 4, 16, 24, 16, 100, 1500 |
| Gumbel | −1000, −100, −50, −1, 0, 0, 1, 2, 3, 50, 5000 | 1, 2, 1, 5, 1, 10, 25, 30, 20, 500, 1000 |

For coordinate replay use shapes 0.125, 0.25, 0.5, 1, 1.5, 2,
4, 50 and 700. For zero-based i use scale (i+1)/8, Gumbel
location −3.25(i−4) and Gumbel scale (i+1)/4. Take 32,768 samples
per row with MT19937 seeded by 20261227+i. For the high precision
panel use seed 20261227 and three independent 63-bit integers per
row reduced modulo 0x7FEFFFFFFFFFFFFE then incremented by two.
Reinterpret as binary64 and negate the third value on odd rows.
Cycle the selection unit through 0, 0.25, 0.6 and 0.95.
Use [Wave 36](e-series/review-wave36.md) for formulas and bounds.
Run `pixi run --locked mojo run --fp-mode contract=off -I src benchmarks/tail_sampling.mojo`
for the [timings](../benchmarks/tail_sampling.mojo).

## Boost.Multiprecision integer arithmetic

E145–E148 compare against [`cpp_int` at a585504](https://github.com/boostorg/multiprecision/tree/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision)
under the [Boost Software License](https://www.boost.org/LICENSE_1_0.txt).
See [the four headers](../prompts/e-next.md#wave-37--owned-integers)
and [arithmetic checks](e-series/review-wave37.md).
Use separate C++ and native drivers. In row i, 0 ≤ i < 8192, read
1+(113i mod 259) bytes and 1+(173i mod 131) bytes. Every 389th row
uses 1,025 and 641 bytes. Multiples of 113 or 109 override the
respective length to zero. Start state at 20261227 and update
with 6364136223846793005s + 1442695040888963407 modulo 2⁶⁴ per
byte. Use bits 33 through 40. For i mod 13 on the left and i mod 17
on the right use all-ones bytes at residue 0, ones every seventh
position with other bytes zero at 1, and zero even positions at 2.
Bits 0 and 2 of i select high byte first and bits 1 and 3 select
negative signs. Use `import_bits` and `export_bits` on magnitudes.
Compare full decimal operands, sum, difference, product, order,
equality, bit lengths, magnitude bytes and round trips through
radix 2+(i mod 35). The external driver uses repeated quotient
and remainder for general-base output. Run
`pixi run --locked mojo run --fp-mode contract=off -I src benchmarks/big_integer.mojo`
for the [native timings](../benchmarks/big_integer.mojo).

E149–E152 use [the same revision](../prompts/e-next.md#wave-38--quotients-and-bits)
and repeat the byte generation above. Replace a zero divisor y
by −1. For i mod 7 equal to 1, 2, 3 or 4 replace the dividend
by y(2^(32(1+i mod 8))−1)−1, y(2³²+1)−sign(y), y² or y²−1,
respectively. Emit the complete truncated pair and its floor
adjustment, shifts of x by 97i mod 1061, bitwise AND, OR, XOR
and complement, and `sqrt(abs(x), remainder)`. Check the division
and root identities and compare every decimal integer exactly.
See [costs and timings](e-series/review-wave38.md) and run
`pixi run --locked mojo run --fp-mode contract=off -I src benchmarks/big_division.mojo`.

## Boost.Multiprecision exact fractions

Use the [rational adaptor and conversion headers](../prompts/e-next.md#wave-39--exact-fractions)
at revision `a585504efa59a27ab9c1a2d4f1daca6b152f6588` under the
Boost Software License. Compare `cpp_rational` components and
operations with [`BigRational`](big-rational.md) on 8,192 rows.
Generate four high-byte-first magnitudes from the same recurrence
and seed as [E145](#boostmultiprecision-integer-arithmetic).
Use the raw bytes, setting the last bit of each magnitude.
For row i use 1 plus 53i mod 79, 83i mod 73, 17i mod 89 and
31i mod 67 bytes respectively, with bits 0 through 3 selecting
negative signs on a, b, c and d.

At multiples of 11 set b=d. At multiples of 13 set c=b and d=a.
For i mod 7 equal to 0 or 1 shift a or b left by i mod 1201 bits.
At residue 2 set a to (−1)^i times ((2i+1)2¹²⁵ + (i mod 3)−1)
and b to 2¹²⁰⁰. Finally zero a every 101st row. Set x=a/b
and y=c/d. Compare x, y, x<y, sum, difference, product,
quotient and 1/y exactly.

For x, compare the raw `convert_to<double>()` output too. Check
the sign and adjacent rounding interval independently using
`cpp_int` and [exact midpoint inequalities](e-series/review-wave39.md#rounding).
Run `pixi run --locked mojo run --fp-mode contract=off -I src benchmarks/big_rational.mojo`
for the [native timings](../benchmarks/big_rational.mojo).

## Boost.Int128 arithmetic and bytes

Use [numeric and byte conversion headers](../prompts/e-next.md#wave-40--wide-machine-integers)
at `7f968d325ad8e8143a15d46f79bed5d3ae0988bc` under the Boost
Software License. For E157–E160 compare both interpretations of
each pair of 128-bit patterns. Generate four consecutive 64-bit
words per row using the E145 recurrence from 20261227. The first
two are x and the next two are y, high word first.

Over 32,768 rows modify values by i mod 7. At 0, right shift x by
i mod 126 and y by 3i mod 126. At 1, use y = 1 + (i mod 253).
At 2, set y=2 and make x odd. At 3, set y to the unsigned maximum
divided by x, plus i mod 2. Override the first 121 rows with
the Cartesian product of 0, 1, 2, 3, 2⁶⁴−1, 2⁶⁴, 2¹²⁷−1,
2¹²⁷, 2¹²⁷+1, 2¹²⁸−2 and 2¹²⁸−1.

Compare each saturating sum, difference and product, midpoint,
big-endian bytes of x and little-endian bytes of y, loading each
back. Emit both words of every quotient and remainder for all
[eleven rules](integer-128.md#rounded-division), excluding zero
divisors and signed minimum divided by −1. Compare unsigned residuals
modulo 2¹²⁸. Run `pixi run --locked mojo run --fp-mode contract=off -I src benchmarks/integer_128.mojo`
for the [native timings](e-series/review-wave40.md#measurements).

## Horizon continuation


### C109 · Conjugate gradient

The uBLAS sparse matrix-vector primitive is `axpy_prod` in
`numeric/ublas/operation.hpp`. The roadmap's `operation_sparse.hpp`
handles matrix-matrix products. Use row-major zero-based
`compressed_matrix<double>` from `matrix_sparse.hpp`, with type
checks off, index checks on and finite input and output checks in
the adapter. Independently solve the dense conversion by pivoted
`lu_factorize` and `lu_substitute` from `lu.hpp`. No matching full
CG iteration, residual history or breakdown policy was identified.

Use orders 1…64. Set diagonal 4 and the adjacent diagonals −1.
For v in 0,1 set xᵢ=(17i+5v) mod 13 − 6 and form b=Ax. Compare
every product bit and every solution component with absolute
error at most 10⁻¹¹ using the known x and scaled difference at most
10⁻¹¹ against LU, scaling by max(1,|LU|). Run from zero with
absolute tolerance 10⁻¹¹, zero relative tolerance and at most
80 steps. The smallest eigenvalue is at least 2, so the residual
target allows half this absolute solution error in exact arithmetic.

[Measure](iterative-solvers.md#c109--sparse-conjugate-gradient) the
same products at orders 1, 17, 257, 4,097 and 65,539. Prepare both x
vectors, matrix and direct right-hand sides outside timing. Alternate
vectors and retain results. Consume the sum of output endpoints.
Compare only those product calls against uBLAS. Use
max(2,min(8192,⌊262144/n⌋)) calls per sample. For native construction,
CG solves and exact initial guesses use the same formula with
(4096,65536), (2048,32768), (4096,65536) respectively. Use relative
tolerance 10⁻¹⁰ and cap 64. Check every answer against x to 10⁻⁷
absolute error (allowing for the larger RHS norm), including the
zero-step path. Consume nonzero counts or 1024 times the step count
plus the rounded sum of endpoints scaled by 32.

### C110 · Restarted GMRES

Use the C109 uBLAS adapter, sizes, two vectors, product checks,
LU comparison, tolerances and cap. Set lower 1 and upper −0.5
and restart every eight steps. The row dominance margin is at
least 2.5. Replay C109's full trace separately. There is no
identified external restart or residual history equivalent.

For the additional native stress test use initial state 20261223.
Update s = 6364136223846793005s + 1442695040888963407 modulo
2⁶⁴ before each draw. At orders 1 to 24 use eight cases v=0…7.
On each row set diagonal 4, then fill the first min(4,n−1) cyclic
superdiagonals with (high nibble − 8)/32 in order. Continue the
same stream across all cases. Set xᵢ=(17i+5v) mod 19 − 9, start
at 1+i mod 2 and solve Ax=b with restart 1, 3 and n for at most
96 updates. Check absolute solution error 10⁻¹¹, explicit residual
target 10⁻¹¹ and dense norm agreement to 10⁻¹². The row dominance
margin is at least 3. See the [projection checks](iterative-solvers.md#c110--restarted-gmres).

Use the C109 timing sizes and solution vectors on this nonsymmetric
matrix. Time complete solves from zero with relative tolerance
10⁻¹⁰, cap 64 and restart 1, 4 and 16. Use
max(2,min(1024,⌊8192/n⌋)) calls per sample. Check each answer to
10⁻⁷ before timing and consume as in C109. The three budgets can
give different step counts and therefore different checksums.

### C111 · Jacobi preconditioning

In uBLAS `numeric/ublas/matrix_sparse.hpp` read the diagonal through
the const call operator of a compressed row-major matrix. Divide
the right-hand side by these entries with `element_div` in
`numeric/ublas/vector_expression.hpp`. Use orders 1…64 and v=0…3.
At row i the diagonal magnitude is 1+(7i+v) mod 23 and its sign
is negative for odd i+v. Use lower 2, upper −1 and right-hand
side (13i+17v) mod 29 − 14. Compare all 8,320 components by
Float64 bit pattern. Recheck the C110 trace and use native
tests for invalid diagonals and both solver recurrences.

For the [step counts](iterative-solvers.md#c111--jacobi-preconditioning)
use orders 2, 4, 6, 8 and 10 with diagonal and right-hand side 16ⁱ,
zero start, restart n, relative tolerance 10⁻¹² and cap 64.
Compare with the known all-ones solution, accounting for the
conditioning of the unscaled system.

[Time](iterative-solvers.md#c111--jacobi-preconditioning) diagonal
systems with entries 16^(i mod 4) and the C109 timing sizes and
two solution vectors. Build the RHS outside timing. At condition
number up to 4096 and RHS norm below 6.4 × 10⁶, a relative target
of 10⁻¹² permits an absolute solution tolerance of 10⁻⁵ since the
smallest diagonal is one. Check unscaled and scaled solutions.
Use C109 step and endpoint consumption, restart 4 and cap 64.
Time max(2,min(1024,⌊32768/n⌋)) solves per batch and eight times
as many builds and applications separately. Retain the constructed
preconditioner and consume n. For application consume the sum of
the returned endpoints. No external timing for the solver.


### C112 · Power iteration

Use uBLAS `prod` in `numeric/ublas/matrix_expression.hpp` and
`inner_prod` in `numeric/ublas/vector_expression.hpp`. Form
A=2I+(t−2)uuᵀ/n for orders 1, 2, 4, 8, 16, 32, 64. For v=0…7
set t to −8 for odd v, +8 otherwise. Set uᵢ to −1 if bit ⌊v/2⌋
of i is set, +1 otherwise. Compare all 1,016 entries of Au
bitwise. Compare the estimate starting from the first coordinate
axis with uᵀAu/uᵀu at tolerance 10⁻¹¹ times max(1,|t|).
Require vector components within 10⁻¹⁰ of u/√n up to a global
sign. Use 64 steps and relative tolerance 10⁻¹². The other
eigenvalues are 2, so the gap of at least 6 gives ample margin.
No matching external stopping or multiplicity diagnostic was found.

[Time](iterative-solvers.md#c112--power-iteration) diagonal matrices
at the C109 sizes with one top value and n−1 equal remaining values.
Use (1, 0.5), (−1, 0.5), (1, 1023/1024) and (−1, 1). The two starts
use −1 where (17i+5v) mod 7 < 3 and +1 elsewhere, v=0,1. Check
the full final vector, quotient, status and every residual against
the two-eigenspace formula. With cap 48 and relative tolerance
10⁻⁹, consume 4096 times the step count plus the quotient times
1024 rounded to the nearest integer and the positive-first-entry
indicator. Retain the whole result. Use max(2,min(512,⌊16384/n⌋))
calls per batch. Solve timing includes validation and allocation,
excludes CSR construction and has no matched Boost iteration.

### C113 · Direct FIR filtering

Use Boost.GIL `gil/image_processing/convolve.hpp` in place of
the deprecated numeric extension header. Construct a one-row
gray image of double-valued channels and a `kernel_1d<double>`
with origin zero. Use `convolve_rows` with double accumulation
and zero extension. For n=1…64, m=1…16 and v=0,1,2 define
s(i,v)=(((17i+5v) mod 19)−9)/8. Use taps s(i,v+1), prepend
m−1 samples s(i,v+2) to input s(i,v+3), discard the first m−1
outputs. Compare all 99,840 outputs multiplied by 64 as exact
integers with a native split after (17n+5m+v) mod (n+1) samples.
The bound 16·9² fits easily. Streaming, empty taps and rollback
are outside this comparison. No matching streaming timing.

[Time](signals.md#c113--direct-fir-filtering) construction
separately at 0,3,17,65 taps, 4,096 calls per batch. Consume tap
count and retain the filter. With these m use n=1,31,257,4097,
65539, taps at v=1, history at v=2 and two input variants at
v=3,4. Compare the entire output with native scatter convolution
before timing. Include reset for both whole calls and 31-sample
chunks, including concatenation for chunks. Use max(2,min(4096,
⌊262144/(n·max(1,m))⌋)) calls per batch. Retain the output and
consume length plus 64 times the sum of its endpoints converted
to Int. All signal timings use the [Horizon protocol](horizon.md#verification-method).

### C114 · Normalized cross-correlation

Compare the valid-lag scores with uBLAS `inner_prod` in
`numeric/ublas/vector_expression.hpp` divided by the product of
Boost.Math `l2_norm` values in `math/tools/norms.hpp`. For centered
scores use `correlation_coefficient` in
`math/statistics/bivariate_statistics.hpp`. Use samples
s(i,v)=(((17i+5v) mod 19)−9)/8 with signal length 64 at v+3,
pattern length 2…16 at v+1, v=0,1,2. Check both scores at all
2,520 lags to absolute error 10⁻¹³. These short dyadic windows
are nonconstant. Native tests cover zero energy, near-overflow
and failure. No matched full lag scan for comparative timing.

[Time](signals.md#c114--normalized-cross-correlation) the C113
signal sizes with two inputs v+3 for v=0,1 and patterns v=1
of 3 and 31 taps. Compare every output with bounded raw moments
before timing. Use max(2,min(4096,⌊65536/(nm)⌋)) calls per batch.
Consume the C113 score for each result, zero when empty.

### C115 · Short-time signal features

In Boost.Math `math/tools/norms.hpp` square the `l2_norm` of each
clipped nonempty frame independently. Use C114 samples with v=2,
n=1…64, widths 1,3,7,16 and hops 1,4,19. Compare 11,064 energies
at tolerance 10⁻¹⁴ times max(1,|reference|), allowing rounding in
the square root and re-squaring of small dyadic sums. Inspect
`math/statistics/signal_statistics.hpp`. No matching plateau,
frame schedule or exact product accumulation was identified.
These remain native checks.

[Time](signals.md#c115--short-time-energy-and-zero-crossing-rate)
width and hop (16,16), (64,16) and (64,1) with partial frames
on C113 lengths and C114 input variants. Validate every field
using direct sums and a sequence of nonzero signs. Retain all
records and consume the frame count plus first crossing count
and 64 times last energy. Run max(2,min(4096,⌊65536/n⌋)) calls
per batch.

### C116 · Rational resampling

No corresponding causal, stateful polyphase converter with
caller-supplied rows was identified in Boost.Math or Boost.GIL.
Use C113's GIL row convolution for a partial comparison.
Choose n=1,2,7,31,64, L=1…5, M=1…7 and m=1,2,3,7,16,31
with all three sample variants. Use C113 taps, inputs and
the first d=⌊(m−1)/L⌋ history samples. In the adapter prepend
history, insert L−1 zeros after every value, convolve and take
every Mth output starting at dL. Use all phases without reducing
L/M. In Mojo split taps into phases, feed the first
(17n+5m+v+LM) mod (n+1) samples then singletons. Check
cumulative output counts, next offsets and all 74,484 values
multiplied by 64 as exact integers. The tested magnitudes are
bounded by 31·9² in those units. Filter construction, scheduling
and failure handling are independent native checks. No external
streaming timing is claimed.

[Time](signals.md#c116--rational-rate-conversion) C113 signals
of lengths 257, 4097, 65539, 31 taps and rates 2/3, 5/2, 4/6.
Split h across the supplied phases without reducing the fraction.
Use batch sizes 1, 31, 1024 and n. Check every output, final
history and next offset before timing. Use max(2,min(4096,
⌊32768/n⌋)) conversions per batch, including reset, output
allocation and concatenation. Consume the C113 score plus final
offset. The driver additionally retains 8k bytes for concatenation
and at most one chunk of returned output at a time.

### C117 · Checked grayscale views

Use Boost.GIL `gil/image_view.hpp`, `gil/image_view_factory.hpp`
and `gil/typedefs.hpp` with `gray8_pixel_t` (one byte), an
`interleaved_view`, nested `subimage_view` and row iterators.
Use w=1…8, h=1…6, p=0,1,7 and both stride signs. Fill
7+h(w+p) bytes with (17i+5) mod 251. Begin at offset 3,
adding (h−1)(w+p) when reversed. Compare every nonempty
contained rectangle in x,y,width,height order, then write 255
on the first column of the bottom-right window beginning at
(⌊w/2⌋,⌊h/2⌋). Compare all 258,720 emitted bytes including
the complete mutated buffers. Native tests cover invalid inputs,
lifetime restrictions and empty rectangles.

[Time](raster.md#c117--strided-grayscale-views) selecting an n×17
window of a prevalidated (n+1)×17 view and summing every byte,
alternating x starts 0,1. Use n=1,31,257,4097,65539, positive
steps n+1+p with p=0,1,31 and a negative step with p=257.
Use the same storage generator. Check both sums against direct
index arithmetic before timing. Consume the sum over max(2,
min(8192,⌊1048576/(17n)⌋)) calls per batch. Boost has unchecked
subviews. Kiln retains the window check. No validation timing
claim follows from the scan. Use the [Horizon protocol](horizon.md#verification-method).

### C118 · Summed-area table

Use Boost.GIL `box_filter` in `gil/image_processing/filter.hpp`
without normalization, with a centered anchor, zero extension
and raw float grayscale output. At each center this sums a square
clipped to the image. Use the C117 data and dimensions with both
stride signs, padding 0 and 7 and side lengths 1,3,5,9.
Compare all 12,096 sums exactly. Every partial sum is a
nonnegative integer at most 12,000, exact in binary32. Arbitrary
rectangles, checked overflow, precomputation and query costs are
outside this comparison. Use direct native rectangle sums and
a second model accumulating columns before rows.

[Time](raster.md#c118--summed-area-table) n×17 images at C117
sizes and storage pattern, adding 0 or 31 bytes per row or
reversing rows with 257 padding bytes. Alternate full queries
and rectangles from (⌊n/2⌋,7) to the lower right. Check every
inclusive prefix before timing. A build retains the complete
UInt64 table and consumes one query, repeated max(2,min(4096,
⌊524288/(17n)⌋)) times. Separately time 16,384 checked queries
per batch on an existing table and consume each result.

### C119 · Separable convolution

Use Boost.GIL `gil/image_processing/convolve.hpp` and
`gil/image_processing/kernel.hpp`. Pass `gray8_pixel_t` through
`convolve_rows` with double-channel accumulation and a double
temporary, followed by `convolve_cols` into double output.
Choose `kernel_1d<double>` center ⌊length/2⌋ on both axes with
horizontal coefficient (2i−1)/8 and vertical coefficient (3−j)/4.
Match `extend_zero` and `extend_constant`. No matching reflected
edge mode was identified. Use a parent width w+1 in the C117
byte formula for w=1…8, h=1…6, padding 0 and 7, both row signs.
Take a w-wide window at x=0,1. Sweep horizontal lengths 1,2,3,7
and vertical lengths 1,2,5. Compare all 145,152 outputs scaled
by 32 as integers. Exact dyadic products and bounded sums make
the opposite tap traversal orders equivalent on these inputs.

[Time](raster.md#c119--separable-convolution) 5×3 kernels over
the two C117 windows for each n, padding 0 for zero extension,
31 for clamping and 257 reversed for zero extension. Measure
reflection with 31 bytes of padding in Mojo only. Include subview,
two passes and allocations. GIL also reverses each kernel and
uses a padded row buffer for each pass. Compare every output
with direct 2D summation before timing. Retain the output, consume
its length plus 32 times the sum of its endpoints, and use
max(2,min(4096,⌊65536/(17n)⌋)) calls per batch.

### C120 · Bilinear resize

Use Boost.GIL `gil/extension/numeric/resample.hpp` and
`gil/extension/numeric/sampler.hpp`. Call `resample_pixels` with
`bilinear_sampler` and the C120 clamped center transform on each
axis. The standard resize transform aligns endpoints differently.
Since the sampler casts its average back to the source pixel type,
use a lazy double-valued gray view of the bytes via
`color_converted_view` in `gil/image_view_factory.hpp`. Copy the
value with no intensity scaling. Store double results and add ½
before conversion to UInt8. Use C119 source layouts and both
windows. Sweep destination widths 1,2,4,8,16 and heights 1,2,4,8.
Compare all 178,560 output bytes exactly. The dyadic coordinates
and weights in this comparison are representable. Independent
integer tents cover non-dyadic destinations.

[Time](raster.md#c120--pixel-center-bilinear-resize) resizing
to n×16 at n=1,8,64,1024,16384. Alternate x=0,1 windows
from a one-column-wider parent using the C119 byte pattern.
Source extents and layouts are (1+⌊n/2⌋)×7 without padding,
(2n+1)×33 with padding 31, and n×16 reversed with padding 257.
Check complete outputs before timing using direct dyadic blends
in Mojo and integer arithmetic for the Boost harness. Include
the subview, allocation and rounding. The Boost path additionally
uses 8N temporary bytes to preserve fractions for matched rounding.
Consume the length and two endpoint bytes, retaining the output,
over max(2,min(4096,⌊65536/(16n)⌋)) calls per batch.

### C121 · Histogram equalization

Compare with Boost.GIL `histogram_equalization` in
`gil/image_processing/histogram_equalization.hpp`, bin width
one and no mask. The source and destination are gray8. Use a
(w+1)×h parent as in C119, with padding 3 and both stride signs.
Let b=(17i+5k+3) mod 251 at storage byte i. For k=0,1,2 use b,
17 and 85·(b mod 4) respectively. Take both x=0,1 windows
at w=1,2,4,8,16,32,64 and h=1,2,4,8. Compare all 22,860
output bytes. These areas are powers of two so normalized
frequencies, cumulative sums and products by 255 are exact
in the floating reference. Non-dyadic CDF rounding is outside
this comparison.

[Time](image-analysis.md#c121--histogram-equalization) on n×16
windows at n=1,16,128,1024,16384. Use k=0 with padding 0,
k=1 with padding 31 and k=2 with reversed rows and padding 257.
Alternate x=0,1. Before timing verify each output byte by
sorting all source values and finding the upper bound. Include
subview, histogram construction, mapping and fresh output.
Retain the complete result and consume its length plus both
endpoint bytes. Use max(2,min(512,⌊262144/(16n)⌋)) calls per
batch and the [Horizon protocol](horizon.md#verification-method).

### C122 · Otsu and fixed thresholds

For Boost.GIL `gil/image_processing/threshold.hpp` compare
`threshold_binary` in the regular direction on the complete
16×16 ramp (pixel i=i) at all 256 cuts. Check all 65,536
bytes against direct strict comparison. For `threshold_optimal`
choose Otsu and retain only nonconstant 3×2 grids. In each
of three domains enumerate code=0…4095 with pixel i the
i-th low-to-high base-four digit mapped to {0,1,2,3},
{0,1,2,255} or {0,85,170,255}. Skip the four multiples of
1365 including zero. Encode each 0/255 mask as six bits,
bit i set when output i equals 255.

The pinned `detail::otsu_impl` divides integer sums by counts
before assigning to double. Reproduce the resulting truncated
means independently when checking the external results.
Check Kiln against exact between-class variance by small integer
cross products for each cut, retaining the first optimum. Record
all discrepancies across the 12,276 masks. No tolerance or
post-hoc adjustment is used. GIL returns a mask with a default
cut for constant input. Kiln reports that no split exists.

[Time](image-analysis.md#c122--automatic-binary-threshold)
fixed cut 127 on each C121 layout with max(2,min(4096,
⌊524288/(16n)⌋)) calls per batch. For matched automatic
timing use positive stride n+32 with 17 at storage indices
i mod 7 < 3 and 231 elsewhere. Every class mean is integral
and the earliest optimum is 17. Check all output bytes and
consume the C121 score. Use C121 repetitions. Time native
cut selection separately, consuming the cut.

Check GIL separately on [0,1,2], where the output is [0,0,255].
This distinguishes truncated means on the minimum number of
distinct pixels that allows competing nonempty splits. Run the
fixed-cut driver again with the pinned compiler's native UInt8
lane count, the same pair of fixtures and a scalar tail. Include
the additional fixed-cut widths 31,32,33,63,64,65,257,4097 in
all layouts for scalar, vector and GIL. Compare complete masks
before timing and each repetition checksum after.

### C122 · Exact histogram scores

For a separate check use Boost.Multiprecision
`multiprecision/cpp_int.hpp` and signed `cpp_int` throughout
the score calculation. At every threshold with nonempty
classes, let a and s be the count and sum on the lower side,
N and S the whole count and sum. Maximize
(Ns−aS)²/(a(N−a)) by arbitrary-precision cross-products,
keeping the earliest tie. Compare the selected integer cut
to [Kiln](image-analysis.md#c122--automatic-binary-threshold)
without rounding either score.

For first bin 0,1,127,239,253 and spacing 1,8,63,127,
keep triples whose last bin is at most 255. Set the middle
count b to 1,2,7,65537,⌊Int.max/3⌋ and both outer counts
to ⌊(Int.max−b)/2⌋. Subtract one from the first outer
count, neither or the last in turn (210 cases).

For v=0…2047 set N=Int.max−v. Start at state v+1. For
j=0…1+(v mod 255), replace state by (48271·state) mod
2147483647. Give bin (137j+v) mod 256 weight 1+(state mod
131071). All other bins have weight zero. If W is total
weight, multiply each weight by ⌊N/W⌋ and add N mod W
to bin v mod 256. Compare every cut returned for these
2,048 histograms as well. This check covers the mathematical
criterion independently of GIL's truncated means.

### C123 · Rectangular extrema

Use Boost.GIL `gil/image_processing/morphology.hpp`, `erode`
and `dilate` with one iteration and an all-ones square
`detail::kernel_2d<int>` from `gil/image_processing/kernel.hpp`.
Pass the total coefficient count to its iterator constructor.
Use centered side lengths 1,3,5,9 and clipped neighborhoods.
Compare every resulting byte for w=1…8, h=1…6, both
x windows, three patterns and both row directions from C121
with padding 3 (72,576 output bytes). Nonsquare and even
windows are native checks.

[Time](image-analysis.md#c123--rectangular-erosion-and-dilation)
the C121 sizes at k=0 with padding 0 for 3×3 and padding 31
for 7×7. Also measure 31×3 with reversed rows and 257 padding
bytes in Mojo. Build the GIL kernel outside timing. Include
fresh output, scratch and GIL's source and intermediate copies.
Check all output bytes against direct clipped neighborhoods,
consume the C121 score and use max(2,min(512,⌊32768/(16n)⌋))
calls per batch.

### C124 · Squared Euclidean distance

Use Boost.GIL `gil/image_processing/distance_transform.hpp`
with `distance_from::on_pixels`, `distance_type::precise_euclidean`
and `mask_size::not_applicable`. Process all 5,050 binary masks
of dimensions 1…4 by 1…3, bit i for pixel i in row order.
Also use 31×13 masks with value 255 when ((83i+17) mod 401)
mod k is zero for k=1,2,7,37,97, otherwise zero. Compare all
58,785 results. Require GIL's gray32f output squared in double
to lie within 0.001 of an integer before comparing that integer
to the exact Kiln distance. The largest possible squared
distance here is 1,044. The bound allows several binary32
rounding units, well below a half. For seedless masks verify
the GIL sentinel 10⁹ and the Kiln sentinel Int.max separately
and emit −1 on each side. Larger grids, exact integer arithmetic
and rejection rely on native tests. Float distances and squared
integer distances have different output contracts, so there is
no matched timing.

[Time](image-analysis.md#c124--squared-euclidean-distance) n×16
masks at C121 sizes. With v alternating between 0 and 1 choose
one seed at (v(n−1),15v), a grid where x mod 7 and (y+v) mod 5
both vanish, or checkerboard seeds at even x+y+v. Use padding
0,31,257 respectively, reversing the checkerboard rows. Verify
every value by direct distance, separable nearest grid coordinates
or parity. Include checked view construction and consume length
plus both endpoints with max(2,min(512,⌊131072/(16n)⌋)) calls
per batch.

### C125 · External stable sort

Boost.Range `range/algorithm/stable_sort.hpp` supplies
`boost::stable_sort` with a comparator on a contiguous vector.
Check n=0,1,2,7,32,257,4097 at budgets of 2,3,7,32 head slots.
Tags are i=0…n−1 split into runs of that many records with the
last clipped. Sort on (37i+⌊i/11⌋+3) mod 19, zero, or n−1−i.
Compare every resulting key and original position in 84 cases.
This checks stable order only. The wrapper delegates to a full
in-memory sort and lacks the streaming and byte budget contract.

[Time](batch-processing.md#c125--external-stable-sort) n=31,
1025,16385 with runs and budgets of 2,8,64 records. For alternating
v=0,1 use (37i+⌊i/11⌋+3v) mod 19. Prepare the input bank before
timing and reuse the store. Verify every output against pinned
stable sorting before timing. Include work buffer setup, resets,
merges and output materialization in memory. Keep the output and
consume length plus first and last tags. Repeat max(2,min(512,
⌊16384/n⌋)) sorts per batch. Count comparisons on v=0 in a
separate instrumented run.

For the separate native file trial use three private files and
4-byte little-endian records, one seek and read per input record
and sequential writes after resetting the destination cursor.
Use n=16,385 with B=4 and n=65,539 with B=16. Initially split
the descending tags n−1,…,0 into consecutive B-sized runs.
The last run can be short. Its extent follows from n and the
pass width. Multiply the run width by B each merge pass to
avoid a directory of run offsets. Sort by tag mod 19, checking
the result against descending progressions in each residue
class, re-read bank 0 and verify its original order, and check
the peak of cumulative reads minus writes. Exclude the two
validation scans from pass I/O counts. This experiment supplies
no disk throughput estimate.

### C126 · Streaming merge join

No Boost counterpart was identified for resumable Cartesian
duplicate groups over two single-pass sources. Boost.Range
`set_intersection` emits the minimum multiplicity for a key.
Boost.Range `join` concatenates ranges. For a partial comparison
use `boost::equal_range` from `range/algorithm/equal_range.hpp`
on a materialized right vector for each left row. Compare every
key and both zero-based positions in order, and the largest
matched right range against peak replay rows. This checks output
and multiplicity. There is no matching streaming, cancellation
or memory contract and no external timing. The native oracle
is a left-major nested loop.

For each x,y in 0…80, assign the four base-three digits of x
(low first) as left counts at keys −2,−1,0,1. Use y on the
right. Refuse an offer after every 1+((x+y) mod 7) acceptances,
resetting that budget on resumption. Also cross left sizes
1,5,17 with right sizes 31,128,1025 on one key −2 using
a budget of seven. Include lengths and a peak line per join.

[Time](batch-processing.md#c126--streaming-merge-join) two
prepared sources of n=31,257,4097 rows each. Keys are twice
⌊i/w⌋. Use w=1 and offset right keys by one for disjoint
sources. Use aligned keys with w=1 and w=16 for matches.
Left values are i+v with alternating v=0,1. Right values
are j. Check every pair against nested loops and replay peaks
before timing. Time construction and full consumption with
a receiver summing key + 5(i+v) + j. Repeat max(2,min(4096,
⌊32768/n⌋)) joins per batch.

For the native memory check use two left rows and n right
rows of key 5 with zero-based positions for values. Test n=1,
16,17,1025,65539. Pause before the first replayed pair. Record
retained length, replay list capacity and the sizes of the state
and an Int key/value pair. Resume, verify all 2n pairs in order
and require zero capacity on completion.

For the negative compile test instantiate a join with Int
keys and List[Int] values. Capture a mutable ImmSpan of an
outer List. Try assigning ImmSpan(right) to that span inside
the receiver. Require the diagnostic about unequal origins
when compiling against the package.

### C127 · Grouped reductions

For the C125 lengths, use keys ⌊i/w⌋−3 with w=1,3,17,8192 and
values (37i+⌊i/11⌋+3) mod 19 minus 9. Use Boost.Algorithm
`algorithm/cxx17/reduce.hpp` to apply `boost::algorithm::reduce`
to each known range of 64-bit integers, starting with zero.
Compare all keys and totals for batches of 1,7,64,8192 records.
Grouping, boundary timing and rejection behavior are native checks.

[Time](batch-processing.md#c127--grouped-reductions) n=31,4097,
65539 and w=1,17,65539. Use keys ⌊i/w⌋ and the C125 alternating
values minus 9. Check each group against a Dict built before
timing. Time creation, feed, completion and result destruction
with batches of 1,64,n. Keep the results and consume the sum of
3 times each group key plus the group total. Use max(2,min(4096,
⌊65536/n⌋)) reductions per batch.

Measure capacity separately on 65,539 rows of value one at
the same three widths and batch sizes. At a stop offset s>0,
there must be ⌊(s−1)/w⌋ completed groups in total. Check
each batch against the increment of that count, including
the capacity of its output. Check the last carry separately.
Record the sizes of the state and a result entry.

### C128 · Incremental differences

Use Boost.Range `range/algorithm/set_algorithm.hpp` with integer
keys. Compare `boost::set_difference` in both directions for
removals and insertions and `boost::set_intersection` for common
keys. The adapter classifies changed values on common keys and
emits the ordered records. This is a partial comparison of
membership and event payloads. Boost does not provide the bounded
pull or replay contract here.

Use C125 lengths and C127 batch sizes. Key i−3 has old value
17i mod 19 minus 9. Try disjoint even and odd indices, identical
full lists, full lists with every new value incremented, and a
mixed case omitting multiples of three on the left and five on
the right, incrementing new values at multiples of four. Compare
event kind, key and both values, encoding absent values as zero
with absence determined by the kind.

[Time](batch-processing.md#c128--incremental-record-differences)
the C127 timing lengths, value variants, batch counts and key
limits 1,64,n. Use keys i and cases disjoint, unchanged and
every value incremented as above. Before timing validate ordered
replay and all payloads against two Dicts. Include construction,
pulls and result disposal. Keep each batch, consuming the sum
of keys plus old values and three times new values when present,
plus both input counts.

For list capacities use the same three cases and limits on
65,539 keys. Set old values to one. Use the same values for
disjoint or unchanged new keys and two for updates. Check each
event kind, key and batch length, peak length and reserved
slots, including zero allocation for unchanged keys. Record
event and differ sizes separately.

For the negative compile test define two callbacks for
Int keys and values. Each captures and increments the same
mutable Int cursor and then returns None. Pass both to
`read` with limit three. Require the mutable alias diagnostic
on the call.

## Boost.Statechart hierarchical dispatch

Compare the [machine](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/state_machine.hpp),
[custom reactions](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/custom_reaction.hpp),
[shallow history](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/shallow_history.hpp)
and [deferral](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/deferral.hpp)
with the graph in the [Kiln driver](../benchmarks/state_machine.mojo).
Start on with two children idle and busy. The other root is off.
Idle accepts a flip to busy when bit 4 is set, otherwise forwarding
to its parent. Busy flips to idle. The parent switches off on flip
or pause. A pause from off restores shallow history. Reset from
off starts on in idle. Idle defers parcels. The other two leaves
handle them by self-transition.

Start s at 20261227. Repeat s = 6364136223846793005s +
1442695040888963407 modulo 2⁶⁴. Dispatch its high 31 bits as v.
Use v modulo 4 for flip, pause, parcel or reset in order.
Accumulate codes by x ← 65599x + code modulo 2⁶⁴ from zero.
Record 100+state on entry, 200+state on exit, 300+rule then v
on transition, 402 on guard evaluation and 500 on a miss.
Compare the active leaf and cumulative code after every event
and after stopping. The [review](f-series/review-wave39.md) separates
the shared behavior from Kiln-specific limits and error cases.

## Boost.Serialization typed archives

Use [binary archives](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/archive/basic_binary_oprimitive.hpp),
[version 7 on the test class](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/serialization/version.hpp),
[vector](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/serialization/vector.hpp)
and [optional](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/serialization/optional.hpp)
from the same revision. Compile the binary archive sources there.
Round-trip each class with Boost, checking the version, exact
floating-point bits, optional presence and ordered values.
Separately render the [Kiln format](archive.md) with unsigned
shifts on those recovered values.

Use the [statechart generator](#booststatechart-hierarchical-dispatch).
For record j = 0 through 8,191 advance once. Use bits 17 through
32 for a big-endian station number and all 64 bits for a little-endian
binary64 field. For multiples of five omit the samples. Otherwise
take 31j mod 67 further generator steps, using each high word as
a big-endian signed 32-bit sample. Set the record tag to `0x10203040`
and version to 7. Check every byte, decode through the general
sequence policy and compare the reconstructed data again. See the
[review](f-series/review-wave40.md) for results and framing limits.

## Boost.Lockfree and Boost.Atomic handoff

Compare [spsc_queue](https://github.com/boostorg/lockfree/blob/d0172a27422e0c6359ab9fbcd7942aa9ba724103/include/boost/lockfree/spsc_queue.hpp),
[spsc_value](https://github.com/boostorg/lockfree/blob/d0172a27422e0c6359ab9fbcd7942aa9ba724103/include/boost/lockfree/spsc_value.hpp)
and an independent bounded update loop using
[boost::atomic](https://github.com/boostorg/atomic/blob/8903e3ab03ab2f08c287608f204770f70cd1d6e9/include/boost/atomic/atomic.hpp).
The [native APIs](handoff.md) use the pinned Mojo
[Atomic](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/atomic/atomic.mojo)
and [ArcPointer](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/memory/arc_pointer.mojo).
Use the standard Deque for the sequential FIFO model.

Advance the [statechart generator](#booststatechart-hierarchical-dispatch)
once per operation, continuously across capacities 1, 2, 7, 17,
32, 63, 128 and 255. Reset the channels and a counter limited
to 137 at each capacity. For each of 8,192 operations take the
high 31 bits as v. Select by (s shifted right 17) modulo 9 in
this order. Push v, pop, push a batch, pop a batch, publish v,
take, reserve, saturating add or release. Request v modulo 24
batch elements, incrementing the input from v. Fold popped
elements into the returned count with multiplier 65,599 modulo
2⁶⁴. Use v modulo 129 as the counter amount. Compare the result,
readable and writable counts and counter after every operation.
Use [separate worker tests](f-series/review-wave41.md) for concurrency.

## Boost.Graph community detection

Use [Newman–Girvan quality](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/louvain_quality_functions.hpp)
and [aggregation and Louvain clustering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/louvain_clustering.hpp)
on an undirected adjacency list with vector-backed vertices and
binary64 edge weights. Kiln accepts integral weights and uses
[exact score comparisons](community.md). The pinned Mojo standard
library supplies the storage and sorting primitives. It has no
matching community objective.

Use the [statechart generator](#booststatechart-hierarchical-dispatch)
continuously across graphs j = 0 through 2,047. Take n = 1 + 47j mod
23 and 1 + 37j mod (5n) edges. Use one draw per vertex with the
high word modulo (1 + j mod n) as initial label. Use one draw s
per edge, shifting right by 32 and 21 and reducing modulo n for
the endpoints. Give it weight 1 + s mod 37. Use one draw per move
for 32 successive changes, shifting by 33 and 12 respectively for
the vertex and destination, again modulo n.

Recompute full Boost quality before and after each change.
Compare the coarse graph from `louvain_detail::aggregate` through
its list of original vertices and a dense upper-triangle weight
table. Separately run Boost clustering with `std::mt19937` seeded
by 2026+j. Both optimizers start from singletons. Rescore each
result independently with exact integer degrees and internal
weights. Compare labels and scores separately because Boost
shuffles the visitation order. See [wave 42](f-series/review-wave42.md).

## Boost.Iterator and Boost.Range substitution

Use the [four pinned headers](../prompts/f-adapters.md#wave-43--lazy-generation-and-substitution)
for function input, range replacement, predicate replacement and
permutation iterators. Treat dereference followed by increment as a
single pull. Use non-throwing callbacks and signed integer values.
The Mojo standard library supplies `map` and span iteration. The Kiln
variants specify permanent exhaustion and retain a checked index plan.

For s in [0, 4096) let n = 47s mod 193. Initialize a 64-bit state to
20261227 + s. Advance each time by multiplying by 6364136223846793005
and adding 1442695040888963407 modulo 2⁶⁴. Emit the upper 32 bits
modulo 23, minus 11. Compare n values, the final state, replacement
of s mod 13 − 6 with 99 and replacement of negatives with s mod 17.
Use m = 43s mod 229 offsets for nonempty sources and zero otherwise.
For i in [0, m) add i mod 7 at offset (37i + 3s) mod n, comparing
the value after each update and the final array. See the
[review](f-series/review-wave43.md) for results.

## Boost.Range joins and projections

Use the [four range targets](../prompts/f-adapters.md#wave-44--borrowed-range-composition)
on signed 64-bit values and vectors of pairs. For s from 0 to 8,191
use lengths n = 47s mod 129 and m = 73s mod 113. Assign the left
sequence aᵢ = 17i − s and the right sequence bᵢ = 3s − 13i.
Prepare pairs (i mod 11, aᵢ) before adding seven through the join.

On updated a take stride d = 1 + s mod 8 and reverse the result.
For k selected values choose l = 37s mod (k + 1) and h = l +
11s mod (k − l + 1). Read [l, h) with `sliced`. Add each projected
key to its corresponding value. Compare all updates, selected values
and final pair fields as in the [review](f-series/review-wave44.md).

## Boost.HOF function adapters

Use [the four HOF headers](../prompts/f-adapters.md#wave-45--function-composition)
at `462ccc63df6f7e9d82a1d95afa705e2c9bb91f51`. For case i from
0 to 8,191, set b = (i mod 73) − 36 and c = (i mod 127) − 63.
Set u = i + 20261227 and take 1 + (i mod 31) pairs. Before each
pair advance by 6364136223846793005u + 1442695040888963407 modulo
2⁶⁴. Use x = ((u >> 32) mod 4501) − 2250 and
y = ((u >> 12) mod 307) − 153.

Compose multiplication by five outside addition of b, flow through
the same two functions in written order, flip (a, t) ↦ 7a − t on
(y, x) and bind c in that function before passing y. Finally chain
the composite, the flow and the bound function on x. Compare with
the closed forms in [wave 45](f-series/review-wave45.md).

## Boost.Assign bounded construction

Use [the list inserter and list builder](../prompts/f-adapters.md#wave-46--builders-for-ordered-sequences)
at `ed938773ebdaf8cec5aba034be3d22ab20f6f2d3`. For case i from
0 to 8,191, take n = i mod 37, r = 17i mod 47, k = 13i mod 67,
h = 19i mod (k + 1) and m = i mod 17. Start the list with i and −i.
Add n copies of i − 20. Generate r values i + 3j for one-based j.
Supply k values 5 + 2j for zero-based j and set the bound to allow
h more. Pass that prefix to the reference range call.

Start a separate 17-element array with i, repeat i + 1 a further m
times and fill the remaining cells with consecutive integers starting
at r + 1. Compare both sequences, length and counts against explicit
lists as in [wave 46](f-series/review-wave46.md).

## Boost.PolyCollection typed segments

Use [variant collection and algorithm headers](../prompts/f-adapters.md#wave-47--heterogeneous-collections)
at `c8df709f6eb04c27342bc8e4198269a9e55f726f`. Choose three
distinct integer record types. For s from 0 to 8,191, take
137s mod 129 rows starting with u = 20261227 + s. Before each
insertion advance u by 6364136223846793005u + 1442695040888963407
modulo 2⁶⁴. Use segment u mod 3 and value (u >> 32) mod 997.

Add seven to every element of the middle segment. Sum with
`for_each<all_types>` and count matches with `count_if<all_types>`,
selecting values whose remainder modulo five is below two.
Split each Boost segment by this predicate and compare sizes, matches
and survivors with the [native extraction](f-series/review-wave47.md).

## Boost.Nowide Unicode recovery

Use [the Nowide UTF conversion headers](../prompts/f-adapters.md#wave-48--unicode-recovery)
at `e45509e57f2c2b2afa08b6df538d6933fac60fcd`. For s from 0 to 8,191
use n = 47s mod 74. Before each unit advance u from 20261227 + s
by 6364136223846793005u + 1442695040888963407 modulo 2⁶⁴.
Use ASCII when s mod 3 is zero or when it is two and the index i
is not divisible by 19.

- Bytes use (u >> 32) modulo 128 for ASCII or 256 otherwise.
- Wide ASCII uses u mod 128. For other wide values at indices
  divisible by four use 0xD800 + u mod 2048.
- Remaining UTF-16 and UTF-32 positions use u modulo 65536 and
  0x130000 respectively.

Compare length-aware `utf::convert_string` in all four directions,
including embedded zeros. Use `utf::convert_buffer` with extra
terminator space for the [timed cases](f-series/review-wave48.md).

## Boost.Nowide and Boost.Algorithm fields

Use [quoted, erase and join](../prompts/f-adapters.md#wave-49--fields-and-quoting)
with a narrow POSIX path and the classic locale. For s from 0 to
8,191 use n = 47s mod 87. Before each byte advance u from 20261227+s
by 6364136223846793005u + 1442695040888963407 modulo 2⁶⁴.
Take (u >> 32) modulo four when s is divisible by three, otherwise
modulo eleven. Index bytes 97, 65, 98, 66, 32, 47, 9, 92, 34, 0, 1.

Quote all bytes. Read the result after tab and space, followed by
a space and `Tail`. For s mod 3 equal to one, read a bare z and
the original bytes in place of the quoted spelling. Erase a prefix
of length min(n,s mod 5) at occurrence (s mod 8)−4, twice with
different case policies. At each multiple i of five below n take
up to i mod 6 bytes from i. Join fields whose length modulo three
differs from one with `<>`. See [wave 49](f-series/review-wave49.md).

## Boost.URL numeric host values

Use [the IPv4 and IPv6 headers](../prompts/f-adapters.md#wave-50--numeric-uri-host-values)
and corresponding implementations under `src` at
`7129f9c84d21c98bd158a0a08fac357e7f41876c`. Link the same URL
sources used by the URI edit comparison. For s from 0 to 16,383,
start u at 20261227+s. Advance by 6364136223846793005u +
1442695040888963407 modulo 2⁶⁴ before each octet.

Use the upper 32 bits of the first word for IPv4. For IPv6, use
bits 32–39 at position j if s is divisible by three or bit ⌊j/2⌋
of s is set. Use zero otherwise. Replace the first twelve bytes by
the mapped prefix when s is divisible by five. Render, parse and
compare spelling, value, mapped status and all bytes. Replace byte
s modulo the rendered length by byte s mod 6 of `09.:fz`, then
compare acceptance. See [wave 50](f-series/review-wave50.md).

## Boost.Timer wall time and progress

Use [the Timer headers](../prompts/f-adapters.md#wave-51--timers-and-progress)
and `src/cpu_timer.cpp` at `b7f65f09a0975f26cb294eebd8b17e91a5beff3f`
under the Boost Software License 1.0. For s from 0 to 4,095 start u at
20261227+s. Repeat 1 + s mod 47 times, first advancing u by
6364136223846793005u + 1442695040888963407 modulo 2⁶⁴. Accumulate the
upper word mod 100,000 as a running interval, then skip u mod 10,000
paused nanoseconds. Compare the sum with a separate integer recurrence.
Compare `cpu_timer` flags on start, double stop, double resume and
stop followed by restart.

Format ((u >> 16) mod 1,000,000) × 1,000,000 + 123,457 nanoseconds
using `in %w s (%w)` and s mod 10 places. Compare with `timer::format`
and exact decimal rounding. Capture the full display for 1 + s mod 509
units, advancing by 1 + s mod 17 or the remaining count, whichever
is smaller. Compare lengths and every byte. See [wave 51](f-series/review-wave51.md).

## Boost.Ratio

Use [ratio_fwd.hpp](https://github.com/boostorg/ratio/blob/6eceadad2eb04f00b8cae5e400f7bee34c2d501f/include/boost/ratio/ratio_fwd.hpp)
and [ratio.hpp](https://github.com/boostorg/ratio/blob/6eceadad2eb04f00b8cae5e400f7bee34c2d501f/include/boost/ratio/ratio.hpp)
with `detail/gcd_lcm.hpp` at the same revision under the
[Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Boost reexports standard ratio operations and adds `ratio_gcd`.

For the [comparison](e-series/review-wave41.md) instantiate
`boost::ratio` for (17j mod 47 − 23)/(j mod 19 + 1) and
(1 + 13j mod 43)/(−1 − 5j mod 29), j from 0 to 255. Group
64 pairs per translation unit. Add (M−1)/(M−1) paired with
M/M and with −1/1 in each unit, M = 2⁶³−1. Compare both inputs,
`ratio_add`, `ratio_subtract`, `ratio_multiply`, `ratio_divide`,
`ratio_gcd` and each of the six comparisons. Print n for denominator
one and n/d otherwise. For build timings use the first 1, 16 and
64 rows in the [native driver](../benchmarks/static_ratio.mojo)
and an equivalent constexpr reduction under Boost. Keep C++ in
ignored sources.

## Boost.Decimal finite quantities

Use [decimal64_t.hpp](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/decimal64_t.hpp),
`detail/add_impl.hpp`, `detail/quantize_impl.hpp`, `charconv.hpp`
and `cfenv.hpp` at the same revision under the
[Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Select `fe_dec_to_nearest`. Use `frexp10` and `signbit` to compare
numeric values after removing trailing zeros and `quantexpd64` to
check quantization. Match infinity to overflow and a NaN from an
impossible scale change to a precision error. Check `from_chars`
consumes the entire field. Keep C++ drivers in ignored sources.

For the [comparison](e-series/review-wave42.md) initialize s at
20261227 and iterate 6364136223846793005s + 1442695040888963407
modulo 2⁶⁴ twice per row. Call the results u and v. For i from
0 to 32,767 choose coefficients a and b from u and v modulo
19999999999999999 minus 9999999999999999. Shift u right by 11
and v by 12, take each modulo 768 and subtract 398 for e and f.
For even i replace f by e + ((v shifted right by 21) mod 41) − 20.
Use e + ((v shifted right by 26) mod 38) − 17 for the target
quantum. Clamp both to [−398, 369].

At multiples of 7 set a to i mod 17 − 8. At multiples of 13 set b
to 5(i mod 11 − 5). At multiples of 29 set b to −a and f to e.
Finally at multiples of 97 set a to 10¹⁵, b to −6 and f to the
larger of −398 and e−2. Compare the sum, difference, ordering,
equality, quantization and text round trip. Interpret u as a signed
word c and use h = i mod 808 − 420 for construction from c and h.
Also parse c followed by a point, unsigned v and exponent h. Use
[Multiprecision](../prompts/e-next.md#wave-37--owned-integers)
`cpp_int` for independent alignment, whole-number division and
nearest-even rounding at the required exponent.

## Boost.Decimal products and adjacency

Use the [same Decimal revision](#boostdecimal-finite-quantities)
and rounding mode for `operator*`, `operator/`, `fma` and `nextafter`
towards both infinities. For the [review](e-series/review-wave43.md)
reset s to the same seed. Take three updates per row u, v and w.
Compute a, b and c from these as above. Compute e, f and g from
the same words with right shifts of 11, 12 and 13 respectively.
For even i, replace g by e + f + ((w shifted right by 21) mod 41)
− 5 and clamp g to [−398, 369]. Apply these overrides in order
starting with row zero.

| Multiple of | Change |
|---:|---|
| 7 | a = i mod 17 − 8 |
| 13 | b = i mod 41 − 20 |
| 29 | b = 1, f = 0, c = −a, g = e |
| 97 | a = 2000000000000001, b = 5, c = −1 for even i and 1 otherwise, e = f = 0, g = −398 |
| 173 | a = 9999999999999999, e = 369, b = 2, f = 0, c = −a, g = e |

For all 49,152 rows compare exact stored terms and errors to
`cpp_int`. Align the full product with the addend before rounding.
Use the quotient's leading decimal place to select the denominator
for integer rounding. For neighbors expand to the finest allowed
scale and step one unit, allowing another digit towards zero at
a decade boundary. Check numeric equality against Boost after
normalizing trailing zeros. Handle zero divisors separately.

## Boost.uBLAS packed matrices

Use [symmetric.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/symmetric.hpp),
`hermitian.hpp`, `matrix_expression.hpp` and `blas.hpp` at the
same revision under the [Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Select row-major `symmetric_matrix` and `hermitian_matrix`,
both triangle choices and `std::vector` backing storage. Use
`insert_element` for conjugate writes, const coordinate access,
`prod` and `blas_2::sr`. Keep C++ adapters in ignored sources.
See the [review](e-series/review-wave44.md).

For each order 0, 1, 2, 3, 7, 8, 9, 16, 17, 31, 33, 65 and 129
take t from 0 to 5. Set d = 8 for even t and d = 37 otherwise.
Use xᵢ = (((43i + 39t) mod 113) − 56)/d. For j ≤ i set
v = (((691i + 79j + 157t) mod 997) − 498)/d. Write v and
the complex pair (v, (i−j)(t+1)/d) to (i,j), reversing the
indices if i+j+t is a multiple of three. Multiply by x, then
apply the rank-one update with scale (t−2)/d.

Compare row-major expansions and packed order, all products and
all updated cells. Compare explicit ordered `std::fma` evaluations
exactly. Compare Boost's arithmetic exactly for d = 8 and use
the scale-dependent bound in the review for d = 37.

## Boost.uBLAS tensor products

Compare [tensor multiplication](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/tensor/multiplication.hpp)
with the [four Kiln operations](tensor-products.md).
For t from 0 to 511 use p = 1 + t mod 5, q = 1 + ⌊t/5⌋ mod 5,
r = 1 + ⌊t/25⌋ mod 6, u = 1 + 31t mod 17, m = t mod 3.
Take A of shape (p,q,r) with offset 1 and steps
(2r+2, p(2r+2), 2). Let d be its extent on axis m.
B and M are contiguous, of shapes (r,p,u) and (u,d).

Set A(i,j,k) to (((19i+173j+7k+23t) mod 89)−41)/8.
At flat index i set B to (((83i+31t) mod 107)−49)/8 and
M to (((29i+11t) mod 53)−26)/8. Compare `outer` with M,
`ttv` with its first row and `ttm` with M on axis m. For `ttt`
pair (2,0) of A with (0,1) of B, then contract A with itself
over (1,2,0) in each view. Convert axes to Boost's one-based
convention and supply the unpaired axes first in each permutation.
Compare all result lengths and all values scaled by 64 exactly.
See the [review](e-series/review-wave45.md) for counts.

## Boost.Odeint explicit steps

Compare [RK4](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/runge_kutta4_classic.hpp),
[modified midpoint](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/modified_midpoint.hpp),
[Cash–Karp](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/runge_kutta_cash_karp54.hpp)
and [fixed-count integration](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/integrate_n_steps.hpp)
with the [native solver](explicit-steps.md).

For s = 0 through 2,047 take dimension 1 + (47s mod 39), clock
((s mod 23)−11)/8 and step (−1)ˢ(1 + s mod 8)/128. Set component i
to (((37i+17s) mod 113)−52)/8. When bit 1 of s is set use
(y[(i+1) mod n]−y[i])/4 + t/8. Otherwise use t/2−y[i]/4.
Cycle through widths 1, 2, 4, 8 and 16. Restart for each stepper.
Use 1 + (13s mod 16) midpoint substeps. Compare Cash–Karp estimates,
each observation of an RK4 grid with 17s mod 33 steps, and the
returned time and state. Check clocks and call counts exactly.
See the [review](e-series/review-wave46.md) for numerical limits.

## Boost.Odeint adaptive integration

Compare [controlled integration](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/integrate_adaptive.hpp),
[dense observation grids](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/integrate_times.hpp),
[step checks](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/max_step_checker.hpp)
and [ordered observers](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/observer_collection.hpp)
with the [native drivers](adaptive-integration.md).

For s = 0 through 1,023 take dimension 1 + (47s mod 19) and
initial component i equal to (((37i+17s) mod 113)−52)/8.
Use yᵢ′ = −(1 + ((i+s) mod 4)) yᵢ / 4 from zero to (−1)ˢ.
Start with signed step (−1)ˢ (1 + s mod 8)/8 and both tolerances
10⁻¹⁰. Compare the endpoint, then restart and sample 33 equally
spaced points, repeating indices 5, 16 and 27. Cycle widths
1, 2, 4, 8 and 16. Verify observer order 1, 2, 3 on every sample.
Separately compare the prefix reached when observer s mod 6
among 1 through 4 raises. For a gap limit s mod 9 compare 24
attempt outcomes, resetting before indices congruent to 3 modulo
7. Kiln additionally limits the entire run. See the [review](e-series/review-wave47.md).

## Boost.Odeint separable and stiff steps

Compare [symplectic Euler](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/symplectic_euler.hpp),
[McLachlan SB3A](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/symplectic_rkn_sb3a_mclachlan.hpp),
[implicit Euler](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/implicit_euler.hpp)
and [Rosenbrock 4](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/rosenbrock4.hpp).
The [native solvers](stiff-steps.md) use the pinned standard
library for lists, spans, finite checks and fused arithmetic. The
time steppers and [pivoted LU](dense-matrix.md) are Kiln operations.

For s = 0 through 1,023 take n = 1 + 47s mod 19, initial time
((s mod 13)−6)/8 and four steps of magnitude (1 + s mod 7)/128,
negative if bit one of s is set. Set xᵢ = (((37i+17s) mod 113)−52)/8
and pᵢ = (((19i+41s) mod 73)−32)/16 with zero-based indices.
For separable motion set q = x, drift (1 + i mod 3)pᵢ/4 and
kick −qᵢ(1 + qᵢ²/64). For stiff systems take y = x and

    fᵢ = −(1 + (i+s) mod 7) yᵢ/2 + yᵢ₊₁/8 + bᵢ t

with a zero beyond the last element. Set bᵢ = (1 + i mod 3)/4
for odd s and zero otherwise. Use Boost implicit Euler tolerance
10⁻¹² and native defaults. The upper triangular system avoids
repeated pivoting in the reference implementation.

Compare all clocks, states and Rosenbrock corrections. For
Rosenbrock run the unmodified reference on both the original and
the autonomous extended systems, adding the time coordinate
with derivative one. Also supply a coefficient policy changing
only the sign of d₄. Record all discrepancies separately. See
[wave 48](e-series/review-wave48.md) for tolerances and results.

## Boost.Accumulators joint markers

The [four headers](../prompts/e-extensions.md#wave-49--joint-and-weighted-marker-estimates)
use Accumulators revision `6bd97b3843f3488af28c18aa9d0f06275b6c6c75`.
Use `double` samples and weights. Track 0.05, 0.25, 0.5, 0.75 and
0.95 jointly, a single weighted 0.75 and a CDF with 12 cells.

For stream j from 0 to 63 start s at 20261227 + 257j. For each
k from 0 to 1,023 advance s by 6364136223846793005s +
1442695040888963407 modulo 2⁶⁴. Use weight (1 + ((s >> 16) mod 8))/4.
For the first 13 observations take ((11k + j) mod 13) − 6.
Afterwards select by j modulo 4 from (((s >> 32) mod 1000003) −
500001)/4096, k, −k and (s mod 11) − 5. Compare every ready estimate
and both coordinates of every ready CDF boundary. Equal-height
weighted startup uses a separate native test because the reference
sort does not specify the order of equal keys. See
[wave 49](e-series/review-wave49.md) for results.

## Boost.Accumulators density and tails

Use the [density, weighted density, tail quantile and mean headers](../prompts/e-extensions.md#wave-50--histograms-and-tails)
at `6bd97b3843f3488af28c18aa9d0f06275b6c6c75`. Use doubles and
positive weights. For stream s from 0 to 2,047 choose n = 16 + 37s
mod 242, calibration size 1 + 11s mod 13, bin count 1 + 47s mod 31
and tail capacity k = floor(n/2) + 1.

Start u at 20261227 + s. For each zero-based row i advance u by
6364136223846793005u + 1442695040888963407 modulo 2⁶⁴. Use weight
(1 + u mod 13)/4. Select the observation by s modulo 4 from
(((u >> 32) mod 201) − 100)/8, i, −i and (u mod 7) − 3.
Compare every bin label and probability. Query both tails with
included fractions 1/16, 1/8, 1/4, 3/8 and (k − 1/4)/n,
passing one minus the fraction for the right tail. Compare direct
order statistics, whole means and the separate expressions recorded
in [wave 50](e-series/review-wave50.md).

## Boost.Accumulators weighted moments

Use [the four weighted estimators](../prompts/e-extensions.md#wave-51--weighted-moments)
at `6bd97b3843f3488af28c18aa9d0f06275b6c6c75` with doubles and
positive weights. For stream s from 0 to 4,095 set n to 17 + (37s
mod 191). Start u at 20261227 + s, advancing before each row by
6364136223846793005u + 1442695040888963407 modulo 2⁶⁴. Use

- x = (((u >> 32) mod 81) − 40)/8
- y = (((u >> 16) mod 127) − 63)/16
- w = (1 + u mod 17)/4

Compare covariance, skewness, excess and raw powers one through four.
Repeat the centered comparisons after adding 2⁴² to x and subtracting
2⁴² from y. Split after s mod (n + 1) rows and merge the pieces.
See [wave 51](e-series/review-wave51.md) for the exact-sum check.

## Boost.Math signal sparsity and quality

Use [signal_statistics.hpp](../prompts/e-extensions.md#wave-52--signal-statistics)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10` with doubles. For s
from 0 to 4,095 start u at 20261227 + s, advancing before each row
by 6364136223846793005u + 1442695040888963407 modulo 2⁶⁴.
Take n = 24 + (37s mod 191) observations with zero-based index i.

- x = 2(i mod 4) − 3 + (((u >> 32) mod 33) − 16)/32
- y = x + (((u >> 16) mod 31) − 15)/64

Copy x before the two absolute Gini calls. Compare Hoyer, centered
oracle ratios on x and y, and the M2M4 ratio on x with default
kurtoses. Include both decibel outputs. Add 2⁴² to both columns and
split at s mod (n + 1) to test merged reference measurements.
See [wave 52](e-series/review-wave52.md).

## Boost.Math stable transforms

Use [the four special functions](../prompts/e-extensions.md#wave-53--stable-transforms)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10` with doubles. Include
`logsumexp.hpp` once to import `logaddexp` as well. For s from 0
to 2,047 choose n = 1 + (37s mod 57) and start u at 20261227 + s.
Each observation first advances u by 6364136223846793005u +
1442695040888963407 modulo 2⁶⁴. Put D = 2048 when s is divisible
by three and 16 otherwise.

- x = (((u >> 32) mod 22001) − 11000)/D
- y = (((u >> 13) mod 22001) − 11000)/D
- p = (1 + u mod 1048575)/1048576 except when s is divisible by four,
  when p = 1/2 + ((u mod 17) − 8)·2⁻⁵³

Use x for sigmoid and reduction, p for logit, and x and y for addition.
Check the derivative independently as described in
[wave 53](e-series/review-wave53.md).

## Boost.Math elementary differences

Use [the four elementary headers](../prompts/e-extensions.md#wave-54--elementary-differences)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10` with doubles, including
`sinhc_pi` for sinh(x)/x. For s from 0 to 1,023 generate 1 + (37s
mod 47) inputs. Before each input advance u from 20261227 + s by
6364136223846793005u + 1442695040888963407 modulo 2⁶⁴. Put
a = ((u >> 32) mod 127) − 63 and b = ((u >> 16) mod 57) − 28.
Select power-minus-one arguments (x,y), perturbed power (q,z),
square-root argument r and cardinal sine argument t by index i.
The remainder of b has the sign of b.

| i mod 6 | x | y | q | z | r | t |
|---|---|---|---|---|---|---|
| 0 | 1+a·2⁻⁵² | b/8 | a·2⁻⁶² | b·2⁵⁵ | q | q |
| 1 | 1+a/128 | b·2⁻⁵² | a/512 | y | a·2⁻⁶³ | a/512 |
| 2 | −2−a/64 | b rem 9 | x−1 | y | −1+(u mod 16)·2⁻⁵³ | 11.25a |
| 3 | 1+a·2⁻⁵² | b·2⁴⁸ | a·2⁻⁵² | y | a·2⁻¹⁰⁰ | a/256 |
| 4 | 8+a/32 | b/4 | x−1 | y | x | a/128 |
| 5 | 1+a/128 | b/4 | a/128 | y | ((u mod 255)−127)/128 | (((u >> 41) mod 4097)−2048)/512 |

[Comparison limits](e-series/review-wave54.md)

## Boost.Random word streams

Use [the SplitMix64 and xoshiro headers](../prompts/e-extensions.md#wave-55--reproducible-word-streams)
at `edf1d832230b608ab633d9e0756469a309430b68`. Compare `splitmix64`,
`xoshiro256pp`, `xoshiro256mm` and `xoshiro256d`. For i from 0 to
2,047, use seeds 0, 1, 2⁶⁴−1 for the first three, followed by
6364136223846793005i + 1442695040888963407 modulo 2⁶⁴.
Discard 2⁶⁴−1−i on SplitMix64 when i is divisible by three and
the seed otherwise. Use n = (37⌊i/8⌋) mod 65.

Collect n draws with each fill and one more draw using the ordinary
next method. Multiply doubles by 2⁵³ for exact integer comparison.
Repeat at each of four widths with consecutive seeds assigned to
lanes. See [wave 55](e-series/review-wave55.md).

## Boost.Math objective minimization

Use [the minimization headers](../prompts/e-extensions.md#wave-56--objective-minimization)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10`. For s from 0 to 511
set n = 1 + (37s mod 57), k = 1 + (s mod 9) and c = ((s mod 101)−50)/8.
For t = x−c, minimize t², |t| or t²(1+t²) by s mod 3 on [−3,4].
Use 26 bits and 128 iterations in Boost. Kiln uses its default
absolute tolerance and evaluation cap.

Start n coordinates at (i−11)/8. Apply k updates for gradient 2(x−c),
rate 1/8 and momentum 1/2. Compare both Boost update policies and
separate dyadic recurrences. For one worker and n box trials use
seed 20261227+s. The adapter passes the seed through the worker
constructor, then returns SplitMix64 words with the low 11 bits
cleared to align the uniform draws. Minimize the sum of squares on
[−2,2] × [−1,3]. Compare the winning coordinates and all prefix
minima from the query log. See [wave 56](e-series/review-wave56.md).

## Boost.uBLAS banded and triangular systems

Use [banded and triangular storage](../prompts/e-extensions.md#wave-57--dense-structure)
at `212d9b43ad02080bb5a5d8729fcbc2e281516708`. For s from 0 to 1,023,
let m = 1 + s mod 23 and n = 1 + (37s mod 25). Take lower bandwidth
⌊s/3⌋ mod m and upper bandwidth ⌊s/2⌋ mod n. Set stored a(i,j) to
31i + j − 18. Compare all cells of the transpose and its product
with x(i) = i − 5 using `prod(trans(a), x)`.

For each triangular orientation and diagonal policy use order n,
stored off-diagonals ((i+j) mod 5 − 2)/8 and explicit pivots 2.
Generate the right sides by multiplying by solutions (k mod 13) − 6
for linear row-major index k over 1 + s mod 11 columns. Compare
`inplace_solve` with the planted solutions and the native result.
See [wave 57](e-series/review-wave57.md).

## Boost.uBLAS complex sparse products

Use [compressed storage and sparse operations](../prompts/e-extensions.md#wave-58--complex-sparse-products)
at `212d9b43ad02080bb5a5d8729fcbc2e281516708`. For s from 0 to 1,023,
let m = 1 + s mod 13, n = 1 + (37s mod 27) and k = 1 + (17s mod 11).
Build row-major m × n and n × k `compressed_matrix` objects over
`complex<double>`. Use ordered real and imaginary pairs.

Set a(i,j) = (i−j, j+1) unless i+j+s is divisible by four. Set
b(j,p) = (p+1, −j) unless j+p+s is divisible by three. Leave the
other entries zero. Use x(j) = (1, j−1) and y(i) = (i, −2).
Compare the first nonzero count, `prod(a,x)`, `prod(herm(a),y)`
and every cell of `sparse_prod(a,b,c)`, including implicit zeros,
with the native and independent dense results. See [wave 58](e-series/review-wave58.md).

## Boost.Graph augmentation and clustering

Use the [Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
at `b814cc4b177ee46477139c5a2f4e9af5c80b4e43` and its
[Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph)
at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd`.
Retain the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt)
and the header notices in `sources/`. Use the include roots of the
superproject's pinned modules, checking compiler dependencies for
accidental system headers. Build comparisons separately with
`g++ -std=c++20 -O3 -march=native -DNDEBUG` and
`pixi run --locked mojo build -O 3 -I src`.

- F205 uses [make_connected.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/make_connected.hpp)
  and its stable `planar_detail/bucket_sort.hpp`. Enumerate every simple
  graph for n = 0 through 6. Assign bits from least significant in
  lexicographic order of u < v, insert (v,u) into an undirected
  `adjacency_list<vecS,vecS,undirectedS>` with n vertices and save the
  edge count. Call `boost::graph::make_connected`. Compare n, mask,
  added count and all newly appended ordered endpoint pairs with
  [connecting_edges](graph-augmentation.md#f205--connecting-components).
  All 33,868 rows matched. Kiln returns additions separately.
- F206 uses [make_biconnected_planar.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/make_biconnected_planar.hpp).
  Generate all 46,234 increasing rooted trees on 1 through 9 vertices.
  For each n, take codes from 0 to (n−1)! exclusive. For i from 1 to
  n−1 insert (i, code mod i), then integer-divide code by i. Assign
  consecutive edge indices and take each row in incidence order. Use
  the F205 graph with an integer edge index. Compare augmented edge
  count, articulation count, component count and planarity, in order,
  with the [native augmentation](graph-augmentation.md#f206--bypassing-articulation-vertices).
  Boost recomputes planarity with `boyer_myrvold_planarity_test` and Kiln
  checks the returned rotation. All rows agreed. The particular bypasses
  can differ because Kiln updates the embedding during insertion.
  Nested branches and loops use independent native witnesses.
- F207 uses [bc_clustering.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bc_clustering.hpp).
  Generate all simple graphs on five vertices as in F205 but insert
  (u,v) and store sequential input edge indices. Use
  `betweenness_centrality_clustering` with an external double score map
  indexed by original ID. Have the callback record each proposal and
  return `bc_clustering_threshold<double>(t)` applied to that proposal,
  using t in {0, 1.5, 2, 3.75, 10}. Compare the mask, 4t, all proposal IDs
  and scores rounded to the nearest billionth (half up), component labels
  and surviving IDs with [Kiln](betweenness-clustering.md). All 5,120
  rows agreed. Independent native shortest path counts also cover
  multigraphs, stopping budgets and isolates.
- F208 uses [random_spanning_tree.hpp](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/random_spanning_tree.hpp),
  `loop_erased_random_walk.hpp`, `random.hpp` and
  [Boost.Random](https://github.com/boostorg/random/tree/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random)
  at `edf1d832230b608ab633d9e0756469a309430b68`
  (`mersenne_twister.hpp`, `uniform_int_distribution.hpp`).
  Enumerate connected five-vertex masks in increasing F205 order and
  roots 0 through 4 per graph. Use one continuous MT19937 stream seeded
  with 109, counting generator calls. Use a constant unit weight map
  in Boost and a 1,024-word budget per tree in
  [Kiln](random-spanning-tree.md). Replace Boost's null root predecessor
  with the root. All 3,640 parent vectors and per-tree draw counts
  matched. Short tapes, small alphabets and exhaustion use independent
  tests because the Boost walk does not impose a word budget.

### Graph timing panel

The [native driver](../benchmarks/graph_augmentation.mojo) uses
n = 7, 65, 257, 4097. Prepare inputs outside timing. Repeat each case
max(2, floor(4096 / n)) times per sample, replacing n by n² for modes
5 and 6. Run two warmups and seven samples. Print nanoseconds per
call and a sum of 64-bit results modulo 2⁶⁴. Use three processes per
binary. Use the F205–F208 revisions above for these Boost workloads.

- Modes 0–2 use isolates, the edges (i−3,i) for i = 3 through n−1,
  and a path with edges (i−1,i) for i = 1 through n−1. Use
  `make_connected` with a visitor appending pairs to a fresh vector.
  Fold each pair into the edge count as h ← 257h + 31u + v.
- Modes 3–4 use the path and the star centered at zero with the
  rotation from `planarity`. Check the embedding before timing and
  fold the entire augmented edge list. Boost does not supply the
  updated embedding, so these two timings are native only.
- Through n = 257, mode 5 copies the path in Boost, runs clustering
  until two edges are gone, and labels the remaining components.
  Fold removed IDs, vertex labels and remaining IDs into zero in
  that order, using h ← 257h + x. Use the original zero-based edge IDs.
  Mode 6 closes the path with (n−1,0) and samples a tree rooted at 0.
  Copy the initial seed-109 MT19937 state per call. Kiln limits draws
  to 64n². Fold parents into the word count using the same recurrence.

Use the F205 adjacency list with edge indices in Boost. Its adjacency
storage is ready on entry. Kiln accepts the original edge list and builds
internal incidence tables within the call. Include allocation, results,
checksums and destruction in both. These are end-to-end API costs.

## Boost.Algorithm stable copies and output adapters

Use the [same superproject, license and separate builds](#boostgraph-augmentation-and-clustering).
For each length n = 0 through 12 and mask m = 0 through 2ⁿ − 1,
construct value i as 2i + ((m >> i) & 1). Test oddness. The low bit
gives the class and the remaining bits identify the source position.
Use n initialized slots per output for comparison. Truncation,
guard slots and resumption are independent native contracts.

- F209 uses Boost.Algorithm `b2ce2859f938e076e39bd35b22cab10c24d9a235`,
  [partition_copy.hpp](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/partition_copy.hpp).
  Compare n, m, predicate call count, two returned iterator distances,
  and every item of the true and false prefixes, in that order.
  All 8,191 rows matched [partition_copy](bounded-selection.md#f209--partition-copy).
- F210 uses [copy_if.hpp](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/copy_if.hpp)
  at the F209 revision. Compare n, m, predicate call count, returned
  iterator distance and the written prefix. All 8,191 rows matched
  the [scalar overload](bounded-selection.md#f210--copy-if). The
  [benchmark](../benchmarks/bounded_selection.mojo) also compares
  each specialized numeric output with the pinned standard filter.
  See the [timing procedure and checksum](f-series/review-wave53.md#selection-costs).
- F211 uses Boost.Iterator `9340e6ebdf17e487faf990b9d2ec7abd6cbac180`,
  [function_output_iterator.hpp](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/function_output_iterator.hpp).
  Use the same masks through n = 10. Assign each input through the
  output iterator or use F210's Boost predicate with that iterator.
  For each limit from zero to n, append each attempt to the trace,
  then throw if the previous delivery count equals the limit.
  Both [sink traversals](bounded-selection.md#f211--consume-via-callback)
  matched the predicate and delivery counts, error flag and ordered
  attempt list in all 40,962 rows.
- F212 uses Boost.Range `7481e429b023655a6e77799d5f2cf4788145d494`,
  [indirected.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/indirected.hpp)
  with Boost.Iterator
  [indirect_iterator.hpp](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/indirect_iterator.hpp).
  Read a noncopyable integer record per owner through the adaptor.
  For each n from 0 to 8, use n unique owners with IDs n down to 1,
  then all length-n sequences of three shared owners with IDs 0, 1, 2
  in least-significant-trit-first order. Compare length, forward
  iteration and reverse indexed access. All 9,850 rows matched
  [indirected](bounded-selection.md#f212--indirect-reads). Invalid
  indices, mutation and lifetime errors are native-only checks.

## Boost.Intrusive AVL multiset

Use [Intrusive](https://github.com/boostorg/intrusive/tree/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive)
at `de5924929620f34073ff21abe1ca0f84ba3bdb54` with the
[same superproject, license and separate builds](#boostgraph-augmentation-and-clustering).
Compare fixed-address records with `avl_set_member_hook<safe_link>`
and an `avl_multiset` using this member. Order solely by the record
key. The Kiln span adds exclusive binding and local indices.

- F213 uses [avl_set_hook.hpp](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/avl_set_hook.hpp)
  and [avl_set.hpp](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/avl_set.hpp).
  For n = 0 through 128 and each suffix starting at 0 through n,
  initialize n slots with key 17i mod 11 and payload i. Bind the suffix
  in Kiln, keep the index empty, and add three to each suffix payload.
  Compare keys, payloads, membership, payload address stability, size
  and destruction counts before and after releasing record storage.
  All 8,385 rows matched. [Native tests](intrusive-avl.md) also cover
  overlapping claims, moved views and rejected writes to keys.
- F214 uses the same member hook and multiset, including
  [avltree_algorithms.hpp](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/avltree_algorithms.hpp).
  Enumerate ternary key sequences of length 0 through 8 in
  least-significant-trit-first order. Insert slots in storage order,
  without hints. At every prefix including zero, compare n, sequence
  number, size and slot IDs in both traversal directions. All 83,653
  rows matched. The [native model](../tests/intrusive_avl_model.mojo)
  uses pinned stable sort and recomputes heights and parent links.
- F215 uses `equal_range` from the same
  [AVL tree](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/avltree.hpp).
  Build the F214 sequences in reverse slot order. Query each integer
  from −1 through 3. Compare both endpoints (end = −1) and the ordered
  slot sequence between them. All 49,205 rows matched. Native
  comparisons additionally count each descent and check nonidentical
  equivalent strings, move-only keys and invalidation on mutation.
- F216 uses `erase(iterator_to(record))` on all pairs of insertion and
  deletion permutations of five slots. Map each permutation index
  0 through 119 to the permutation by repeatedly removing the slot
  at index mod r among the remaining r slots in increasing order and
  dividing the index by r. Use keys [0,1,2,3,4], then [1,2,1,1,2].
  Compare the two permutation numbers, slot, returned successor
  (end = −1), erased hook membership, size and all remaining slots
  in order. All 144,000 rows matched.

### Intrusive AVL timing procedure

Use the [native driver](../benchmarks/intrusive_avl.mojo) and the
same multiset with signed 64-bit keys and payloads. Construct n
records outside timing. The payload is the slot i. Mode 10p + s
uses p = 0 for ordered unique keys, 1 for shuffled unique keys, 2
for shuffled keys i mod (n/8). Shuffle slots with descending
Fisher–Yates. Start x at 20261230 and at each i from n−1 to 1 use
x ← 1664525x + 1013904223 mod 2³² and j = x mod (i+1).

Time binding empty hooks (s = 0, Kiln only), insertion in this order
(1), querying every integer from −1 through the distinct count (2)
and unlinking slots 0 through n−1 (3) separately. Use the same records
for all stages. Fold returned payloads into a 64-bit checksum starting
at zero with h ← 257h + x. Report that checksum for insertion and
lookup. For erasure fold successor slot + 1, using zero at end.
Check the tree is empty after each cycle. For n = 16, 256, 4096 and
65536 run max(2, floor(4096/n)) cycles per sample. Discard two warmups,
time seven samples per process and repeat three times.

## Boost.Intrusive hash indices

Use [Intrusive](https://github.com/boostorg/intrusive/tree/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive)
at `de5924929620f34073ff21abe1ca0f84ba3bdb54` with the
[same superproject, license and separate builds](#boostgraph-augmentation-and-clustering).
Compare two `unordered_set` instances over separate
[unordered_set_member_hook](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/unordered_set_hook.hpp)
fields in each fixed record. Use safe links, stored hashes, hash
comparison before key comparison, and the default modulo bucket policy.
Supply external bucket arrays in Boost. Kiln owns the bucket heads
and [borrows records](intrusive-hash.md) like Boost.

- F217 uses [unordered_set.hpp](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/unordered_set.hpp).
  For n = 0 through 128, use 1, 3, 7, 31 and 128 buckets per hook.
  Set key i mod 7 and payload i. Keep both sets empty, add five to
  each payload, and compare bucket counts, sizes, keys, payloads, hook
  membership, address stability and destruction counts before and
  after releasing records. All 645 rows matched. Claim conflicts,
  invalid counts and out-of-range hooks are independent native checks.
- F218 uses unique insertion, iterator erasure and clear from
  [hashtable.hpp](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/hashtable.hpp).
  Use 83 slots with key 43i mod 53. Force all hashes to 2⁶⁴−1.
  For each bucket count 1, 13 and 128 restart x = 20261230. At each
  step j = 0 through 4095 advance x ← 1664525x + 1013904223 modulo
  2³². Select slot (x >> 8) mod 83. Every 257th step starting at
  zero clears index A. Otherwise select A if bit 7 is set, B if clear.
  Erase a linked slot by iterator and attempt insertion otherwise.
  Compare bucket count, step, slot, action (clear, erase, insert or
  conflict), both sizes and all 83 membership bit pairs. All 12,288
  rows agreed. Native traces additionally compare with two pinned
  dictionaries and inspect both directions in every chain.
- F219 uses the same table with identity hashing. For bucket counts
  1, 2, 3, 5, 16, 29 and 128, and each n = 0 through 89, insert the
  first n slots of 89 in increasing order with key 37i mod 83.
  Query integers 0 through 116. Compare the bucket and matching
  slot (−1 on a miss), then size and sorted slot IDs of every bucket
  via local iterators. Chain order is implementation-specific. All
  90,270 rows matched. Native tests check prepend order, digest filter
  counts, invalidation and noncopyable query keys independently.
- F220 uses `rehash` from the F218 header with fresh bucket storage.
  For each old count 1 through 19 and new count 1 through 23, give
  index A the old count and B eleven buckets. Use identity hashing
  with 97 slots, key 37i mod 89. In increasing order insert into A
  when i mod 3 is nonzero and B when i mod 5 is nonzero. Resize A
  and query 0 through 100. Compare counts, sizes, buckets and slot
  hits in both tables. All 44,137 rows matched.

### Intrusive hash timing procedure

Use the [driver](../benchmarks/intrusive_hash.mojo) and the F217
hook setup with one active index and `grow=False`. For n = 16, 256, 1024, 4096 and
65536, payload i has key 331i mod n. Mode 10p + s uses p = 0 for
n buckets and p = 1 for n/8 buckets, hashing x to
11400714819323198485x mod 2⁶⁴. Through n = 1024 also use p = 2,
n buckets and a constant all-ones hash. Prepare records and the
initial bucket array before timing. Use the same records throughout.

Time insertion of slots in order (s = 0), lookup of all keys 0
through 2n−1 (1), resizing to 2n + 1 buckets including allocation
and old head release (2), and unlink by slot in order (3). For
lookup fold hits as slot + 1 and misses as zero into a 64-bit h,
starting at zero, h ← 257h + x. Compare against a separately timed
pinned `Dict` with its standard hash. Other checksums are insert
count, new bucket count and number of removals. Check emptiness.
For each process discard two warmup samples and retain seven, each
of max(2, floor(2048/n)) cycles. Use three processes per binary.

## Boost.PropertyMap adapters

Use [PropertyMap](https://github.com/boostorg/property_map/tree/e50f16089854fe0a987f8b10d65c19e69021ff78/include/boost/property_map)
at `e50f16089854fe0a987f8b10d65c19e69021ff78` with the
[same superproject, Boost license and isolated builds](#boostgraph-augmentation-and-clustering).
Compare successive outputs exactly. Native tests cover invalid domains
and ownership independently.

- F221 uses [iterator_property_map](https://github.com/boostorg/property_map/blob/e50f16089854fe0a987f8b10d65c19e69021ff78/include/boost/property_map/property_map.hpp)
  with an array of slots indexed by original edge ID. For n = 1…64
  and r = 0…n−1, slot i stores value 19i−3 for edge (r+n−i) mod n.
  For t = 0…2n−1 read edge t mod n, assign −5t and read again.
  All 178,880 IDs, slots and before/after values matched.
- F222 uses `associative_property_map` from the same header with
  `std::map<std::string,int>`. Guard Boost reads by membership so
  an absent key stays absent. Start empty. For i = 0…8191 read
  "arc" followed by decimal 137i mod 997. Assign 7i if i mod 5
  is nonzero. All 8,192 rows of index, previous value, cardinality
  and current value matched, with −1 for absence. Native tests
  compare `Dict.find` and an independent table under collisions.
- F223 uses [transform_value_property_map](https://github.com/boostorg/property_map/blob/e50f16089854fe0a987f8b10d65c19e69021ff78/include/boost/property_map/transform_value_property_map.hpp).
  Use the F221 layout for n = 1…128 and r = 11. For t = 0…3n−1
  read edge (137t+5) mod n, applying v ↦ 7v−1. All 24,768
  values and cumulative transform call counts matched.
- F224 uses [compose_property_map](https://github.com/boostorg/property_map/blob/e50f16089854fe0a987f8b10d65c19e69021ff78/include/boost/property_map/compose_property_map.hpp).
  For n = 1…256 use the F223 layout with a first map sending i to
  (12i+7) mod n. Pass the maps to Boost in reverse argument order.
  At each F223 query read, assign −t and read again. All 98,688
  before/after values and physical destination values matched.

### Property map timing procedure

Use the [driver](../benchmarks/property_maps.mojo) and the same
Boost maps with signed 64-bit integers. For n = 17, 257, 4096,
65536 and 1048579 initialize edge IDs and first-map keys to i,
storage values to 19i. Pattern p = 0 leaves both orders intact.
For p = 1 shuffle IDs and keys independently by the
[AVL procedure](#intrusive-avl-timing-procedure), seeds 20261230 and
205 respectively. Mode 10p copies storage, allocates and checks the
inverse index, consumes edge 0 and destroys both arrays. Boost
receives an externally checked index with identical work.

Mode 10p+1 reads indices 0…n−1 from the already built first map,
looks up each resulting edge, then transforms v to 7v+3. Fold the
result into h, initially zero, with h ← 257h + x modulo 2⁶⁴.
Compare against pinned List indexing through both tables and the
same arithmetic. Use max(2, floor(k/n)) repetitions, k = 2048 for
construction and 16384 for queries. Discard two warmups, retain
seven samples in each of three processes and compare checksums.

## Boost zip and traversal adapters

Use [Iterator](https://github.com/boostorg/iterator/tree/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator)
at `9340e6ebdf17e487faf990b9d2ec7abd6cbac180` and
[Range](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range)
at `7481e429b023655a6e77799d5f2cf4788145d494` with the
[same superproject, Boost license and separate builds](#boostgraph-augmentation-and-clustering).

- F225 uses [join.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/join.hpp)
  to append the missing fills to each side before pairing with
  [zip_iterator.hpp](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/zip_iterator.hpp).
  No single padded adapter was identified. For n,m = 0…64 take
  left values 19i, right values 5−i and fills −13 and 97 respectively.
  Compare lengths and ordered triples of position and values. All
  185,185 rows matched. Use pinned `zip` on the unpadded prefix and
  on independently extended lists in the native tests.

### Padded zip timing procedure

Use the [driver](../benchmarks/padded_zip.mojo) and the F225 setup.
Take signed 32-bit inputs at offsets 1 and 3 with values 19i and 7i
at physical index i, fills 13 and 97. Use n = 7, 65, 4099, 65539,
1048583. The left/right lengths by mode are (n,n), (n,n−3),
(floor(n/3),n), (0,n), (n,floor(n/3)). In the last case reverse the
left side with [reversed.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/reversed.hpp).

Prebuild inputs and Boost fill vectors before timing. Drain 3a+b
to a fresh list or reserved vector and destroy it each repetition.
Check all native output positions separately. Keep the output and
consume the sum of length, first, middle (floor(n/2)) and last items.
Rotate scalar pair iteration and widths 1,4,8,16,32,64 by one place
per sample. Use max(2, floor(512/n)) repetitions per sample, two
warmups and seven timed samples in each of three processes.

### Three-way and shared traversal

- F226 uses the same `zip_iterator` with three underlying iterators.
  Enumerate all three lengths from 0 through 24. Store 19i, 5−i
  and 2i respectively. Reverse the first input, stop at the minimum
  length and add the product of the first two fields to the third.
  Compare lengths, positions, operands and resulting third-column
  storage. All 105,625 rows matched. Pinned `zip` covers the common
  prefix. Native tests check equal-length rejection and origin rules.
- F227 uses [shared_container_iterator.hpp](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/shared_container_iterator.hpp).
  For n = 0…96 and each prefix length p = 0…n, populate a shared
  vector with 19i+3 and advance a cursor by p. Return that cursor
  out of the creating scope and copy it. Traverse the remainder
  with the copy. Compare position, current and initial values, storage
  identity and the number of items released during and after traversal.
  The C++ vector counts its elements on final release. Mojo counts
  each element destructor separately. All 161,602 rows matched.
  Native tests also track moves, per-ID destruction, illegal writes
  and dangling references.
- F228 uses [indexed.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/indexed.hpp)
  then [transformed.hpp](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/transformed.hpp).
  For n = 0…128 and start labels 0,1,7,103, store 19i. On each
  dereference increment a counter. Throw if the label is divisible
  by seven, otherwise return three times the label plus the value.
  Record the initial state, then position, result (−1 on failure)
  and call count. Advance past failures only after recording them.
  All 33,540 rows matched. Compare pinned `enumerate` on successful
  inputs. Native tests cover retry, move-only inputs and outputs,
  last label Int.max and source invalidation.

## Boost.Regex capture groups

Use [Regex](https://github.com/boostorg/regex/tree/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5)
at `a640597d6e118bf76ca2067b629fa1336f58409a` with the
[same superproject, Boost license and isolated builds](#boostgraph-augmentation-and-clustering).
Use C locale, byte ranges, normal syntax and single-line anchors.
Keep backreferences in the pattern outside the comparison.

- F229 compares [mark_count and subexpression](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/basic_regex.hpp)
  with `save_subexpression_location` enabled. The
  [parser](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/basic_regex_parser.hpp)
  saves zero-based entries ending at the closing parenthesis.
  Add one to the number and stop offset. For depth 0…8 and mask
  0…255, enclose `[()]` and eight fragments together in that many
  parentheses. Fragment i is `(a(b))?` if bit i is set and `\(x\)`
  otherwise. All 29,952 count and span rows matched. Use pinned
  String.count only on patterns with no escaped or bracketed
  parentheses. Native tests check parent IDs independently.
- F230 uses [regex_match.hpp](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/regex_match.hpp)
  and [match_results.hpp](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/match_results.hpp).
  Require a complete match. Use normal ordered alternatives and greedy
  quantifiers within the fixed span. For each of the patterns below
  enumerate lengths 0…7 and all ternary words over a,b,c in
  least-significant-trit-first order. Compare success, whole and
  numbered ranges, using −1,−1 for absent. All 59,040 rows matched.

```text
(a|aa)(a?)    (aa|a)(a)     (a*)(a*)     (a*)(a)
((a)b|a)c     ((a)|(b))+    ((a)?b)*     (a?)(b?)
(a*)(a|b)*    ((a|ba)b?)+   (a|aa)*      ((ab)|(ba))*
((a+)|(b+))+  (a*)(b*)(c?)  (([ab])b?)*  (a?)(b|a)*
((a*)b)?      (^)(.*)($)
```

The [capture policy](regex-captures.md#f230--captured-spans)
differs from POSIX subexpression maximization for ambiguous
partitions. For instance, Boost `match_posix` gives the first
group in `(a|aa)(a?)` both bytes of `aa`. Boost's ordinary mode
can also report a final empty iteration for `(a*)*` on `aaa`.
That nullable loop is checked independently in the native suite.

F231 uses [regex_iterator.hpp](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/regex_iterator.hpp)
with the default grammar, `match_posix | match_single_line`, and
the same byte offsets and absent sentinel as F230. Compare *all*
disjoint hits, including empty ones, on each ternary word through
length six. All 13,116 sequences agreed for these patterns without
conflicting subgroup priorities.

```text
a(b)?(c*)    (a)?(b*)      (a)|(ab)     (^a)|(b$)|(a)
((a)?b)*     ((a)|(b))+    (a*)(b*)(c?) (a?)(b?)
(b$)|(^a)    (b(a?)c)      ((ab)|(ba))* ((a*)b)?
```

For `a(b)?(c*)` the native suite also uses pinned String.find on
the leading literal followed by an independent optional and run
scan. Check every possible starting position.

F232 uses [regex_replace.hpp](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/regex_replace.hpp)
and [regex_format.hpp](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/regex_format.hpp)
on the F231 inputs. Compare each replacement with and without
`format_first_only`. Use `$1`, `$2$1`, `[$&]`, `$2$$$1`,
`$1#$1`, `$0`, `${1}2` and `$1$2$&$$`. The output bytes
agreed on all 209,856 rows. Validate Kiln's offset errors,
overflow handling, literal backslashes and output limit separately.
For plain nonempty literal patterns check pinned String.replace
with the corresponding constant output.

### Regex capture timing procedure

Run [regex_captures.mojo](../benchmarks/regex_captures.mojo) under
the [timing protocol](f-series/verification.md). Use the same
Boost flags as F231, default replacement syntax and byte iterators.
Mode zero constructs `a(b)?(c*)` and reads the count. Reuse a
compiled expression for suffix 1 (all whole spans), 2 (all whole
and group spans) and 3 (replace with `$2$$$1`). Materialize
detached integer pairs before folding them in order at radix 257,
adding one to each offset and using zero for both absent endpoints.
For Boost store a vector of fixed arrays with one or three pairs.
For replacement hash all bytes of the returned buffer.

Use lengths 17, 257, 4,099 and 65,539. Start with `x` bytes and
overlay `abccxax` at each multiple of 7 for modes 1–3, of 4,093
for 11–13, truncating at the end. Leave 21–23 unchanged. Kiln
takes the span at offset one. Each sample covers 256 constructions
or max(2, floor(4096/n)) queries. Code 1 denotes native and −2
Boost. Include allocation, result consumption and destruction.

For the gap scan compare the F231 groups and flags on 12,720 longer
inputs too. For each F231 pattern, length n = 60…324 and k = 0…3
start a 32-bit unsigned state at 205+7n+k. Each byte updates the
state to 1664525 times itself plus 1013904223 modulo 2³². Emit 97
plus the upper 16 bits modulo (3+17k). All ordered spans agreed.

## Boost.JSON document edits

Use [JSON](https://github.com/boostorg/json/tree/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json)
at `053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a` with
[Charconv](https://github.com/boostorg/charconv/tree/cca644c37d2b1d39e347fbea0766d0e328d4a6f5)
at `cca644c37d2b1d39e347fbea0766d0e328d4a6f5` from the
[same Boost checkout, license and isolated build procedure](#boostgraph-augmentation-and-clustering).
Include Charconv `src/to_chars.cpp` once for serializer linkage,
`boost/json/src.hpp` once for the JSON implementation and
`boost/json.hpp`. Compare compact bytes from `serialize.hpp`
and `JSONSerializer`. Restrict shared cases to unique keys, small
integers and strings with common escaping. Copy the original Boost
value before each edit. Pinned Mojo has no matching document editor.
Use List and Dict to model local sequence and membership operations.
Reparse independently assembled expectations and compare preorder IDs,
keys, node kinds, subscript results, unique or ambiguous lookup, scalar
spellings and serialized content. Check unchanged inputs on errors.

F233 uses [value.hpp](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/value.hpp)
and [impl/pointer.ipp](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/impl/pointer.ipp).
Assign through `at_pointer` to require existing nodes. For n = 0…64
use `{"a/b":[…],"tail":[1,2]}` with element i of the first array
equal to `{"x~":[i,false],"tag":-i}` where i starts at zero.
Replace the root, `/a~1b`, each `/a~1b/i` and each
`/a~1b/i/x~0/0` with −5, null, `[]` and `{"a":[false,7]}`.
All 17,160 trees matched.

F234 uses [object.hpp](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/object.hpp)
and `impl/object.ipp`. For length 0…5 enumerate keys over
`a/~01` in least-significant-digit-first order with zero-based
rank k within length. Use `{"a/b":[{"head":[0],"other":null}],"z":3}`.
Resolve `/a~1b/0`, emplace the literal name with value `[k,false]`,
then attempt the same key again. Pass the escaped name as Kiln's
final pointer token. Compare both success flags and the resulting
serialization. All 3,906 rows matched.

F235 uses [array.hpp](https://github.com/boostorg/json/blob/053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a/include/boost/json/array.hpp)
and `impl/array.ipp`. For each F233 input insert each of the four
values at every boundary of `/a~1b`, then repeat append using a final
dash. Give Boost the corresponding iterator, including end for both
appends. All 8,840 serialized trees matched. Native checks compare
pinned List.insert and exercise failed index validation, offsets and
self-insertion separately.

F236 uses the same object and array headers. For each F233 input
remove each root member, then separately each array element in
`/a~1b` and each of that element's two keys. Use `stable_erase`
for Boost objects to keep the surviving key order. All 6,370
serialized trees matched. Compare pinned List.pop at each index,
check inverse edits, missing names and deep removal natively.

### JSON edit timing procedure

Run [json_edits.mojo](../benchmarks/json_edits.mojo) under the
[measurement protocol](f-series/verification.md) with n = 1, 17,
257 and 4099. The source is `{"rows":[…],"tail":true}` with
element i equal to `{"x":i}`. Use `{"x":-1}` as the new value and
j = floor(n/2). Measure complete parse (0), deep copy (1), replace
`/rows/j/x` (2), add `/rows/j/y` (3), insert before `/rows/j`
(4) and erase `/rows/j` (5). Use max(2, floor(512/n)) repetitions.
Prebuild input, paths and parsed values outside the loop.

Produce an independent owned result each time. Boost starts a modifying
operation with a deep copy, resolves the parent and uses the known
terminal key or index for insertion or removal. Kiln validates the
entire pointer and rebuilds preorder indices. This comparison includes
those different lookup costs and numeric representations. Consume
the row count. Except for erase also fold the child counts of row j
and field x at radix 257. Include destruction. Compare complete trees
separately as above.

## Boost.URL component edits

Use [URL](https://github.com/boostorg/url/tree/7129f9c84d21c98bd158a0a08fac357e7f41876c)
at `7129f9c84d21c98bd158a0a08fac357e7f41876c` from the
[same Boost checkout, license and isolated build procedure](#boostgraph-augmentation-and-clustering).
Compile the 19 translation units under `src/` recursively as in
[CMakeLists.txt](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/CMakeLists.txt)
with `BOOST_URL_SOURCE`, `BOOST_URL_NO_LIB=1` and
`BOOST_URL_STATIC_LINK=1`. Archive and link with the last two
definitions on each consumer. See [url.hpp](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/include/boost/url/url.hpp),
[url_base.hpp](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/include/boost/url/url_base.hpp)
and [impl/url_base.hpp](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/include/boost/url/impl/url_base.hpp).
Use `url::buffer()` to compare exact bytes. Pinned Mojo supplies
string search, replacement and concatenation. Reparse edited outputs
as URIView and independently check raw byte ranges and delimiters.

For F237 try `set_scheme`, then `remove_scheme` even after a failure.
Generate all names of length zero through four over `zB0+-.:_`.
For each input below compare the success bit and both buffers. All
46,810 rows agreed.

```text
""    ?    #    //    //h:080/p?q#f    h://u:p@EX%41mple:/%2f?x&#
urn:x:y:z/w:x%3A    p?a:b#c    a:/b:c    http://[::1]:/a:b?#
```

The first input is empty. A separate spelling probe found that
Boost removes the initial `./` when setting a scheme on `./ab` or
`./first:colon`, retaining it on `./a`. Kiln retains the original
dot segment in all three cases.

F238–F240 use the F237 bases plus `?#`, `//old//d///e?&=#x`,
`//old///`, `./p:q` and `../x`. Test each edit from a fresh base.
F238 calls `set_encoded_authority`, then `remove_authority` after
recording success and the first buffer. Compare the second buffer
too. Use the Cartesian product below, with `""` denoting empty.
Add ten invalid cases. All 3,750 rows matched.

```text
""    @    u@    u:p@    %40%2F:a%3A@    a%25b@
""    Example    %2f    127.0.0.1    [::1]    [2001:db8::2]    [vF.a:b]    x%3Fy%23z
""    :    :0    :080    :999999999999999999999

a@@b    a:8!    %g0    u:%@h    u@[::z]    [:]    ab/    a?z    a#q    "a b"
```

F239 calls `set_encoded_path`, then `remove_scheme`. For each base
enumerate zero through three tokens over `a`, `:`, `/`, `%2f`,
`.`, `%3A`, `+`. Compare both buffers and acceptance, including
the empty sequence. All 6,000 rows matched. Compare `set_path`
on each single raw byte 0…255 with explicit length. All 3,840
buffers matched. Native checks also use pinned String.split and
String.replace on the first segment. Test rejection of illegal raw
delimiters independently. Boost's encoded setter may re-encode
them where Kiln requires a valid encoded path.

F240 uses the F239 procedure with `set_encoded_query`, then
`remove_query`, and tokens `a`, `&`, `=`, `?`, `/`, `+`, `%23`.
All 6,000 encoded cases matched. For `set_query`, 3,810 of the
3,840 raw single-byte cases gave identical buffers. Boost leaves
brackets literal while Kiln uses `%5B` and `%5D` on all 15 bases
to satisfy URIView. Compare `encoded_query().decode()` (no
plus-to-space conversion) with `percent_decode` of the reparsed
Kiln query. All 3,840 decoded bytes agreed. Native checks distinguish
absent and explicitly empty query and preserve fragment boundaries.

### URI editor timing procedure

Run the [editor driver](../benchmarks/uri_editor.mojo) under the
[timing protocol](f-series/verification.md) at widths 1, 4, 8, 16,
32 and 64. Use n = 7, 65, 257, 4099 and 65539 ASCII `a` bytes.
For modes 10–13 overwrite with `%2f` at each multiple of 61 where
three bytes fit. The input is deterministic. Use max(2, floor(4096/n))
repetitions per sample. All calls include validation of their arguments.

- Mode ending 0 parses `https://h/<data>?<data>` into an owned editor.
- Modes ending 1 and 2 repeat `set_encoded_path` or `set_encoded_query`
  with the data, on separate existing `https://h` editors. Perform
  one initial edit to steady the storage and check exact bytes. Keep
  each editor and consume its encoded length.
- Mode ending 3 creates an empty editor, sets scheme, authority,
  encoded path and encoded query, and takes a detached string.
  Consume its length plus first, middle and last byte and include
  destruction. Boost copies `url::buffer()` into a std::string.

Link Boost statically as above. Exclude its separate library build
from the driver compile time and include linked code in text sizes.

## Boost.Iostreams line filters

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [iostreams](https://github.com/boostorg/iostreams/tree/dacdb3db57e9f372ad575f02a45b5efb439d8889)
revision `dacdb3db57e9f372ad575f02a45b5efb439d8889`, Boost Software
License 1.0. Use `include/boost/iostreams/filter/line.hpp` and
`device/back_inserter.hpp` under that include prefix with the
[comparison procedure](f-series/verification.md). Use writes to
an unrestricted std::string sink followed by close for output.

For F241 enumerate all byte sequences of length 0 through 6 over
LF, CR, 0 and 255. Split into two writes at every boundary including
both ends. Derive a line_filter, record each do_filter length and
payload, return it unchanged and compare callback traces with
`LineSplitter[4]` feed, advance and finish. All 36,409 cases matched.
Compare payloads because Boost write appends LF even to a nonempty
unterminated tail. The native suite also checks LF-only valid text
against the pinned `splitlines` and absolute offsets against an
independent scalar model.

For F242 set suppress_newlines and keep only odd calls (numbered
from one) whose payload does not start with CR. Empty payloads pass
on odd calls. Record each selected length and bytes, return it with
an explicit LF, or return an empty string on rejection. Compare
against `LineSelector` with that stateful policy on the same inputs.
All 36,409 traces matched. Verify exact call counts even when no
line passes with an independent list of input offsets in Mojo.

For F243 return a reversed copy of the payload followed by the
original. Repeat F241 with suppress_newlines both false and true.
Compare the full resulting string with `LineWriter` in terminate
and suppress modes respectively, drained one byte at a time.
All 72,818 byte sequences matched. Boost writes always get full
capacity. The native suite separately checks preserve mode, compares
reversal with List.reverse and exercises blocked stage attempts.

For F244 reject payloads starting with CR. Number accepted lines
from one. If the payload starts with NUL emit an empty payload,
otherwise emit the ordinal as a byte and two copies of the input
payload. Use Boost with automatic LF disabled. Append LF explicitly
for every accepted line in terminate mode, including those rewritten
to empty, and omit it in suppress mode. Compare the F241 inputs with
the complete Kiln pipeline at width four, with a one-byte sink and
an initial zero-capacity finish. All 72,818 results matched. Native
checks also compare preserve mode and exact policy call order across
every short input split and output capacities zero, one, two and seven.

Also compare `CopyLine` preserving the original endings with
Boost returning each accepted line followed by LF. Retain the same
rejection rule, append one LF to each input before enumerating
every cut and allow output space for the full input. Check complete
input consumption and an empty final flush. All 41,870 results agreed.

### Line filter timing procedure

Run the [native driver](../benchmarks/line_filters.mojo) under the
[timing protocol](f-series/verification.md) at widths 1, 4, 8, 16,
32 and 64. Use n = 7, 65, 257, 4099, 65539 and 1048583 bytes filled
with ASCII a. Divide into records of 13 bytes for modes 0–2 and
4093 bytes for 10–12. Start every third record with # beginning
with the second, then end each with LF even on the last short
record. No randomness. Repeat max(2, floor(8192/n)) times per sample.

- Modes ending 0 construct and finish a splitter. Consume the sum
  of length plus one plus first byte (zero if empty) per payload.
  Boost accumulates inside do_filter and returns an empty string
  with automatic LF off. Also measure pinned splitlines materializing
  the list of lines, a different storage contract.
- Modes ending 1 construct, feed once, finish and destroy a filter.
  Keep all lines except those starting with #. Copy the kept payload
  and LF. Boost returns those bytes explicitly, with automatic LF off.
- Modes ending 2 reuse that filter and its buffers between samples,
  offering chunks of at most 127 bytes. Every input ends at a line
  boundary. Exclude setup and final destruction.

Both filter modes reuse an n-byte destination (Boost back inserter
on a cleared, reserved string). Validate full results before timing,
retain the output and consume length plus first, middle and last byte,
zero for empty.

## Boost owning circular buffers

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and the [same comparison procedure](f-series/verification.md).
Both modules use Boost Software License 1.0.

- [PtrContainer](https://github.com/boostorg/ptr_container/tree/43d147a4bd1c05a0e669698e2f6137e94eccfe32)
  at `43d147a4bd1c05a0e669698e2f6137e94eccfe32`, in
  `include/boost/ptr_container/` see `ptr_circular_buffer.hpp`,
  `ptr_sequence_adapter.hpp` and `detail/reversible_ptr_container.hpp`.
- [CircularBuffer](https://github.com/boostorg/circular_buffer/tree/6b36a49b8dd625c77501e71f20bc1bc1189a917d)
  at `6b36a49b8dd625c77501e71f20bc1bc1189a917d`, see
  `include/boost/circular_buffer/base.hpp`.

For F245 run the operation stream in
[test_pointer_ring](../tests/test_pointer_ring.mojo) on
`boost::ptr_circular_buffer<int>` for each positive capacity. Use a
fresh int for every push. Record the opposite element before full
insertion (Boost releases it), the removed value on pop, or −1 on
other operations. Skip empty pops. Compare that number and the
complete logical order after each step. All 21,000 rows matched.
Boost requires positive capacity for insertion. Native tests cover
zero capacity independently, compare the pinned Deque for positive
bounds and use OwnedPointer addresses and destruction counters.

For F246 enumerate source and destination capacities 0 through
7 independently, every initial length, both directions and each
count from zero to the source length. Push consecutive integers
starting at zero to the front of source, then destination. Before
each insertion into a full destination pop the opposite end into
a ptr_vector. Use ptr_circular_buffer.transfer at end from source
begin for right insertion, or pop_back and push_front for left
insertion. At zero capacity pop directly into the result. Compare
the source, destination and returned vector in logical order.
All 8,640 rows agreed. Native checks compare address identity,
move counts and destruction after validation failures and transfers.

For F247 compare both Boost ring types, value and pointer, for
capacities 1 to 16, every positive length n through capacity and
every head offset below capacity. Advance an empty ring by repeated
push_back and pop_front, then fill with the integers 0 through n−1.
Apply shifts 0, 1, −1, 2, −3, n, −n, n+2, −n−2, INT64_MIN,
INT64_MAX, INT64_MIN+1 and 19 in sequence. Convert each signed
shift k to `rotate(begin() + (n - (k % n)) % n)` in C++. All
19,448 pairs of logical orders matched. Empty rotation, signed
extremes, exact nontrivial move counts and destructor counts are
also checked natively. Use the pinned Deque only for nonempty
inputs with shifts reduced to at most one turn before rotating.

For F248 take every capacity c from 0 through 25, each length
0 through c and all head offsets below c (one case for c = 0).
Advance with push and pop as in F247. Fill from one in increasing
order. Call clone, check for distinct element addresses, change
each source value to −1 and compare all cloned values. All 5,851
rows matched. Check capacities separately. Boost clone constructs
from the live range and reserves exactly its length. Kiln retains
source capacity. Native failure injection checks cleanup at each
position and a custom factory for immovable objects.

### Pointer ring timing procedure

Run the [native driver](../benchmarks/pointer_ring.mojo) under the
[timing protocol](f-series/verification.md). Use 7, 65, 257, 4099
and 65539 separately owned signed 64-bit integers starting at zero
in ascending order. No randomness. Use separate prefilled rings
of capacity n unless stated otherwise. Retain the ring at each
transition. Repeat max(2, floor(4096/n)) times per sample unless
specified below.

- Mode 0 builds and drops a complete ring including payloads.
  Mode 3 clones and drops a separate full ring. Both consume
  the final element.
- Modes 1 and 2 rotate right by floor(n/3) elements and consume
  the first. Use 65536 repetitions on full rings and
  max(16, floor(131072/n)) at capacity n+3. Keep the rotation
  state across repetitions. Compare the latter with pinned
  Deque of unique owners, initialized with at least n+3 slots.
- Mode 4 moves the entire ring to an empty one of equal capacity
  and back, 65536 times. Use swap in Boost. Mode 6 moves only
  the first floor(n/2) owners and restores them on the left.
  Use pop_front and push_back in Boost, then pop_back and
  push_front. Consume the last element of each destination.
- Mode 5 allocates one extra owner of value n. Append it to a
  full ring and feed the displaced owner into the next insertion.
  After n+1 insertions the original order is restored. Consume
  the extra value and the final resident before releasing the
  extra allocation. In Boost pop the old front before each push
  to retain that owner.

## Boost.Unordered hash batches

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [Unordered module](https://github.com/boostorg/unordered/tree/636164f1357cf217374313820a457c31b50fcfc7)
at `636164f1357cf217374313820a457c31b50fcfc7`, Boost Software
License 1.0. See `include/boost/unordered/unordered_flat_map.hpp`
and `detail/foa/table.hpp` in the same include tree. Follow the
[measurement and build protocol](f-series/verification.md).
Use int keys and values for differential checks. Compare logical
contents sorted by key. Iteration order, load policy and probe
layout are implementation details.

For F249 use range insert into a persistent unordered_flat_map.
For each of 225 batches b from zero generate the
[fixture rows](../tests/hash_batch_model.mojo) and omit the first
min(b mod 4, length). Insert twice in sequence. After each insertion
compare size delta and every key/value pair. Then erase keys below
113 starting at b mod 9 with step nine. Use both hash functions
from the fixture at Kiln widths 1, 8, 16, 32 and 64. All 4,500
rows matched. Native tests compare Dict.setdefault and measure zero
payload copies for duplicate insertions.

For F250 repeat the entire F249 sequence in two fresh tables per
configuration. In the first call insert_or_assign on each input
pair. In the second use the iterator and insertion flag from insert
and on duplicates set the value to `(19*old + incoming) % 100003`.
All 9,000 states matched. Native checks compare last-value assignment
against Dict.update and cross-check duplicate callbacks against a
separate indexed array and a full trace of arguments.

For F251 compare merge over all 25 source and destination pairs of
widths 1, 8, 16, 32, 64. Use the constant hash in source (reserve
1,025) and the multiplicative hash in target. Per pair run 128
batches using the insertion, pre-merge source erases and post-merge
target erases in [test_hash_merge](../tests/test_hash_merge.mojo).
Use insert_or_assign to populate, then merge and compare size delta
and every pair on both sides, ordered by key. All 3,200 states
matched. Native checks repeat merge, reverse the direction, count
copies and check alias rejection.

For F252 reserve 1,025 rows, using both F249 hashes and all five
widths. Insert or assign the full batch for b = 0 through 127,
then erase as in F249. Compare read counts for every page and the
sorted union of those pages with entire Boost iterator traversals
broken into pages of 1, 3, 7, 32 or 128 rows. All 6,400 states
matched. Native checks also require the same order as entries(),
no duplicate keys, independent progress, preserved spare slots
and rejection of simultaneous table mutation.

### Hash batch timing procedure

Use [hash_batches.mojo](../benchmarks/hash_batches.mojo) and a
Boost unordered_flat_map of signed 64-bit keys and values.
Populate n pairs (i, 3i+1) starting from zero, n in 7, 65, 257,
1,027, 4,099 and 65,539. For modes 0–4 use the driver's exact
64-bit mix with seed 20261230 and declare is_avalanching in Boost
to skip extra mixing. Repeat through 1,027 with a constant all-ones
digest (modes 10–14). Kiln widths are 1, 8, 16, 32, 64. Use Dict
with its own hasher for the ordinary modes except merge.

- Mode 0 includes creating, inserting into and dropping a fresh map.
  Mode 1 repeats range insertion on an existing full key set. Use
  Boost range insert and Dict.setdefault for both. Mode 2 repeats
  the assignments on that same set with insert_or_assign or Dict
  subscripting. Consume the length plus the value at key floor(n/2).
- Mode 3 merges a full copy into an empty reserved target and back.
  Consume the sum of the two transferred counts. No allocation or
  capacity equivalence is assumed between implementations.
- Mode 4 fills an existing 31-row buffer until exhaustion using
  the cursor, a Boost iterator or Dict.items(). Sum the keys and
  values in every filled prefix. The required result is n(2n−1).

Use the [shared procedure](f-series/verification.md) with
max(2, floor(4096/n)) repetitions per sample, two warmups and seven
recorded samples per process. For allocation probes use n through
257, one sample, no warmup and one then two repetitions.

## Boost.ICL continuous interval bounds

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [ICL module](https://github.com/boostorg/icl/tree/7de3f55655984e22f843238f7bd795fea3a5e08d)
at `7de3f55655984e22f843238f7bd795fea3a5e08d`, Boost Software
License 1.0. In `include/boost/icl/` see `continuous_interval.hpp`,
`interval_bounds.hpp`, `concept/interval_bounds.hpp` and
`concept/interval.hpp`. Follow the [shared procedure](f-series/verification.md).
Use continuous_interval<double> and even integer coordinates exactly
representable as doubles. Test every ordered pair of coordinates
(2a, 2b), including reversed endpoints, with open, right-open,
left-open and closed bounds. Kiln uses Int coordinates and the same
continuous interpretation.

For F253 let a and b each range from −32 to 32. Compare the stored
coordinates, left and right inclusion flags, is_empty and whether
a nonempty interval has equal endpoints. All 16,900 rows matched.
The native [model](../tests/continuous_interval_model.mojo) instead
encodes every point and every intervening gap as distinct bits.
A single set gap bit stands for infinitely many points. Compare
ordered right-open cases against the pinned standard Interval.

For F254 take a, b from −4 to 4, yielding 324 intervals. For
each compare the 19-bit mask of point containment from −9 to 9
and, for every other interval, subinterval containment using
Boost contains. All 104,976 rows agreed. Compare the pinned
Interval on ordered half-open inputs, with nonempty subintervals
because its containment test compares endpoints even when empty.
Native tests include scalar and SIMD tails at every length
through two full vectors plus four, six dtypes, offset spans,
a bounded copy, signed zero, infinities and NaN query points.

For F255 use all ordered pairs of F254 intervals. Compare
intersects, emptiness of operator& and, when nonempty, both
coordinates and both inclusion flags. Normalize empty results
because Boost can return its default empty interval on empty
input. All 104,976 rows matched. Compare the native bit model,
the pinned Interval on overlapping half-open inputs, move-only
overlap and copies of exactly two coordinates.

For F256 use the same pairs. In a fresh Boost `interval_set<double>`
from `include/boost/icl/interval_set.hpp` insert the first interval
and subtract the second. Compare iterative_size and all ordered
pieces including their bounds. All 104,976 rows agreed. The native
model counts runs in the bit difference, checks order and
disjointness, verifies the exact union and counts endpoint copies.

### Continuous interval timing procedure

Run [continuous_intervals.mojo](../benchmarks/continuous_intervals.mojo)
under the [shared procedure](f-series/verification.md) with
max(2, floor(16384/n)) repetitions per sample, n = 7, 65, 257,
4,099, 65,539 and 1,048,583. Use Float64 and Boost continuous
double intervals, no random input. Number policies from zero in
the order open, right-open, left-open and closed.

- Modes 0–3 count matches for that policy between 31 and 83 in
  a span offset by one element. At index i from 1 to n use
  (37i+11) mod 113. Use widths 1, 2, 4, 8, 16 and Boost contains.
  Also measure pinned Interval at mode 1.
- For modes 4–7 stop at 65,539. For each i from zero through n−1
  use left input with low (17i+3) mod 97, extent (13i+19) mod 49,
  policy i mod 4. For the other use low (11i+23) mod 97, extent
  7i mod 43 and policy floor(i/4) mod 4. Consume zero on empty,
  otherwise 1 + 8 low + 2048 high + policy number.
- Mode 4 builds and drops the first list, consuming length and
  middle digest. With prebuilt inputs mode 5 sums overlap flags,
  mode 6 sums intersection digests and mode 7 sums both remaining
  piece digests. In Boost use intersects, operator& and, only on
  overlap, right_subtract and left_subtract. This measures the
  interval primitives without allocating a tree for subtraction.

For allocation probes keep sizes through 257, one sample without
warmup and force one and then two repetitions for each operation.

## Boost.Heap transferable handles

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [Heap module](https://github.com/boostorg/heap/tree/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1)
at `a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1`, Boost Software
License 1.0. See `include/boost/heap/pairing_heap.hpp` and
`include/boost/heap/detail/heap_node.hpp`. Follow the
[shared procedure](f-series/verification.md). Use a min pairing
heap of (priority, id) integer pairs with std::greater in Boost and
lexicographic less in Kiln. Save the handle returned by each push.
Use only live handles with their current owner on the Boost side.
Stale and foreign rejection have no corresponding Boost contract.

For F257 maintain queues A and B. For t = 0 through 512 push
(11t mod 17) entries into B, with increasing IDs i from zero and
priority 31i mod 23. When t is a multiple of three merge A into B
and swap the queues. Otherwise merge B into A. Check each handle
against its original ID in Boost and its new owner in Kiln. Drain
A at the end. Compare size and, if nonempty, both top fields
after each push, for both queues after each merge, and after
each pop. All 9,218 rows matched. Compare the pinned BinaryHeap
separately on max priorities without handles. Native checks exercise
ties, moves, release of deep and wide trees, owner reuse and
compile-time rejection of self-meld and invalid borrows.

For F258 use the [pairing model](../tests/pairing_model.mojo) to
distribute 257 rows between A and B. Merge B into A. Replay the
4,096 edits in [test_pairing_update](../tests/test_pairing_update.mojo)
including edits of the top and the swap following each reverse meld.
Use Boost update(handle, pair). Compare the previous pair read
through the handle, then size and top after each update. Drain as
for F257. All 4,353 rows agreed. The native scan visits every active
ID after every operation. Additional checks count move-only drops
on equal-priority, foreign and expired replacements.

For F259 run [test_pairing_erase](../tests/test_pairing_erase.mojo)
for seeds 0 through 15 with 257 entries as in F258. Track removed
IDs separately. Follow the same target selection, top changes and
reverse melds. Read the selected pair, call erase and compare that
pair, size and the new top when present. Skip all intentional
invalid calls in Boost. All 4,112 rows matched. Native checks also
compare the active model after every erase and remove 257 move-only
values by original handle with just two distinct priorities.

For F260 use 257 cycles s from zero. Insert (13s mod 65) rows in
B with local ID i, priority (17i+s) mod 13. Merge B into empty A
and push (s,−1) in B. For each original handle in order compare the
projected priority and ID in A and the new priority in B against
the corresponding Boost dereferences. Clear A, compare both sizes
and any top pairs, then clear B. All 7,157 rows matched. On the
native side also require expiration after clear. Only native tests
use expired keys, check typed errors and observe whether a rejected
projection ran.

### Pairing handle timing procedure

Run [pairing_handles.mojo](../benchmarks/pairing_handles.mojo)
under the [shared procedure](f-series/verification.md) with max
priority and signed 64-bit entries. Use n = 7, 65, 257, 4,099 and
65,539, priorities (17i+3) mod 97 from i = 0. No randomness.
Use max(1, floor(4096/n)) repetitions except where specified.

- Modes 0 and 6 start fresh. Push all n values in order. In mode
  0 consume size plus top then drop. In mode 6 drain the heap
  and sum all values. Also compare the pinned BinaryHeap here.
- For other modes push even indices in A and odd indices in B.
  Save handles in insertion order. Merge B into A before timing.
  In mode 1 merge all entries into B and back 4,096 times per
  sample, summing the top after each direction.
- Repeat modes 2, 4 and 5 each 1,024 times per sample. In mode 2
  push 1,000 into B, merge B into A, then pop and consume the top
  in A. Mode 4 updates the last saved handle to 1,000 and back,
  consuming both old values. Run mode 5 after all other samples
  since it erases the last entry and pushes its value again.
  Retain the new handle and consume the erased value plus the top.
- Mode 3 reads all original handles and sums values. Use Boost
  dereference on known live handles. Only Kiln checks for stale
  or foreign nodes. No invalid dereference is timed.

For allocation checks keep sizes through 257, one sample, no warmup,
all modes and force one then two repetitions for each.

## Boost.MultiIndex composite lookups and edits

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [MultiIndex module](https://github.com/boostorg/multi_index/tree/ba30d1e16e3623c4f17c6b4f089cadb68901fa35)
at `ba30d1e16e3623c4f17c6b4f089cadb68901fa35`, Boost Software
License 1.0. In `include/boost/` see `multi_index_container.hpp`,
`multi_index/{composite_key,hashed_index,member,ordered_index}.hpp`
and `multi_index/detail/ord_index_impl.hpp`. Follow the
[shared procedure](f-series/verification.md).

Use [these rows](../tests/index_edit_model.mojo) and a Boost
multi_index_container with hashed_unique composite_key on
(id mod 5, floor(id/5)) and ordered_unique composite_key on
(group, day, room, ticket). Initialize the ticket at zero and
advance it only after successful insertion. Preserve it across
changes. This makes the ordering on ties explicit in Boost.
All fields are small integers.

For F261 replay the 540 edits in
[test_index_composite](../tests/test_index_composite.mojo).
After each compare size and every (id, stamp) in order, then
the ordered IDs in every equal_range for group −1 to 5,
day 0 to 2, room 0 to 1. Omit the final ticket in Boost probes.
All 23,220 rows matched. Use pinned Dict and sorted tuples in
the native model, with both ordinary and forced-collision hashes.

For F262 repeat those edits, this time comparing all ordered
IDs in each one-field prefix (group −1 through 5) and two-field
prefix (group as before, day −1 through 3). Query Boost with
shorter tuples via equal_range. All 22,680 results matched.
Check the empty prefix and full tuple separately in native tests.

For F263 insert IDs 0 through 78 with stamps and tickets equal
to ID. Follow [test_index_modify](../tests/test_index_modify.mojo)
for 1,024 attempts. In Boost copy a found row to a local candidate
and preserve its ticket. Discard aborted candidates before calling
replace. Compare status (−1 on abort, 0 on miss or conflict, 1
on success), size and all ordered (id, stamp) pairs. All 1,024
results matched. Native checks count copies, test independent
List fields and compare both views against the rebuilt model.

For F264 use the same starting state and edits with no aborts,
via [test_index_rollback](../tests/test_index_rollback.mojo).
Use modify(iterator, change, undo) on hits in Boost. Each undo
assigns the original row, including its ticket. All 1,024 results
matched, including status and both callback counts, size and
ordered (id, stamp) pairs. Test throwing changes and broken undo
separately. Boost can erase the row on a throwing change. Kiln
first invokes the supplied nonthrowing undo even in that case.

### Index edit timing procedure

Run [index_edits.mojo](../benchmarks/index_edits.mojo) under the
[shared procedure](f-series/verification.md) for n = 7, 65, 257,
4,099 and 65,539. For each i from 0 to n−1 insert (i, i) as
(id, stamp) and assign ticket i. Use signed 64-bit fields and
the same keys as F261, computed on demand from id and stamp t
(group = 3t mod 5, day = floor(t/5) mod 3, room = floor(t/15)
mod 2). For Boost use const_mem_fun in
`include/boost/multi_index/mem_fun.hpp` and an explicit ticket.
Use each container's default hash, tree and allocation policy.

- Mode 0 builds, consumes size and drops a fresh store, repeating
  max(1, floor(4096/n)) times.
- Modes 1–3 use an existing store. Sum id + 1 in ordered groups
  matching a prefix of one, two or three zero fields. Omit the
  ticket in Boost. Repeat max(8, floor(32768/n)) times.
- For modes 4–6 repeat 1,024 times. Use a candidate copy with
  replace (kind 1) and a live modification with undo (kind 2).
  Negate kind in Boost. Mode 4 changes (0,0) to (n,31) and
  back. Mode 5 attempts to change (0,0) to the conflicting
  (1,31). Mode 6 changes stamp 0 to 30 and back, preserving
  both projections. Read the resulting stamp by primary key
  after each attempt. Consume stamps and success bits, inverting
  the bit in mode 5. Expect 33, 1 and 32 per repetition.
- For allocation counts keep sizes through 257, one sample and
  no warmup. Force one then two repetitions for each mode.

## Boost.Graph Graphviz output

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd)
at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd`, Boost Software
License 1.0. See `include/boost/graph/{graphviz,adjacency_list}.hpp`
for write_graphviz, escape_dot_string, label_writer and attribute
output. Use the [shared procedure](f-series/verification.md).
Use adjacency_list with vecS for both the out-edge and vertex
containers. For directed output use directedS, the default vertex
index map, graph name G and Unix line endings.

For F265 write graphs with n = 0 through 260 and 100,001 and no
edges. Surround the Kiln node block with the Boost header and
footer. The 262 graphs matched byte for byte, including 133,931
node statements. Native tests check prefix preservation, negative
sizes, a separate byte count across every decimal width present
and pinned String formatting.

For F266 follow [test_graphviz_edges](../tests/test_graphviz_edges.mojo).
Use the same permuted insertion order and multiplicities for all
512 three-vertex directed masks. For the 1,024 five-vertex simple
graphs, use undirectedS and insert the single representative with
the lower ID first, in increasing endpoint order, as emitted by
the native simple graph after collapsing reversed duplicates.
All 1,536 documents (18,176 lines) matched exactly.

For F267 compare an empty label and ! followed by five symbols
from A, space, double quote, 東京, 🙂, < and ] (least significant
base-seven digit first, in that order). All 16,808 results matched
escape_dot_string. The prefix forces quoted output. Boost sometimes
leaves bare words and numbers unquoted and preserves existing
backslash sequences. Kiln always quotes a label, escapes literal
backslashes and translates LF for display. See the format rules
linked in [Graphviz output](graphviz.md#f267--literal-labels).
Exercise those differences and rejected controls with the native
byte model and compare the common subset with the quoted path writer.

For F268 reuse the F266 directed masks. Give the graph a label
of Case, a space and the decimal mask. Add label node #0 and
tooltip checked followed by colon, space and double-quoted zero
to vertex zero. Give vertex two color warm tone. Give each
edge except IDs congruent to 1 modulo 3 a label of arc, space,
#, decimal ID, colon, space and the endpoints separated by →.
Use Boost write_attributes on ordered pairs inside brackets.
All 512 documents (6,400 lines) agreed. Native tests also cover
invalid fields, repeated keys and stopping on callback errors.

### Graphviz timing procedure

Run [graphviz.mojo](../benchmarks/graphviz.mojo) under the
[shared procedure](f-series/verification.md) with n = 7, 65,
257, 4,099 and 65,539. Consume byte length plus 257 times the
middle byte (index floor(length/2)), 17 times the first byte
and three times the last byte.

- Modes 0 and 1 use a fixed directed graph built before timing
  with vertices 0 through n−1. For i in order append edges to
  (17i+3) mod n and (i+1) mod n. Use the resulting native CSR
  and Boost vecS adjacency list. Serialize into a fresh String
  or ostringstream per repetition. Move out the C++ string.
  Mode 0 writes the plain document. Mode 1 labels each vertex
  with Station, a space and its decimal index, each edge with
  cost 1. Use escape_dot_string in the Boost callbacks. Repeat
  max(1, floor(512/n)) times.
- Modes 2–4 quote a borrowed n-byte label at offset one starting
  with ! followed by x. For mode 3 replace every 257th byte
  starting at index one with a double quote. Use every eighth
  byte from that index for mode 4. Compare widths 1, 8, 16, 32
  and 64 with Boost escape_dot_string on a string_view. Repeat
  max(1, floor(32768/n)) times. Compare full label output with
  the scalar spelling before timing.
- For allocation counts keep sizes through 257, one sample and
  no warmup. Force one then two repetitions per case.

## Boost.Graph GraphML output

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its modules [Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd)
at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd` and
[PropertyMap](https://github.com/boostorg/property_map/tree/e50f16089854fe0a987f8b10d65c19e69021ff78)
at `e50f16089854fe0a987f8b10d65c19e69021ff78`, Boost Software
License 1.0. See `include/boost/graph/{adjacency_list,graphml}.hpp`
and `include/boost/property_map/dynamic_property_map.hpp`.
Use the [shared procedure](f-series/verification.md), vecS for
both containers, directedS unless specified, vertex_index and
ordered_vertices=true. Use dynamic_properties in lexicographic
name order to match registration order. Boost writes some name
bytes directly. Restrict its inputs to simple names and test
XML escaping of names in the native suite.

For F269 generate an empty graph for each key count from zero
through 65. For declaration i use k followed by decimal 100+i,
cycling through graph bool, node int, edge long long, node float,
edge double and node std::string. Bind associative property maps
with the matching descriptor types. Compare the key block alone.
All 2,145 declarations and 66 counts matched. Native tests also
check invalid XML characters, whitespace references, unescaped
Unicode, duplicate fields and a schema move.

For F270 use 513 vertices with keys a through f (node bool,
int, long long, float, double, string). For vertex i, use oddness,
31i−700, 12345678901i, 3.125 or −1.5 for even or odd, and −0.75
or 0.25 respectively. Cycle the strings empty, one space, four
spaces, ampersand, `<x>`, single then double quote, 東京🙂 and a
lowercase a between two spaces. Compare the node block of
write_graphml. All 4,104 lines matched. Check numeric boundaries,
duplicate and omitted fields, CR escaping and schema isolation
separately in [native tests](../tests/test_graphml_nodes.mojo).

For F271 use a directed graph on 32 vertices. Insert each ordered
pair twice, grouped by source then target. Associate a node string
key label and an edge long long key value. Set value to i−57 for
zero-based edge ID i. Compare the entire edge block including both
references to n-prefixed nodes. All 2,048 records matched (6,144
lines). Native tests additionally vary the order, write Int.max
as an ID and require an unchanged writer on invalid input.

For F272 write the same 512 directed and 1,024 undirected graphs
as [F266](#boostgraph-graphviz-output). In the directed cases use
graph string a = A & B, node long b = 11v and edge string c with
decimal endpoints separated by →. Use no properties in undirected
graphs. All 1,536 documents (44,800 lines) matched exactly. An
independent [fixture](../tests/test_graphml_document.mojo) omits
a vertex field, checks invocation order and fails each callback
in turn. Only the native suite tries swapping in a foreign buffer.

### GraphML timing procedure

Run [graphml.mojo](../benchmarks/graphml.mojo) with the
[shared procedure](f-series/verification.md) at n = 7, 65, 257,
4,099 and 16,387. Use the same two directed edges per vertex as
the [DOT driver](#graphviz-timing-procedure). Construct CSR or
Boost adjacency_list, schema and property policies before timing.
Use function_property_map from
`include/boost/property_map/function_property_map.hpp` in Boost.

- Mode 0 writes the plain document. Mode 1 supplies node long a
  as 11 times the vertex ID and edge int b as the sum of endpoint
  IDs modulo 17.
- Modes 2 and 3 supply a node string key label. Use 257 bytes of
  a with ampersand at indices congruent to 3 modulo 101 in mode
  2. Use z with a less-than sign at indices congruent to 1 modulo
  5 in mode 3. The native policy lends the string. The corresponding
  Boost map returns a string value.
- Repeat each mode max(1, floor(256/n)) times, constructing a fresh
  String or ostringstream per run. Move out the C++ result. Consume
  byte length B plus the sum of (17k+1) times the byte at index
  floor(kB/8) for k = 1 through 7.
- For allocation counts keep sizes through 257, one sample and
  no warmup. Force one then two repetitions per case.

For the GraphML SIMD revision repeat modes 2 and 3 with
GraphMLData.add_text at widths 1, 16, 32 and 64. Use the same
two documents in the scalar and grouped scans. Keep the original
four-mode default-policy driver for the allocation comparison so
the retained width count stays identical.

## Boost.PropertyTree INFO

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [PropertyTree](https://github.com/boostorg/property_tree/tree/7a7b02b09d38c542ff84d10c14eafdabc21105f1)
at `7a7b02b09d38c542ff84d10c14eafdabc21105f1`, Boost Software
License 1.0. Use the [shared procedure](f-series/verification.md) with
the C locale, ptree, char, string streams and LF. See
`include/boost/property_tree/{ptree,info_parser}.hpp` and
`detail/info_parser_{read,write,writer_settings,error}.hpp` there.
Compare only in-memory inputs. Kiln rejects raw NULs and line-leading
directives and never follows includes.

For F273 compare each key and value with the internal read_key
and read_data routines on simple words and quoted text without
escapes, with adjacent semicolon comments. Check byte offsets by
pointer subtraction before and after each call, taking account of
whitespace consumed after a quote. Boost exposes no token range
or origin. Test unexpected input, positions, continuations and
lifetimes using the native suite.

Use i = 0 through 1,024 and i mod 71 leading spaces. For even i,
use κ followed by dot and decimal i. Otherwise quote the prefix
"key {;" followed by the digits together as one key. Separate
with tab then space. When i is divisible by three, quote i mod
267 spaces as data. Otherwise use 1 + i mod 267 copies of z.
Append a semicolon and comment. All 1,025 pairs agreed on contents
and offsets at width 32.

For F274 generate 1,024 documents. After a comment, alternate five
keys between quoted q-semicolon-space-q and α, starting with the
former. Take successive bit pairs from the document number, low
bits first. Bit zero enables quoted value "v 1", bit one enables
the group `{ x 4 "" 5 x { y "" } }` separated by space on even
positions or CRLF on odd positions, zero based. Use a comment if
the group is absent. Compare read_info in preorder by depth,
byte-counted key and value and child count. All 16,384 rows
including the root summaries agreed at width 32.

Check 12,000 levels, wide duplicate lists and limits against
native models. Boost reports line numbers on failure and accepts
some dangling continuations at end of input. The native reader
requires a final quoted fragment and reports byte positions.

For F275 use every ordered pair of ASCII bytes from 0 to 127.
Compare the length and bytes from create_escapes with width 16
and the recovered bytes from expand_escapes with width 32.
All 16,384 pairs matched. Native fixtures cover malformed letters,
an independent alphabet, byte budgets, all seven widths and
continuation across 4,098 quoted fragments.

For F276 serialize the F274 documents with write_info and space
indent equal to the document number modulo seven. All 25,600
lines matched width 32 byte for byte. Separately write a single
`#flag` key with value local, then a key containing one space
between one and two with value a backslash followed by file.
Boost's own read_info rejected both outputs as a directive and
an unexpected backslash respectively. The native writer quotes
these fields. Native round trips include the cross product of
25 names and values at every width, every insufficient output
budget for a fixed document and a 12,000-level chain.

### INFO timing procedure

Run [property_info.mojo](../benchmarks/property_info.mojo) under the
[shared procedure](f-series/verification.md) at 7, 65, 257 and 4,099
children, repeating each case max(1, floor(256/n)) times. Use
widths 1, 16, 32 and 64. Use the default four-space indentation.
The group named group has data header and n children. Child i
has key k followed by decimal i modulo 37. Use these value profiles.

- Modes 0 and 1 use decimal i.
- Modes 2 and 3 use 257 copies of x with LF at positions congruent
  to 3 modulo 101, escaped as backslash-n.
- Modes 4 and 5 use 257 copies of x with double quote at positions
  congruent to 1 modulo 5. Escape the quotes and enclose the value
  in double quotes.

In each case ensure serialization reproduces the complete input
before timing. Even modes parse into a fresh tree with the input
byte length as the limit and drop the tree. Use an istream over
a borrowed get area for Boost. Copy the last value and consume
its checksum plus 257 times the group child count. Odd modes write
an already built tree into a new String or ostringstream and consume
the complete output's checksum, moving the result out of the C++
stream. For B bytes the checksum is B plus the sum of (17k+1)
times the byte at floor(kB/8), k from 1 through 7. Use the two
smallest sizes with no warmup and a single sample for aligned
allocation counts, forcing one then two repetitions.

## Boost.Parser attributes

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Parser](https://github.com/boostorg/parser/tree/b0d95375ffbc04b16d06988a9677eed8ce2670a2)
at `b0d95375ffbc04b16d06988a9677eed8ce2670a2`, Boost Software
License 1.0. See `include/boost/parser/{parser,tuple,config}.hpp`
for raw, seq_parser, or_parser, opt_parser, repeat_parser and
attribute type formation. Use C++20 with standard tuples,
prefix_parse on explicit iterator ranges without skipping, and
the [shared procedure](f-series/verification.md). Compare
presence, successful end offsets and synthesized values. Native
fixtures additionally check diagnostic selection, cursor rollback,
invalid custom rules, and the lifetime of move-only results.

For F277 use raw around repeat(1,111) of char_ with the ten ASCII
digits in a string_view. For offsets 0 through 64 and lengths 0
through 139, use that many x bytes, then that many copies of 2,
a NUL and 12. Start after the prefix. All 9,100 decisions and
successful cursor and range positions matched Kiln at width 32.
Also compare the recognition-only width-one parser to every
supported capture width in the default suite.

For F278 compare a pair of raw captures for literal a then literal bc,
or on failure literal ab then one byte from xy. Use separate on
each sequence to retain the tuple boundary. At offset one after
an underscore enumerate all inputs of lengths zero through six
on abcxy using low-first base-five digits. Compare success, both
half-open capture ranges and final position. All 19,531 cases
agreed. Separately test ties, move-only fields, zero, one and five
children, throwing decoders and nested tuple types in Mojo.

For F279 reuse the F278 inputs with an optional raw literal ab
followed by a required raw byte from ax. Use separate again and
print −1 for both offsets of an absent optional. All 19,531
decisions and resulting captures matched. Native checks distinguish
absent, nested absent, successful empty and full-match failure.

For F280 generate 8,192 strings. After an underscore append ab
repeated i mod 6 times and eight low-first base-three digits of
i mapped to ab?. Start at one and compare two repetitions, each
retaining all component ranges. Require two to five raw bytes in
ab or one to four raw ab literals. All 16,384 traces agreed,
including stops at the maximum. Native tests compare all five
widths on unaligned tails with separate byte and set models.
They also cover empty children, rollback and error cleanup.

### Attribute timing procedure

Run [parse_attributes.mojo](../benchmarks/parse_attributes.mojo)
under the [shared procedure](f-series/verification.md) at n =
7, 65, 257, 4,099 and 65,539. Prepare rules and input outside
the timed region. Use max(1, floor(4096/n)) repetitions. Match
starting at offset one after an exclamation mark, keeping the
entire result alive for consumption. Initially use n copies of
7 then a question mark.

- In mode 0 collect one raw capture per digit, using the character
  range 0 to 9. Mode 1 requires at least n+1 matches. In Boost
  require exactly n+1, the same failed attempt on this data.
  Mode 2 repeats the mode 0 task with an explicit digit set.
  Use widths 1, 8, 16, 32 and 64. Consume 137 on failure. On a
  successful list of m entries use 257m + 17 times the end offset
  plus the start of the field at floor(m/2).
- Mode 3 takes a single raw range around the whole zero-or-more
  digit run at the same widths. Consume 257 times the matched
  length plus the end offset.
- Mode 4 uses a different input and width one. After the same
  prefix append n records in order. Record i has a minus sign
  for odd i only, one digit (i modulo 10) and a semicolon. Repeat
  separate tuples of optional sign from plus or minus, digit range
  and literal semicolon, each retained as a raw capture. Use the
  mode 0 checksum with the middle record's digit and add one when
  that record had a sign.
- For allocation counts keep sizes through 257, skip warmup, use
  one sample and force one then two repetitions.

## Boost.Statechart deep history

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Statechart](https://github.com/boostorg/statechart/tree/076a10a15f6b60ba7ca994296c3f1efb3c423b45)
at `076a10a15f6b60ba7ca994296c3f1efb3c423b45`, Boost Software
License 1.0. See `include/boost/statechart/{state_machine,simple_state,state,deep_history,shallow_history,transition,event}.hpp`
and the [shared procedure](f-series/verification.md). Use one
region per composite, synchronous process_event and external
transitions. Boost stores a constructor for a previous path
and exposes no direct read of the saved leaf ID. For F281 observe
the departing states and their order. Test direct history queries,
failed callbacks and history across stop with native traces.

Use Run (0) with full history and initial Group (1) with initial
Idle (2) and sibling Busy (3). Menu (4) is the other child of Run.
Off (5) is a second root. Command 0 toggles Idle and Busy. Command
1 switches Group and Menu, always entering Group normally. Command
2 takes Run to Off. Command 3 returns normally. Ignore unhandled
events. Log 100 plus ID on entry and 200 plus ID on exit, accumulating
x ← 65599x + code modulo 2⁶⁴ from zero. Use state constructors and
exit methods in Boost. Set s to 20261230 and use the recurrence in
[the older comparison](#booststatechart-hierarchical-dispatch).
For F281 use its high 31 bits modulo four as the command. Compare
the leaf and cumulative code after every event and after termination.
All 32,769 rows agreed.

For F282 extend to six commands. Command 4 takes Off to
`shallow_history<Group>`, command 5 to `deep_history<Group>`.
The fallback in each case enters the default path of Run.
All 32,769 rows agreed. Test active-target reentry, guarded
nested restoration, replay and start directly in Mojo.

For F283 use eight commands. While Off, commands 6 and 7
respectively call clear_shallow_history and clear_deep_history
on Run in region zero. Skip these commands in any other state.
All 32,769 rows agreed. Independent native cases clear both
records, the intermediate state, all states and active history,
including configurations with pending events.

For F284 pass 10(i+1) plus the command as the event at index i.
Recover the command by taking the remainder modulo ten in Mojo.
Use an event type per command in Boost and a common payload base
with this integer. In each constructor use triggering_event and
dynamic_cast to recover that base. On entry during dispatch append
the payload to the trace after the entry code. Leave startup and
exit codes unchanged. All 32,769 rows agreed. Check additional
metadata, default forwarding, failed replays and move-only events
in native tests. An origin probe rejects retention of an event's
String bytes in the actions object.

### State history timing procedure

Run [state_history.mojo](../benchmarks/state_history.mojo) under
the [shared procedure](f-series/verification.md) with the F284
chart and rolling callback trace.

- For mode 0 construct, configure, start, stop and destroy one
  machine. Consume the callback trace and use 4,096 repetitions.
  Boost's transitions are static. Only Kiln builds dynamic tables.
- For modes 1 to 3 configure and start once before timing.
  Prepare n commands for n = 8, 65, 257, 4,099 and 65,539.
  Restart the generator for each length and mode. Fill the
  first n−2 places using the F282 rule for mode 1, the F283 rule
  for mode 2 or the repeating commands 0, 2, 5 for mode 3.
  Finish with commands 2 and 3. This returns the chart to Idle
  and a departure must write history before its next use.
  Reset the rolling trace, execute all n commands and consume
  the resulting trace plus leaf ID modulo 2⁶⁴. Use max(1,
  floor(16384/n)) repetitions. Stop after timing.
- For allocation counts keep lengths through 257, one sample
  and no warmup. Use one repetition in all modes, then double
  only the dispatch repetitions, then double only mode 0.

## Boost.Signals2 delivery

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Signals2](https://github.com/boostorg/signals2/tree/e9fc828dd873cc1939a976ad39a585fa57f6c0ff)
at `e9fc828dd873cc1939a976ad39a585fa57f6c0ff`, Boost Software
License 1.0. In addition to the [earlier headers](#boostsignals2)
inspect `include/boost/signals2/detail/{signal_template,slot_groups,slot_call_iterator}.hpp`.
Use a single thread, signed integer groups, dummy_mutex,
optional_last_value and extended slots. Follow the [shared
procedure](f-series/verification.md). For priority changes compare
disconnect and reconnect between deliveries. Boost assigns a new
identity. Native tests cover identity preservation and priority
changes during delivery separately.

For F285 begin with IDs 0 through 16 in ascending insertion order.
Place listener 0 at priority −99. For the
others use priority (ID mod 7) − 3. Start s at 20261230 and use
the same recurrence as the [statechart trace](#booststatechart-hierarchical-dispatch).
For each of 32,768 steps i, starting at zero, update s and move
ID 1 + ((s >> 33) mod 16) to priority ((s >> 17) mod 7) − 3.
Prepend when bit 7 is set, otherwise append. Emit 10i.
Record the event, ID and current connection status for each call
by the recurrence h ← 65599h + field modulo 2⁶⁴ from zero.
Return event plus ID. All 32,768 rows of last result, cumulative
trace, live count and connected ID bitmask matched.

For F286 keep the same generator and log. When i mod 5 is one,
replace the chosen ID with a one-shot link at the computed position.
For another step whose chosen link has already disconnected,
insert an ordinary listener. In Boost disconnect the extended
connection before logging or otherwise processing a one-shot call.
All 32,768 rows agreed, including eligibility and live counts.

For F287 extend the F286 trace with current depth after each
logged connection status. Count active signal calls in the
Boost driver. On steps divisible by seven, when ID 0 runs at
depth below three, emit the event plus one recursively and
append its last result to the trace before returning. All
32,768 rows agreed. The depth limit, rejection and replacement
of the owner are native contracts.

For F288 on steps divisible by 13, listener 0 schedules listener
1 + (i mod 16) for removal. A nested request selects the same
identity. In Boost remember that connection and disconnect on
outermost return in the harness. All 32,768 rows agreed. The
deferred removal queue itself, invalidation and error paths have
independent native tests.

### Signal delivery timing procedure

Run [signal_delivery.mojo](../benchmarks/signal_delivery.mojo)
under the [shared procedure](f-series/verification.md) for n =
1, 17, 257 and 1,027. Use max(1, floor(2048/n)) repetitions.
Place n listeners in groups i mod 7 in registration order.
Accumulate the same rolling trace from zero. Each listener records
31(event + 1) + group and returns the trace. Where specified,
add a relay at priority −1 which records 41 + event then, for
positive events, emits event − 1 before returning the trace.

- Mode 0 creates and destroys the signal, relay and n listeners.
  Return n plus one if the relay is connected before destruction.
- Prepare the relay, n listeners and one extra ordinary listener
  at priority 7 once for modes 1 to 3. Reset the trace before
  each repetition. Emit zero for mode 1 and two for mode 2.
  Mode 3 moves the extra listener to priority −2, emits zero,
  moves it back and emits zero again. Boost disconnects and
  reconnects on each change. These implementations have different
  identity guarantees. Consume the last result of the final call.
- Modes 4 and 5 include creation and destruction of a fresh
  signal and n listeners, with no relay or extra listener.
  Emit zero once, consuming the last result. In mode 4 disconnect
  each listener before its body. In mode 5 request disconnection
  from each listener during delivery. For Boost collect the
  connections in a vector and disconnect them after the call.
- To count allocations keep n through 257, use one sample and
  skip warmup. Compare one repetition of each mode with two of
  each and then double just modes 1 through 3.

## Boost.Align typed storage

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Align](https://github.com/boostorg/align/tree/440281d63d1c0b7c7fde63ded67b4860b57d5756)
at `440281d63d1c0b7c7fde63ded67b4860b57d5756`, Boost Software
License 1.0. Inspect `include/boost/align/{alignment_of,is_aligned,align_up,aligned_alloc,aligned_allocator}.hpp`.
Use the [shared procedure](f-series/verification.md) with
alignment_of for natural alignment, is_aligned for candidate
element addresses and aligned_allocator for typed ownership.
Use the larger of the natural alignment and requested minimum.
Check representability independently in native tests.

For F289 use 129 elements at a 256-byte boundary. Use uint8,
uint64, arrays of three uint8, three uint16 and fifteen uint8,
and a 16-byte group of four int32 with alignment 16. For each
type use minima 1, 2, 8, 16, 32, 64 and 256, offsets 0 through
63 and lengths 0 through 65. Walk from the start to the first
aligned element and back from the end to the last boundary at or
after it. All 177,408 effective alignments and partitions agreed.

For F290 use the same generator as the [buffer and offset
procedure](#boostalign-buffers-and-offsets) from seed 20261230.
Start a new layout every 257 steps including step zero. For
each step i use r(33,16) elements and field type r(21,4) selecting
uint8, uint64, float aligned to 32 bytes or a triple of uint16.
Use align_up for each field offset and final stride, keeping the
largest alignment. All 65,536 tuples of offset, end position, base
alignment, stride and size of i records agreed.

For F291 use aligned_allocator of uint64 at 64 bytes for 257
slots. Repeat the F290 sequence of 65,536 updates without
periodic resets. Let k be r(19,513). Select by r(33,8).

- Zero clears the live prefix. One truncates to k mod (length + 1).
- Two writes s at k mod length when nonempty. Three appends
  k mod 19 values up to the remaining capacity, each equal to
  257 times the destination index plus i.
- Four through seven append s if there is space.

Use construct and destroy on each affected element. Check the
address on nonempty rows and compare length, capacity and a
rolling checksum of the current values, multiplying by 65599
then adding each value from a zero start modulo 2⁶⁴. All 65,536
rows agreed. Native probes cover drops, initializer failure,
borrowing after clear and the pinned List model.

For F292 extend the F291 fixture to r(33,12). On eight reserve
exactly k slots if needed. On nine grow if needed to the larger
of k and twice the old capacity. Ten shrinks to the live count.
Eleven clears and releases storage when capacity exceeds k.
Use the same Boost allocator, constructing the live elements
in the new region, destroying the originals and releasing that
allocation. All 65,536 tuples agreed. Test move-only lifetimes
and rejection of a stale borrow separately in Mojo.

### Aligned scratch timing procedure

Run [aligned_scratch.mojo](../benchmarks/aligned_scratch.mojo)
under the [shared procedure](f-series/verification.md) with
uint32 values 17i + 3 at 64-byte base alignment. Use n = 7,
65, 257, 4,099 and 65,539. Consume the sum of squares modulo
2³². Use the same typed Boost allocator as for F292 with uint32.

- Use max(1, floor(4096/n)) repetitions for modes 0 to 3.
  Mode 0 includes allocation, initialization, checksum and
  destruction of n elements. Mode 1 clears and refills a reused
  region of n+1 slots with n elements and checksums them.
- Through n = 4,099, start empty and append in batches of 17
  with a final partial batch as needed. Reserve before each batch
  and grow only when needed. Use exact capacity in mode 2 and
  geometric in mode 3. Checksum after all appends.
- For modes 4 and 5 prepare n+1 values outside timing. Checksum
  n values starting at index one or zero respectively. Mojo uses
  widths 1, 4, 8 and 16. The typed window sets scalar boundaries
  around a full-vector body, using loads aligned to four times
  the width in bytes. Use a simple unsigned C++ loop over the
  same values, allowing compiler vectorization. Use max(1,
  floor(32768/n)) repetitions.
- For allocation counts keep sizes through 4,099, skip warmup
  and use one sample. Use one repetition in all modes, then two
  in all modes, then double only reuse and the two prepared scans.

## Boost.HOF and Fusion tuple calls

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [HOF](https://github.com/boostorg/hof/tree/462ccc63df6f7e9d82a1d95afa705e2c9bb91f51)
at `462ccc63df6f7e9d82a1d95afa705e2c9bb91f51` and
[Fusion](https://github.com/boostorg/fusion/tree/017a8399fd62e81cf11ecea8c4063d055088458e)
at `017a8399fd62e81cf11ecea8c4063d055088458e`, all under the
Boost Software License 1.0. See
`include/boost/hof/{unpack,unpack_sequence,arg,pack,partial}.hpp`
and `include/boost/fusion/functional/adapter/fused.hpp`.
Use the [shared procedure](f-series/verification.md) and 65,536
tuples. For i from 0 to 65,535, take a = i mod 31, b = 17i mod
257 in a unique owner and c = i mod 2 as a Boolean. Compute
65537a + 3b + c, converting the Boolean to zero or one.

For F293 invoke hof::unpack with a const tuple and a callable
borrowing all three fields. Compare the result and the value behind
the retained owner with the native output. Check zero arguments,
throwing callbacks and capture effects independently in Mojo.

For F294 reuse the F293 inputs. Form (c, a, b) with the one-based
hof::arg_c selectors 3, 1 and 2, transferring the selected owner
once. Print the Boolean as an integer, a and the pointee, then
the F293 score via hof::unpack with that signature. Use explicit
field reads, the pinned Tuple.reverse, move and destruction checks
and compile-time rejection probes in Mojo.

For F295 bind a and b from F293 using hof::partial. Passing the
unique owner by value failed to compile under GCC 13.3.0 when
pack_join tried to build a new pack from a const unique owner.
Keep b alive in the C++ driver and bind std::cref(b). Invoke the
same bound callable twice, with c and its complement. Compare
both scores. Kiln owns the prefix. Check that lifetime, cleanup
after raising, zero and complete prefixes separately in Mojo.

For F296 adapt std::tuple with `boost/fusion/adapted/std_tuple.hpp`.
Construct a fusion::fused score function once, borrow each F293
tuple twice and compare the two scores and the retained pointee.
In Mojo additionally fuse a bound prefix and check a move-only
callback, captures, nullary calls and failure propagation.

### Tuple call timing procedure

Run [tuple_calls.mojo](../benchmarks/tuple_calls.mojo) under the
[shared procedure](f-series/verification.md) with n = 1, 17, 257,
4,099 and 65,539. Prepare n tuples of unsigned integers with widths
64, 32, 16 and 8. Take a = 20261230 and b = 17n + 3. Start x at
a. Update x for each record by the [statechart recurrence](#booststatechart-hierarchical-dispatch).
Use bits 48 through 63 for c and 32 through 39 for d. The score
is 65537a + 257b + 17c + d. Accumulate in input order by
h ← 65599h + score from zero modulo 2⁶⁴. Use max(1, floor(16384/n))
repetitions per sample.

- Mode 0 calls directly. Mode 1 unpacks with the native adapter
  or hof::unpack. Mode 2 starts with (d,a,c,b), restores order
  with TuplePermutation or hof::arg_c and then unpacks.
- Mode 3 binds (a,b) once with bind_front or hof::partial.
  Mode 4 uses fused or fusion::fused on each row. Mode 5 binds
  the first two fields from each row inside the loop.
- Mode 6 uses a fresh unique owner for b, makes that allocation
  observable, invokes the fused adapter and destroys the row.
  Mode 7 uses the same invocation on prepared owned tuples.
- Count allocations for sizes through 257 with a single sample
  and no warmup. Compare one repetition with two, then double
  all modes except fresh owner creation.

## Boost.Sort sampling

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Sort](https://github.com/boostorg/sort/tree/efabef7d89b81f6ce6bf84c143942d672b49dea1)
at `efabef7d89b81f6ce6bf84c143942d672b49dea1`, Boost Software
License 1.0. Read `include/boost/sort/sample_sort/sample_sort.hpp`
and `include/boost/sort/spinsort/spinsort.hpp`. The public sample_sort
returns stable order. Its chunk milestones, interval counts and
moves are private. Compare those contracts with independent
controls built using Boost.Sort. The exact internal splitters
differ. Follow the [shared procedure](f-series/verification.md).

For F297 through F299 use lengths 0 through 256, each with modes
0 through 3. Start x at 20261230 for each input and advance with
the [statechart recurrence](#booststatechart-hierarchical-dispatch).
Mode 0 uses bits 33 through 63 modulo 10007. Mode 1 reduces the
same bits modulo 7. Mode 2 sets every key to 3. Mode 3 uses
floor((n−i)/3) for zero-based position i. Use 1, 2, 3, 8, 17
and 257 requested buckets, oversampling factors 1, 3 and 8,
and both ascending and descending order. For F297 take the
[specified midpoint samples](sample-sort.md#f297--choose-reproducible-splitters).
Use boost::sort::spinsort on that sample. Emit the bucket
count followed by each selected quantile.

For F298 stable-sort the complete keys separately with spinsort.
For each ordered cut walk forward through keys up to and including
the cut. Emit the count since the previous boundary, then the
unconsumed count for the last bucket. Compare the 37,008 histograms
with the native binary and vector paths on Int32 keys.

### Bucket timing procedure

Run [bucket_counts.mojo](../benchmarks/bucket_counts.mojo) under
the [shared procedure](f-series/verification.md) with the Sort
checkout above. Also use [Boost.Range](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
at `7481e429b023655a6e77799d5f2cf4788145d494`, Boost Software
License 1.0, `include/boost/range/algorithm/lower_bound.hpp`.

Generate n = 7, 65, 257, 4,099 and 65,539 Int32 values with the
F297 recurrence and reduce bits 33 through 63 modulo 4096. Skip
one leading sentinel. In mode 0 construct a plan with b = 8 and
oversampling 8 including sample sorting, cut copies and destruction.
Use the F297 control and 64 repetitions. Consume all cuts.
For modes 1 through 5 prepare b = 2, 8, 17, 32 and 8 buckets
respectively. Use cuts floor(4096j/b) for j from 1 to b−1. For
mode 5 replace keys whose zero-based position is not divisible
by 23 with 2048. Each repetition returns a fresh histogram.
Use max(1, floor(8192/n)) repetitions. Compare widths 1, 4,
8 and 16 with range::lower_bound per key. Consume the counts.
Both checksum loops start at zero and apply h ← 65599h + field
modulo 2⁶⁴. For allocation counts keep sizes through 4,099 with
one sample, no warmup and either one or two repetitions. Then
double just the histogram repetitions.

For F299 attach original indices to the F297 inputs. Find the
bucket of every key with range::lower_bound on the sampled cuts
using the same comparison and [Range revision](#bucket-timing-procedure).
Sort tagged records stably by bucket alone with spinsort. Compare
zero followed by all bucket ends and then all reordered IDs, with
no sorting inside a bucket.

### Sample sort trace

For F300 invoke boost::sort::sample_sort with an explicit worker
budget and a key-only comparator on (Int32 key, original Int
index) records. Use the F297 generator for modes 0 through 3.
Add mode 4 for ascending floor(i/3) and mode 5 with zero except
at i divisible by 23, where the key is bits 33 through 63.
Exercise both directions and budgets 1, 2, 3 and 4 for n =
0, 1, 2, 7, 17, 253, 4,099, 65,537, 131,073 and 262,147.
Compare a pair of rolling checksums of all keys and original
indices starting at zero with multiplier 65599 modulo 2⁶⁴.
The native trace checks monotonicity and stable ties directly
for every result. Run as standalone binaries on CPUs 0 to 3
so the runtime can schedule actual worker tasks.

### Sample sort timing procedure

Run [sample_sort.mojo](../benchmarks/sample_sort.mojo) under the
[shared procedure](f-series/verification.md), with an exception
for CPU affinity. Run both standalone binaries on CPUs 0 to 3
(four physical cores on AMD, four performance cores on Intel).
The driver uses one application thread unless a budget enables
more. The native runtime limits `mojo run -j 1` to one worker
on this pin. Build then execute to enable the requested budgets.

Use n = 17, 4,099, 65,539, 131,073, 262,147 and 1,048,579.
Generate F300 records with bits 33 through 63 as the full key
for mode 0 and use the F300 mode 5 skew for mode 1. Mode 2
reduces the uniform key modulo 4096 and tests F299 scatter with
seven prepared cuts 512j−1 for j from 1 through 7.

Prepare max(1, floor(8192/n)) fresh copies of each input before
each sample. Time just the calls, including allocation of internal
scratch and destruction of the returned offset table. Observe
each sorted span and each offset table with a compiler barrier.
Outside timing compare every key and index with a stable solution.
Accumulate the original indices across repetitions with the
F300 multiplier. Alternate binaries as in the shared procedure.

For modes 0 and 1 use the following labels in the width column.

- Zero is the pinned stdlib stable sort. Values 1, 2 and 4 are
  worker budgets at width one. Add 100 for the target Int32
  vector width. Mojo sorts by projected key, then applies the
  resulting permutation on the caller.
- Values −2, −3 and −4 select Boost.Sort sample_sort with budgets
  1, 2 and 4. Pass an ascending key-only comparator.
- For mode 2, label 1 uses the native distribution. For −2 use
  spinsort on the integer quotient of the key by 512, then
  reconstruct the nine offsets by a forward scan. This is a
  stable ordering control with different asymptotic costs.
- For allocation counts keep just 4,099, 131,073 and 262,147.
  Run one sample per variant and no warmup, with one and then
  two repetitions, then double only scatter. Include preparation
  and validation in these process-wide counts.

## URI authority field edits

Use the [same Boost.URL revision, source files, license and static
link procedure](#boosturl-component-edits) as F238. Compare exact
buffers after setting the named field on a fresh object and again
after removal. Use only input spellings valid for both APIs.
Kiln rejects raw field delimiters, including a raw colon in a user
name. Boost may percent-encode such input. Test these rejections,
byte offsets and atomicity independently. Pinned Mojo provides
`String.find` with byte offsets and byte slices, with no URI editor.

Take the empty reference, `?`, `#`, `?#`, `urn:x:y:z/w:x%3A`,
`p?a:b#c`, `a:/b:c`, `./p:q`, `../x` and all concatenations of
the following rows from top to bottom. This gives 849 bases.
Use `""` for the empty string.

```text
""    z:
//
""    @    x@    u:@    :p@    u:a::b%40@    %40%2F:a%3A@
""    EX%41mple    127.0.0.1    [::1]    [vF.a:b]
""    :    :080    :999999999999999999999
""    //r///s?@#?    /a:b%2F?#
```

F301 uses `set_encoded_user` and `remove_userinfo` with empty,
`x`, `%40%3a`, `%00%2f`, `!$&'()*+,;=` and `a.B_c~d-`.
All 5,094 pairs of buffers matched.

F302 uses `set_encoded_password` and `remove_password` with
the F301 values plus `:` and `a::b%40`. All 6,792 pairs matched.

F303 uses `set_encoded_host` with the F301 values and
`127.0.0.1`, `[::1]`, `[2001:db8::f]`, `[vF.a:b]`.
After the first call each base has an authority. Set the Boost
host to empty to model `remove_host` on these inputs. Check the
missing authority no-op separately in Mojo. All 8,490 pairs matched.

F304 uses `set_port` and `remove_port` with empty, `0`, `080`,
`65535` and `999999999999999999999`. All 4,245 pairs matched.
The native suite additionally checks all widths from 1 through
64 in powers of two and 4,096 interleaved field operations.

### URI field timing procedure

Run [uri_fields.mojo](../benchmarks/uri_fields.mojo) under the
[shared procedure](f-series/verification.md) with the URL static
archive described above. Use lengths 3, 5, 17, 65, 1027 and
16387. The names are n copies of `a`, the port n copies of
`7` with one preceding sentinel skipped for Mojo. Start from
`x://u:p@h:0/a?q#f`. The control uses the same encoded setters
and consumes each object behind a compiler barrier.

- Mode 0 parses a fresh URL with all four fields expanded and
  consumes the length, including delimiters.
- Modes 1 to 4 replace the user, password, host and port on
  separate prepared owners. Prime each field once before timing.
  Return the new length, with no serialization.
- Mode 5 creates a fresh `x:/a?q#f`, sets the four fields in
  order, materializes a separate owned string and adds the
  middle byte and last byte to its length.
- Mode 6 starts from the expanded host with no port. Add and
  remove the port, consuming both lengths. Prime once before
  timing. For steady edits Boost may reuse its capacity.

Use widths 1, 8, 16, 32 and 64 for the modes involving port
validation, otherwise just one. Time max(2, floor(4096/n))
repetitions per sample, summing the returned values. To count
allocations use just lengths 3, 65 and 1027, no warmup and one
sample with one then two repetitions, keeping all setup checks.

## Composed Boost.JSON edits

Use [the F233–F236 headers, exact revisions, license and build
procedure](#boostjson-document-edits). Boost.JSON has no identified
direct patch batch API. Its `set_at_pointer` options can create
intermediate nodes or replace array elements. Instead resolve an
existing parent with `value::at_pointer`, update or append a member
with `object::insert_or_assign` or insert before an array iterator
with `array::insert`. Preserve the source by working on a copy.
Use the same compact serializer comparison and limits on inputs.
Check failure offsets and ambiguous names separately in Mojo.
Use pinned `List.insert`, `List.pop` and `Dict` for direct local
models. Pinned Mojo has no matching document patch engine.

For F305 use the 65 F233 documents. Add `{"v":[true,-7]}` at
the root, `/tail`, `/n~0~1`, `/-`, every index of `/a~1b` through
its length inclusive, and `/a~1b/-` in independent trials. Assign
the whole value for the root. All 2,470 serializations matched.

F306 uses lengths 1 through 32 from F233. For every member of
the `/a~1b` array take an independent value copy via `at_pointer`.
Try each destination in a new copy of the input. Use the root,
`/tail`, `/key~1~0`, all array boundaries through length, and a
final dash. The copy must precede any insertion which could
invalidate the array reference. All 14,080 outputs matched.

F307 uses the F306 cases with one change. Erase the source
from the working array before applying the add. The last legal
numeric boundary becomes n−1. For identical indices the erase
and insertion restore the original element. All 13,552 outputs
matched. Check invalid descendants, root moves, shifted parent
paths and object member order in the native suite.

For F308 and each F233 input of length n, try k = 0 through n.
Use a private working copy for the Boost control. Append
`{"v":[true,-7]}` to `/a~1b`, copy that new element to `/new~0`,
move element k to `/tail/-`, replace `/new~0/v/1` with n, remove
`/tail/0`, then remove `/new~0` using stable_erase. Repeat replacing
each of the six steps in turn with an assignment through
`at_pointer("/missing")`. On error discard the working copy.
Compare failure position (−1 on success) and final or unchanged
serialized bytes. All 15,015 cases matched.

### JSON batch timing procedure

Run [json_batch.mojo](../benchmarks/json_batch.mojo) under the
[shared procedure](f-series/verification.md) with the F233 source
build. Use n = 3, 17, 257 and 4099. Prepare an object with array
`rows` of one-letter strings, letter i = `a` plus i modulo 23,
followed by `head` with value `z`. Prepare values `x` and `y`.
Time max(2, floor(1024/n)) repetitions, observing every resulting
document with a compiler barrier. Start the checksum with the
array length and append the first byte of head, the first element
and last element in base 257. Sum across repetitions.

| Mode | Work |
|---|---|
| 0 | Duplicate the original document |
| 1 | Add x at `/rows/-` |
| 2 | Copy `/rows/0` to `/rows/-` |
| 3 | Move `/rows/0` to `/rows/-` |
| 4 | Add x at `/rows/-`, copy `/rows/0` to `/saved`, move `/rows/0` to `/rows/-`, replace `/rows/0` with y, remove `/saved` |
| 5 | Move `/rows/0` to `/head` |
| 6 | Construct and drop the five owned commands, consuming the count |

Use a prepared plan for mode 4. In modes 0 through 5 the Boost
control copies the document once and applies the equivalent
operations directly, resolving pointers including the array
parent for dash. Return a complete independent result. Mode 6
has no direct Boost counterpart. Count aligned allocation calls
with sizes 3, 17 and 257, one sample, no warmup and the same
untimed checks. Use one then two repetitions.

## Grouping borrowed ranges

Use [Boost.Range](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
at `7481e429b023655a6e77799d5f2cf4788145d494` and
[Boost.Iterator](https://github.com/boostorg/iterator/tree/9340e6ebdf17e487faf990b9d2ec7abd6cbac180)
at `9340e6ebdf17e487faf990b9d2ec7abd6cbac180` from the
[same Boost checkout, license and isolated build procedure](#boostgraph-augmentation-and-clustering).
Compare contiguous ranges using `include/boost/range/adaptor/sliced.hpp`.
Boost supplies the slice. The control explicitly chooses the starts
and lengths. Pinned Mojo supplies checked contiguous Span slices,
list iteration and zip. Check individual slices and addresses against
Span and require compilation failures for invalidated borrows.

F309 uses n = 0 through 256. Take n entries starting at index
one of an array with element i = (37i + 9) modulo 113. Take widths
1, 2, 3, 4, 5, 7, 8, 15, 16, 17, 31, 32, 33, 63, 64, 65 and
257 with each step 1, 2, 7, 31 and 257. Project every complete
window with `boost::adaptors::slice`. Accumulate its length then
each value from a running zero with h ← 65599h + field modulo
2⁶⁴. Compare window count and final h. All 21,845 cases matched.

F310 uses the F309 widths and input lengths. Partition each
span at multiples of the width with and without the short last
chunk. Add each chunk's zero-based ordinal to all its members
through the Boost slice and the Mojo mutable span. Fold the
chunk lengths and updated members as above, then the entire
258-element backing array including untouched sentinels. All
8,738 counts and checksums matched.

F311 uses the F309 input array and lengths. Take steps 1, 2,
3, 7, 31, 64 and 257, then either forward or reversed order.
Use Range `adaptor/strided.hpp` and `adaptor/reversed.hpp`
on the slice. Pair successive iterators via Iterator
`include/boost/iterator/zip_iterator.hpp` and the
[Boost.Tuple](https://github.com/boostorg/tuple/tree/704830d883825357a83e49a2aed2a07e734a74bb) `include/boost/tuple/tuple.hpp` header at
`704830d883825357a83e49a2aed2a07e734a74bb` under the same license.
No pairs if fewer than two elements remain. In order add the
first cell to the second. Compare counts and fold the entire
updated backing array with the F309 recurrence. All 3,598
cases matched. Also compare with pinned Mojo zip on shifted
unit-stride spans and a separate list of signed offsets.

F312 composes four binary joins from Range
`include/boost/range/join.hpp` to flatten five vectors, preserving
the intermediate ranges. Enumerate the 1,024 tuples of lengths
zero through three. Cell j of row i starts at 17i + j. Add the
zero-based visit index in place. Compare counts and fold all
updated values in traversal order then all original rows in
storage order with the F309 recurrence. All 1,024 records matched.

### Borrowed group timing procedure

Build [span_groups](../benchmarks/span_groups.mojo) and a
Boost.Range control under the [F-series measurement protocol](f-series/verification.md).
Lengths 7, 65, 257, 4,099 and 65,539 use the F309 generator with
unsigned 64-bit cells and a one-cell offset. Separately prepare five
vectors split at 0, ⌊n/3⌋, ⌊n/3⌋, ⌊n/2⌋ and n. Time construction
of the borrowing adapter and one full traversal. Sum all values
in width-five windows with step two (0), chunks of eight including
the tail (1), or the five joined rows (3). For adjacent pairs (2)
sum 37 times the first plus the second. Use direct nested loops
or indexing (0 in the width column), the Mojo view (1) and the
Boost composition above (−2). Use max(3, ⌊65536/n⌋) repetitions.
The allocation probes use the same cases with one then two
repetitions of a single measured sample, no warmup.

## XML property trees

Use [Boost.PropertyTree](https://github.com/boostorg/property_tree/tree/7a7b02b09d38c542ff84d10c14eafdabc21105f1)
at `7a7b02b09d38c542ff84d10c14eafdabc21105f1` under the
[Boost Software License 1.0 and common build protocol](#boostgraph-augmentation-and-clustering).
Relevant files under `include/boost/property_tree/` are `xml_parser.hpp`,
`detail/rapidxml.hpp`, `detail/xml_parser_read_rapidxml.hpp`,
`detail/xml_parser_flags.hpp`, `detail/xml_parser_write.hpp` and
`detail/xml_parser_utils.hpp`. The comparison targets legal common
inputs. The [XML specification](https://www.w3.org/TR/REC-xml/)
defines character validity, names, references and normalization.
Boost accepts some unknown entities and mismatches, and preserves
some literal whitespace that XML normalizes. Check those cases
independently. Pinned Mojo StringSpan supplies byte slices and UTF-8
iteration, with `chr` as a reference for decoded scalars. No XML
parser was identified in the pinned standard library.

For F313 enumerate triples over `a`, é, 東京, 🙂, the five
predefined references, decimal references 9, 10, 13 and 00032,
hexadecimal references 41, D7FF and e000, decimal 128578,
hexadecimal 10FFFF and `&amp;lt;`. Put the same concatenation in
a double-quoted attribute and in character data on x. Compare
Boost `read_xml` against `unescape_xml` at widths 16 and 32. Fold
each byte length then decoded UTF-8 bytes, text first, using
h ← 65599h + field from zero modulo 2⁶⁴. All 6,859 rows matched.

For F314 combine four choices from é, `&amp;`, `<a/>`,
`<b z='&lt;'>δ</b>`, `<c x="1" y='2' />`, `<!--zz-->`,
`<![CDATA[x<&]]>` and `<名>🙂</名>` inside `<r a='α'>…</r>`.
Use PropertyTree's bundled RapidXML with non-destructive parsing,
comments and closing-tag validation. Compare a preorder event
stream with width-32 lexing. Fold opening name, attribute name
and raw value, closing, raw text, CDATA or comment as event
numbers 1 to 6 followed by each field's size and bytes as for
F313. Count an empty-element terminator as a close and skip the
separate end of a nonempty start tag. All 4,096 counts and hashes
matched. Check byte offsets, BOMs, declarations, empty-element
syntax and malformed-input cursor stability with native fixtures.

For F315 read the 4,096 F314 inputs with PropertyTree
`read_xml` and `no_concat_text`. Ignore empty text nodes and
combine consecutive text siblings before comparing. Fold all
nodes in preorder including the unnamed root. Use key length
and bytes, value length and bytes, then child count, with
F313's recurrence. All node counts and hashes agreed with
`read_property_xml[32]`. Native checks add deep, wide,
invalid and exactly bounded cases.

For F316 compare the complete output bytes of `write_xml` on
the F315 normalized trees, with default declaration and no
indentation. All 4,096 documents matched. This corpus excludes
all-space fields and literal CR or attribute line breaks. Boost
quotes the first all-space character and does not apply the same
numeric whitespace escaping. Test the latter separately with
canonical write/read identity in Mojo.

### Property XML timing procedure

Build [property_xml](../benchmarks/property_xml.mojo) and a
Boost.PropertyTree control as in the
[measurement protocol](f-series/verification.md). For n = 1,
17, 257 and 4,099, let Z be n copies of z. Mode 0 decodes Z,
`&amp;`, Z. Mode 1 decodes n copies of `x&amp;`. Mode 2 counts
all lexer tokens in an r element with n consecutive
`<n k="v">1 &amp; 2</n>` children. Modes 3–4 parse that document
into a new tree and serialize a separately prepared tree.
Modes 5–6 do the same with a single such child whose content
is the mode 0 fragment. The writer emits the default declaration.
Input and prepared tree construction stay outside the measured
loops. Consume each result and report root element child count
for parsing, or 257 × byte length plus the middle byte for strings.

Widths 1, 16 and 64 use the same semantics. Use
max(2, ⌊16384/n⌋) repetitions for modes 0–1 and
max(2, ⌊1024/n⌋) otherwise. PropertyTree (−2) modes 3–6
include constructing an input or output string stream per call.
Use `no_concat_text` for reads and move the output stream's
string out. None of these inputs needs CDATA coalescing.
There is no matching standalone PropertyTree decoder or
allocation-free pull lexer. Compare modes 0–2 with the scalar
implementation. Allocation probes retain n = 1 and 17, one
sample with one then two repetitions and no warmup.

## Reading GraphML

Use [Boost.Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd)
at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd` under the
[same Boost Software License 1.0, revisions and build protocol](#boostgraph-augmentation-and-clustering).
Compile `src/graphml.cpp` from that exact tree with
`include/boost/graph/{graphml,detail/rapidxml}.hpp`. Use a
`mutate_graph` receiver recording vertex and edge identities and
graph, node and edge property events. This exposes the reader's
string values and types before conversion by dynamic property maps.
The pinned standard library has Dict for ID indexing and List
for the stable order, with no identified GraphML input. Test
strict validation independently. Boost may merge duplicate IDs
and synthesize vertices for missing endpoints. Use only a single
graph with declared endpoints in comparisons.

For F317 create a directed graph with a single vertex and a
self-loop. Give it one key d on graph, node or edge, with type
boolean, int, long, float, double or string. For i from zero
through 64 use name `x&amp;` followed by i and a default of i
modulo two for boolean or decimal i otherwise. Compare domain,
decoded name, type and integer-valued default with the one
callback on each document. All 1,170 records matched. The
native suite separately checks indexed access against Dict
and declarations emitted by the Mojo schema.

For F318 take n = 0 through 256 and p = 1, 3, 7 and 23.
The node at position i has ID v followed by (pi + 9) modulo
256. Give each node one string property equal to its ID. The
Boost callback exposes the assigned vertex and that property.
Compare vertex count and fold the vertex number then the
bytes of the name in order with the F313 recurrence. All
1,028 records matched.

For F319 take both default orientations with all four-edge
sequences on three vertices in order z, β and a. Emit a node
after each of the first three edges. Endpoints may refer ahead.
Use a distinct edge ID e followed by its ordinal. Compare the
vertex count and all ordered endpoint pairs as observed by
`do_add_edge`, prior to any adjacency conversion. All 13,122
rows matched. Independently enumerate triples in the native
suite with explicit booleans and check the resulting adjacency
rows, including the convention of one arc for undirected loops.

For F320 enumerate the 1,024 subsets of ten explicit int fields
in each orientation. Use graph, then four nodes n3 to n0, then
five edges for bit ordering. Emit the edges before the nodes,
with endpoints n((i+1) mod 4) and n((3i) mod 4) for edge i.
Declare keys after the graph. Use field j's value 10j+1 if
present, otherwise defaults 13 on the graph, −2 on vertices and
3 on edges. Apply receiver writes in callback order so explicit
data replaces defaults. Compare explicit counts, ten effective
values and five endpoint pairs. All 2,048 documents agreed.

### GraphML input timing procedure

Use [read_graphml.mojo](../benchmarks/read_graphml.mojo), the
[measurement protocol](f-series/verification.md) and the compiled
Boost.Graph source above. Prepare a directed graph with n = 1,
17, 257 and 2,049. Place all n edges before the n nodes n0
through n(n−1). Edge i runs from i to (7i+3) modulo n. Use no
data (0), one node string key with `A&amp;B` on even vertices
(1) or the same field padded by 125 z characters on either side
(2). Parse at widths 1, 16 and 64. Use max(2, ⌊512/n⌋) repetitions.
Fold vertex, edge and explicit field counts, then first and last
destination with the F313 recurrence, retaining the full result.

The Boost control includes string stream construction and retains
endpoint and property events, with a counter for vertex creation.
It does not retain the reverse name index or the XML structure.
The Mojo snapshot keeps both node name directions and the
declarations. Both discard the parse tree. These compare complete
reader paths with the same observations and different retained
metadata. Modes 3–5 time just the Mojo key and topology indices on
the prepared XML tree. Substitute declaration count for field
count. Reduced allocation checks keep n = 1 and 17, no warmup,
one measured sample and one then two repetitions.

## Intrusive treap

Use [Boost.Intrusive](https://github.com/boostorg/intrusive/tree/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive)
at `de5924929620f34073ff21abe1ca0f84ba3bdb54` from the December HEAD
snapshot, Boost Software License 1.0. Read `bs_set_hook.hpp`,
`treap.hpp`, `treap_set.hpp` and `treap_algorithms.hpp` under that
path. Match `treap_multiset` with a safe member hook on stable records,
ascending keys and lower numeric priority first. Keep equivalent keys
in insertion order. Do not compare invalid operations that would violate
a Boost precondition. Boost has no matching exclusive span claim.

For F321 enumerate all suffixes of record arrays of length 0 through
128. Compare empty membership, size, keys, priorities, edited values,
pointer identity and destruction counts before and after releasing
storage. Build both traces as in the [verification procedure](f-series/verification.md).
Use the native tests for rejected overlap, invalid indices and moves.

F322 uses every five-slot insertion permutation for distinct or
repeated keys and three priority patterns (increasing, tied or mixed).
Compare root, membership, length and in-order slot identities after
each insertion. Use independent native checks for cached counts,
bidirectional links, comparator reversal and duplicate rejection.

For F323 use the F322 fixture families after all five insertions.
For each search key −1 through 5, compare lower, upper and equal
ranges, multiplicity, traversal, predecessor and successor. For every
ordered pair of endpoints use two lower bounds for the half-open
range, returning empty when reversed. Compare zero-based rank and
selection with enumeration of the Boost iterator sequence.

For F324 cross all insertion and removal permutations of five slots
under ascending keys or [1,2,1,1,2] and priorities [4,1,3,1,2],
[1,1,1,1,1] or [0,1,2,3,4]. Compare the iterator returned by erasure,
remaining membership, root identity, size and slot order after each
edit. Check subtree counts, rank, detached state, destruction and
repeated reuse separately in Mojo.

## Intrusive treap timing procedure

Use [intrusive_treap.mojo](../benchmarks/intrusive_treap.mojo) and the
[Boost.Intrusive configuration](#intrusive-treap) with 64-bit key,
priority and slot payload. Run the [common procedure](f-series/verification.md)
on n = 16, 256, 4096 and 65536 preallocated records. Mode tens digit
0 means sorted insertion, 1 shuffled, 2 shuffled with eight copies of
each key. For slot i the key is i modulo the distinct count. Generate
priorities from seed 13579 and Fisher–Yates choices independently
from seed 20261230. Advance each unsigned 32-bit state before use
by multiplication by 1664525 and addition of 1013904223 modulo 2³².
Use the full priority state and reduce shuffle choices modulo the
remaining count.

The units digit separates binding (0), insertion (1), all equal-range
visits from −1 through the distinct count (2), and ascending slot
removal with successor checks (3). Mojo also queries rank and selection
in insertion order (4) between 2 and 3. Boost lacks the exclusive claim
and cached ranks. The extra traversal may affect caches before removal.
Do not compare stages 0 and 4 across libraries. Use the same input
order and a rolling unsigned 64-bit checksum with multiplier 257 on
slot identities, successors plus one (zero at end) or rank and slot
pairs. Consume the insertions through traversal. Each sample averages
max(2, 4096 div n) repetitions. Allocation checks repeat the same cases
with one sample at one and two repetitions, excluding warmup.

## Unordered pointer owners

Use [Boost.Pointer Container](https://github.com/boostorg/ptr_container/tree/43d147a4bd1c05a0e669698e2f6137e94eccfe32/include/boost/ptr_container)
at `43d147a4bd1c05a0e669698e2f6137e94eccfe32`, Boost Software
License 1.0, files `ptr_unordered_map.hpp`, `ptr_map_adapter.hpp`
and `detail/reversible_ptr_container.hpp`. The unique map stores
non-null payloads and delegates lookup to Boost.Unordered. Compare
logical outcomes, address identity and destruction counts. Exclude
bucket counts, iteration order and unrepresentable memory requests.
Use the [December build procedure](f-series/verification.md).

For F325 prepopulate with distinct integer keys, then repeatedly
rehash, mutate and find over 0–128 entries with a forced collision.
Compare live size and all values in key order, identity at the
original address, release on clear and total destruction. In native
tests also compare ownership and ordinary lookup with the pinned
`std.collections.Dict` using `std.memory.OwnedPointer`. Neither
Dict nor Boost has the identical compile-time probe-width policy.

For F326 use a fixed 32-bit LCG from seed 20261230 and 8192 attempted
inserts and exchanges over 257 keys, all colliding. On duplicates
precheck Boost membership and keep the incoming unique pointer on
the caller side. Direct Boost insertion would destroy it. Compare
key, outcome, retained owner, lookup, live size and drop count after
each operation. Native tests include all widths, distinct equivalent
keys and supplying an empty optional.

For F327 toggle the same 257 keys in the F326 LCG sequence for
8192 operations. When present release the Boost iterator, recording
the stored key before release. Otherwise check the miss and install
a new allocation. Match address, extracted key and payload, remaining
count and cumulative destruction. Use distinct labels for equivalent
keys in native tests.

For F328 read `detail/associative_ptr_container.hpp` in the same
Boost.Pointer Container revision. Compare `transfer(iterator, from)`
and `transfer(from)` on all pairs of subsets of six keys. Check a
missing source key before calling Boost. Compare every single transfer
and a whole-source merge independently for each starting pair. Record
owner identity, conflict retention, size and destruction in key order.
Test distinct native hash and probing specializations against Dict.

### Unordered pointer timing procedure

Run [pointer_hash.mojo](../benchmarks/pointer_hash.mojo) and the
[Boost control](#unordered-pointer-owners) as in the
[common procedure](f-series/verification.md). For each n in 7, 65,
4099 and 65539, build two initially empty maps of 64-bit keys and
owned 64-bit integers. Insert (i, i) in source for 0 ≤ i < n and
(i, i + n) in destination when i is divisible by three. Hash k by
multiplying k (modes 0–3) or floor(k/8) (10–13) by
11400714819323198485 modulo 2⁶⁴. Use widths 1, 16 and 64.
All inputs are deterministic.

Stage 0 includes allocation, construction and growth. Stage 1 reads
keys 17i mod n and tests absence of the same keys plus n. Stage 2
merges into the destination, leaving conflicts in the source.
Stage 3 extracts and drops all destination owners in key order.
Source cleanup occurs outside timing. Consume results with multiply
by 257 and add modulo 2⁶⁴, including the moved count in stage 2.
Check both final sizes and count. Average max(2, 4096 div n)
repetitions per sample. For allocation counts keep the two smaller
sizes and one sample, varying repetitions from one to two.

## Program options extensions

Use [Boost.ProgramOptions](https://github.com/boostorg/program_options/tree/237118d52d75c3c48fe9c9e5eb913c421c3e55da)
at `237118d52d75c3c48fe9c9e5eb913c421c3e55da` from the December HEAD
snapshot, Boost Software License 1.0. Under `include/boost/program_options`
read `positional_options.hpp`, `cmdline.hpp`, `value_semantic.hpp`
and `variables_map.hpp`. Compile the sources from `build/Jamfile.v2`
except WinMain. Under `src` these are `cmdline.cpp`, `config_file.cpp`,
`options_description.cpp`, `parsers.cpp`, `variables_map.cpp`,
`value_semantic.cpp`, `positional_options.cpp`, `utf8_codecvt_facet.cpp`,
`convert.cpp` and `split.cpp`. Apply the [common flags](f-series/verification.md)
plus `-DBOOST_PROGRAM_OPTIONS_NO_LIB=1` and link the objects in a static
archive. No Boost code is linked into Mojo.

F329 uses exact Unix spelling without guessing. Declare composing
`items,I`, `rest` and `output,o`, then bind one to three positional
arguments to items. Either accept no more or accept the remainder
as rest. Interleave attached named options and unlabelled text before
a terminator, then include dash-prefixed literals. Compare canonical
names and values in encounter order or rejection of excess arguments.
Check the precise argument index, original spellings and precedence in
native tests. The pinned `std.sys.argv` provides tokens without this
binding layer. Use independently assembled lists as the model.
For the exact 6,144 cases, take four successive two-bit fields from
the low end of each byte. Fields 0–3 select no prefix, `--items=`,
`-I` and `-o` for the decimal token index. Append `--` and zero
through three tokens `-I0`, `-I1`, `-I2` in order.

F330 declares `level,l` as a string with default `none` and implicit
value `auto`, `quiet,q` as a switch and `file` as all remaining
positionals. Use exact Unix names. Enumerate four-token words over
`--level`, `-l`, `--level=3`, `-l5`, `-q`, `text`, `--` and
`--quiet`. Compare successful values, default status, positional
order and rejection of repeated winning scalars or flags. Exercise
negative numbers, empty values, composing options and config priority
independently in native tests.

For F330 compare the parsed occurrence stream separately, expanding
a bare level to auto and a switch to 1. All 4,096 streams agreed.
Resolution agreed on 1,380 accepted and 2,212 rejected inputs. In
504 other cases Boost accepted a repeated level ending with a bare
occurrence. Its `typed_value::xparse` in
`include/boost/program_options/detail/value_semantic.hpp` assigns
the implicit value directly, bypassing normal duplicate validation.
Kiln consistently applies the F096 repetition rule to all scalars.
Retain the raw resolution difference and test both spellings in Mojo.

F331 compares four compile-time policies with ProgramOptions
`command_line_style` flags in `cmdline.hpp`. The default matches
`unix_style` without `allow_guessing`. Guessing enables it. Long-only
uses just `allow_long`, `long_allow_adjacent` and `long_allow_next`.
Slash adds `allow_short`, `allow_slash_for_short`, `short_allow_adjacent`
and `short_allow_next` to long-only. Declare `verbose,v`, `verify,x`
and `quiet,q` as switches and `jobs,j` as a value. Compare ordered
canonical occurrences or rejection for every triple over twelve
tokens. Pass no positional description. Test the exact reason for
ambiguous and malformed arguments separately in Mojo.
The twelve tokens are `--ve`, `--verbose`, `--verb`, `--jobs=3`,
`-v`, `-qv`, `-j3`, `/v`, `/j4`, `/qv`, `--` and `text`.
All 6,912 outcomes agreed, including the terminator and disabled
prefixes.

F332 compares `typed_value::notifier` through `store` and `notify`
with a native batch in the same lexical key order. Declare
`jobs` as a signed 32-bit integer defaulting to 2 with implicit 4,
`levels` as a composing integer vector and `quiet` as a switch.
Use CLI before config. Vary explicit, implicit and absent jobs,
switch presence, up to three explicit levels, a possible configuration
level and a malformed value. Fold the number, order and values of
callbacks and require zero notifications on conversion failure.
Mojo additionally checks the exact failed occurrence, caller-selected
order, repeated bindings, default metadata and converter call count.

### Option style timing procedure

Use the F331 ProgramOptions styles and declarations for composing
`levels,L` as a signed 32-bit vector plus unused scalar `other,o`.
Prebuild schema and arguments for 1, 17, 257 and 2,049 occurrences
with decimal value `(17*i+3)%1009`. Modes 0–2 parse `--levels=`,
`--lev=` and `/L` respectively in exact, guessing and slash styles.
Consume the occurrence count and fold all raw argument lengths in
order with multiplier 257. Mode 3 uses exact arguments, includes
resolution, typed conversion, notification and destruction, and
folds the integers in the callback instead. Compare Kiln converter
widths 1, 16 and 32 with one Boost control. All folds wrap in
64 bits. Use `benchmarks/option_styles.mojo` and an external
`command_line_parser` driver linked as above. Each sample repeats
`max(2,1024//n)` times. For allocation probes use n=17 and one
retained sample per case with one then two repetitions.

## Graphviz input

Use [Boost.Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd)
at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd` and
[Boost.Regex](https://github.com/boostorg/regex/tree/a640597d6e118bf76ca2067b629fa1336f58409a)
at `a640597d6e118bf76ca2067b629fa1336f58409a` from
[Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43),
all Boost Software License 1.0. Compile Graph's
`src/read_graphviz_new.cpp` once per external driver using
`include/boost/graph/{graphviz,detail/read_graphviz_new}.hpp` and
Regex's `include/boost/regex.hpp`. See the [common procedure](f-series/verification.md).
Use [DOT syntax](https://graphviz.org/doc/info/lang.html) as the
language reference. The pinned standard library provides borrowed
UTF-8 byte slices, owned strings and dictionaries. It has no DOT reader.

For F333 include the implementation in the comparison translation unit
to use `read_graphviz_detail::tokenizer::get_token` directly. Compare
normalized values and kinds through EOF over all three-token inputs
from sixteen lexemes separated by comments. Cover case-folded keywords,
quoted keywords, concatenation, identifiers, numbers and punctuation.
Test extended UTF-8 bare identifiers, invalid input and exact byte
positions in Mojo. Boost's default regex character classes are
locale dependent.

For F334 use `read_graphviz_detail::parse_graphviz_from_string` on
nested anonymous subgraphs. Compare node snapshots and edge defaults
on creation, including redefinitions, inherited keys, local overrides
and restoration. Exercise root assignments separately in the full
reader. Require explicit equals in Kiln even where Boost accepts a
bare attribute and supplies true. Use pinned Dict copies as a second
model without the rollback log.
Enumerate all four choices of settings independently over a list
of eight possibilities. They are no edit, node x=a, node x=b and
y=m, node y=n, edge x=u, edge y=v, node x=c then x=d and edge x=t,
and node y=q with edge x=j and y=p. Apply at the root, in a child,
in a grandchild and again at the root. Record an arc on two new
nodes after each change and after leaving the grandchild. All 4,096
sequences agreed on x and y for each source and arc.

For F335 compare ordinary graph and digraph chains through Boost's
`parse_graphviz_from_string`. Compare node identity by name because
Boost's node table is sorted. Check edge order, attributes, loops
and duplicates. Strict mode is tested separately against the
[DOT language](https://graphviz.org/doc/info/lang.html). Boost's
`do_edge` suppresses loops, checks only an ordered pair even when
undirected and discards later explicit attributes for duplicates.
Kiln updates a single connection in that case.
For each orientation use every seven-name chain over a, b and c.
Set node x=q, edge y=w and chain z=b. Check the distinct node count
and each edge's source name, target name, source x and edge y and z.
All 4,374 chains agreed.

The sixteen F333 lexemes in order are `StRiCt`, `GRAPH`, `digraph`,
`nOdE`, `Edge`, `subgraph`, `N7`, `-2.`, `.5`, `"node"`,
`"x" + "y"`, `"a\\"b"`, `{`, `}`, `--` and `->`. Separate the
first two terms by a block comment and the last two by a line comment
and LF. All 4,096 token sequences agreed.

For F336 compare the full reader with Boost's parser result on
ordinary graph and digraph documents. Use single assignments, node
and edge settings, node statements, repeated edges, nested defaults,
loops and two-edge chains. Normalize by node name and edge order,
retaining root attributes. Check strict updates, exact error offsets,
very deep blocks and [writer](graphviz.md) round trips in native tests.
Enumerate all four-statement words for both orientations. The
alphabet is `x=g`, `node [x=q]`, `edge [x=z]`, `a [x=b]`, `a->b`,
`b->a->b [x=c]`, `{ node [x=t]; c->a; }` and `a->a`. Replace
arrows with double dashes when undirected. Compare x on the root,
each existing node in a,b,c order, and all edges with named
endpoints. All 8,192 documents agreed.

### Graphviz input timing procedure

Run [read_graphviz.mojo](../benchmarks/read_graphviz.mojo) and a
Boost driver using the two entry points above. Prebuild input for
n in 7, 65, 257 and 4,099. In modes 0 and 1 tokenize one quoted
string containing n copies of a with every 97th or fifth character
respectively replaced by an escaped double quote. Include cursor
construction and sum normalized bytes. In modes 2 and 3 parse a
digraph G with n arcs from i to (i+1) mod n in numeric order,
one statement per edge. Mode 3 adds a label of 129 copies of a
per edge. Fold endpoint name lengths and any label length into
the vertex count in edge order, multiplying by 257 and adding
each length modulo 2⁶⁴. Include result destruction. Use native
widths 1, 16, 32 and 64. Use max(2,4096 div n) repetitions for
tokenization and max(2,128 div n) for complete graphs. For the
allocation probe use n=7, sampling once with one then two repetitions.

## JSON Patch comparisons

Use the [F233 Boost.JSON and Charconv revisions, Boost Software
License 1.0 and external driver procedure](#boostjson-document-edits).
Read JSON's `include/boost/json/{value.hpp,impl/value.ipp,object.hpp}`
and `boost/json/{parse,serialize}.hpp` for the shared operations.
Use [RFC 6902](https://www.rfc-editor.org/rfc/rfc6902.html) and
[RFC 6901](https://www.rfc-editor.org/rfc/rfc6901.html) for the patch
and plain pointer semantics. Boost has no identified native patch
runner in this snapshot. Compare shared primitives by composition.
Pinned Mojo offers List and Dict equality on corresponding flat
values. It has no matching document patch or lossless decimal API.

F337 compares `boost::json::value::operator==` for strings, booleans,
null, arrays and objects with unique names and small integer numbers.
Boost distinguishes an integer from a stored double, and a double may
collapse distinct decimal spellings. Test mathematical equality beyond
this common domain independently with integer scaling and decimal
carry chains. Exercise preserved duplicate keys separately in Mojo.
Use nine base values `null`, `false`, `true`, `0`, `-7`, `"a"`,
`[]`, `{}` and `{"q":[3,0]}`. For each ordered pair also include
the two-element array and the object with names a and b in both
member orders. All 63,504 pairwise results agreed.

For F338 compare a guard before and after a replacement using
Boost `value::at_pointer` and `operator==` in the F337 shared domain.
Check command index, guard outcome and unchanged original input on
failure. Validate missing names, ambiguous subtrees and exact decimal
semantics separately in Mojo.
For each n from 1 through 64 use an object with member a/b holding
the array 0 through n−1. For each k test element k through `/a~1b/k`,
replace it by k+10 and test again. Independently increment each
expected value by zero or one. Return the original element upon
failure. All 8,320 outcomes agreed.

F339 uses Boost.JSON parse, object lookup, value copying, pointer
lookup, array insertion and removal to interpret a common six-command
patch. Compare final compact bytes and first failure index for a
malformed required field. Boost's value parser can collapse duplicate
keys, so test repeated fields and exact byte diagnostics separately
in Mojo using the preserving document policy.
For n from 1 through 64 start with a single member a containing
integers 0 through n−1. For each k test element k, append an object
with member k storing k, copy the new object to /b, move element k
to /c, replace /b/k with −7 and remove /a/0. Try the intact plan
and six variants omitting the path at each respective position.
All 14,560 comparisons agreed on index and resulting bytes.

For F340 compare compact wire bytes with Boost.JSON serialization
of equivalent operation arrays constructed in the same member order.
Generate valid escaped pointers and all six operation kinds. Compare
exact bytes only where the serializers share escaping and number
spelling. Native tests sweep output capacities and reapply decoded
plans, including nonstandard exponent sizes and escaped control bytes.
For each pad length from 0 through 256 append one of a, ~1, ~0,
tab, double quote, backslash, α or LF to a slash and that many k
characters. At this pointer test the array [pad,true,null], copy
from it to /b, move from /c to it and remove it last. After the test
add an object with member k equal to the suffix at /a/-. Before the
removal replace /b/k with that suffix. Compare serialization only.
All 2,056 plans agreed byte for byte.

### JSON Patch timing procedure

Run [json_patch.mojo](../benchmarks/json_patch.mojo) and the
[F337 Boost.JSON control](#json-patch-comparisons) using the
[shared procedure](f-series/verification.md). For n = 1, 17, 257,
4,099, prepare an array of n objects with v=i and t=true in that
order. Mode 0 compares the array with a copy reversing only member
order. Mode 1 applies n successful guards at /i/v, returning a
detached copy. Compare with Boost pointer tests and one final copy.
Consume the equality result and final array length respectively.
Mode 2 parses the prebuilt compact guard plan into detached commands.
In Boost read op, check path syntax and copy the path and value
into a vector of guards. Starting with the command count fold the
path lengths by multiplying by 257 and adding modulo 2⁶⁴.

For modes 3 and 4 prebuild n removals. Each path is a slash, 26
copies of a five-character block and the decimal index. Use five
letters a for mode 3, replacing each fifth letter by a double quote
for mode 4. Check pointer syntax and serialize. Consume the byte
length and keep the result live. Boost constructs an array of
objects from the prepared paths before serializing within the
timed interval. The native encoder emits from the plan directly.
Use native widths 1, 16, 32, 64. Each sample averages max(2,512 div n)
runs. The reduced allocation probe uses n=17 and one sample with
one then two repetitions.

## Windows lexical paths

Use [Boost.Filesystem](https://github.com/boostorg/filesystem/tree/3caed883713842f40299884e2940b61ee4f7b393)
at `3caed883713842f40299884e2940b61ee4f7b393` from
[Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43),
Boost Software License 1.0. Read `include/boost/filesystem/path.hpp`,
`include/boost/filesystem/config.hpp`, `src/path.cpp`,
`src/windows/common.hpp` and `test/path_unit_test.cpp`. Use v4 semantics.
The pinned stdlib `std.pathlib.Path` and `std.os.path` use the host's
separator. Compare common relative slash paths in native tests.

The [Linux builds](f-series/verification.md) run a lexical-only
comparison harness, without Windows file operations. In one translation
unit include boost/config.hpp. Set BOOST_FILESYSTEM_VERSION=4,
BOOST_FILESYSTEM_ALLOW_SYSTEM_API_MISMATCH=2, BOOST_FILESYSTEM_SINGLE_THREADED,
BOOST_FILESYSTEM_NO_LIB and BOOST_FILESYSTEM_USE_UTF8_CODECVT_FACET.
Define BOOST_WINDOWS only around boost/filesystem/config.hpp.
In the original namespace include the declarations of colon, questionmark
and is_letter from src/windows/common.hpp. Define its include guard
to omit the remaining Win32 handle and status dependencies. Include
src/path.cpp unchanged. Use function and data sections and linker
garbage collection to exclude unused locale conversion and platform
code. Check wide native characters and a preferred backslash at compile
time. Construct paths from wide strings, without narrow conversions.
This exercises the actual Boost lexical algorithms on Linux with
32-bit wchar_t. Restrict exact comparison to ASCII. Check non-ASCII
data separately in Mojo. No Windows runtime or ABI validation is implied.

F341 compares original spelling, root name including server and share,
root directory, relative path and absolute flag. Test both separator
styles, drive-relative paths, device prefixes and redundant separators.
Boost treats a bare share as a root name without a root directory.
Generate 27 possible starts (empty, 1–3 separators, drives, names,
devices and NT/UNC prefixes) followed by two independently selected
tails from 17 short strings including dot names, folders and separator
runs. Compare all 7,803 observations, including repeated spellings.

F342 repeats the 7,803 inputs and compares the complete iterator
output. Boost iterates the directory as a generic slash. Replace
that one element with its source spelling from root_directory()
for comparison to the native borrowed span. Include empty final
components. Check all seven widths and owner invalidation in Mojo.

F343 uses the 27 starts and first 17 tails as left operands with
20 right operands including empty strings, drive-relative suffixes,
rooted drives and complete network shares. Compare all 9,180
concatenations to the native spelling from Boost's path slash
operator. Test left-operand borrows and invalid NUL separately.

F344 compares the original spelling and lexically_normal output.
Add eight tails with explicit cancellation, trailing dots, repeated
parents or redundant separators to the original 17 on both axes.
Compare all 16,875 rows, including imperfect roots and the residual
separator following a surviving parent.

## Windows path timing procedure

Use the [Windows lexical harness](#windows-lexical-paths) with
[the common settings](f-series/verification.md) and
[windows_path.mojo](../benchmarks/windows_path.mojo). Construct a
drive-rooted path outside the timed interval with n copies of
`a/../b\./` (dense) or 131 letters q followed by slash (sparse),
then the name tail. Test n of 1, 17, 257 and 4,099. Modes 0 and 1
iterate dense and sparse paths, folding each component length in
base 257. Modes 2 and 3 build, consume and drop a normalized path,
returning its length. Both keep the input observable each time.
Use widths 1, 16, 32 and 64 and Boost v4 iterator or lexically_normal
on wide paths. ASCII yields matching lengths despite different
element widths and ownership. Each sample uses max(2, 4096 div n)
operations. For native allocation counts keep n of 17 and 257,
one sample at one then two repetitions.

## Multi-column zip comparisons

Use the [same Boost.Iterator and Range revisions and license](#boost-zip-and-traversal-adapters)
and [Tuple](https://github.com/boostorg/tuple/tree/704830d883825357a83e49a2aed2a07e734a74bb)
at `704830d883825357a83e49a2aed2a07e734a74bb` under the Boost
Software License 1.0. Read Range's `include/boost/range/join.hpp`,
`combine.hpp` and `detail/combine_cxx11.hpp`, Iterator's
`include/boost/iterator/zip_iterator.hpp` and Tuple's
`include/boost/tuple/tuple.hpp`. Compile separately using the
[shared settings](f-series/verification.md). The pinned
`std.iter.zip` provides a common prefix for a compile-time arity. It has no
per-column padding. Use independently extended lists with it.

F345 joins each input with a repeated-fill range to the maximum
length and combines the three results. Compare every triple and
the length for each choice of n, m, k from 0 through 16. Use
values 19i, 5−i and i², fills −13, 97 and −8. No direct padded
triple adapter was identified.
The comparison covers 4,913 shapes and 60,112 output triples.

F346 compares a dynamic zip of four columns with Boost.Range combine
over four prefixes clipped to the shortest length. Compare heights,
all tuples and writes through them. Boost and the pinned stdlib
choose arity at compile time. Test varying arities, zero columns,
move-only writes and equal-length rejection in native fixtures.
For all 6,561 length vectors from 0 through 8 in each column use
values 100j+i at column j, position i. Use iterator_range_core.hpp
to clip runs. Replace each first-column cell with the corresponding
row sum. Compare every modified row and the complete first column.
Native tests also change a column's length between cell borrows.

F347 uses the F346 shapes, extending each column with a Boost.Range
join of missing values −1000−100j−i, then combining four ranges.
Compare every row. The harness computes the missing values before
zipping. Native event logs check the lazy policy's ordered calls,
which have no identified direct Boost counterpart.

F348 uses the F345 construction. Start at a chosen row, truncate to
a bounded output and compute 3a−b+2c. Compare written counts and
all slots including prefix and suffix guards. The output limit,
callbacks and resume index are harness logic. Use the scalar row
transform and direct index formulas as independent native models.
For each shape use starts zero, half the longest length rounded
down and the longest length itself. Capacities are 0, 1, 7, 8, 9
and 20. Compare the 88,434 pages including duplicate start choices
against native width eight. Initialize each output slot and both
outer guard slots to −9,999.

### Bounded triple timing procedure

Run [project_rows.mojo](../benchmarks/project_rows.mojo) and the
[separate Boost implementation](#multi-column-zip-comparisons)
with [common settings](f-series/verification.md). For n of 7, 65,
4,099, 65,539 and 1,048,583 use Int32 inputs at offsets 1, 3 and
5 with values 19i, 7i and 5i at physical index i. Fills are 13, 97
and 8. Mode 0 has three full columns. Mode 1 lengths are n, n div 3
and zero. Mode 2 lengths are n, n div 2 and n−3. Write the full
page except in mode 2 where start is n div 7 and capacity is
1 + n div 2. Use a preallocated output at offset one. Compute
3a−b+2c. Build views and fill ranges once and construct Boost zip
iterators over the joined ranges per call. Advance to the requested
start. Keep output live and consume count plus first, middle and
last results. Verify all cells separately before retained timing.

Use max(2,8192 div n) repetitions. Rotate native scalar callback
(width label 0), independent widths 1, 4, 8, 16, 32 and 64 by one
place per sample. For native allocation probes take sizes 65 and
4,099 and one sample at one then two repetitions.

## Joining continuous interval sets

Use [Boost.ICL](https://github.com/boostorg/icl/tree/7de3f55655984e22f843238f7bd795fea3a5e08d)
at `7de3f55655984e22f843238f7bd795fea3a5e08d`, Boost Software
License 1.0, with the [continuous domain and pinned superproject](#boosticl-continuous-interval-bounds).
Read `include/boost/icl/interval_set.hpp`, `interval_base_set.hpp`,
`continuous_interval.hpp`, `concept/interval.hpp` and
`concept/interval_set.hpp`. Compile the comparison separately with
[shared settings](f-series/verification.md). Use interval_set of
double on even integer coordinates. The pinned stdlib Interval
covers ordered half-open ranges. Its IntervalTree retains distinct
records. Test shared point coverage directly and use endpoint
and gap bits to model all boundary choices and canonical runs.

F349 adds each pair of intervals from the F253 fixture with
coordinates twice −4 through 4, including every bound policy and
reversed intervals. Compare the number of segments, both endpoints
and inclusion flags for all segments in order.
All 104,976 pairwise unions agreed on the complete segmentation.

F350 builds pairs as for F349, then subtracts a third interval
using Boost.ICL operator minus-equals. Choose all three
intervals independently from the 36 possibilities with endpoints
twice −1, 0 or 1 and four bound choices. Compare canonical segments,
including point residues. Use longer mixed edit sequences in Mojo.
All 46,656 add, add and subtract cases agreed.

F351 uses set intersection from `concept/interval_associator.hpp`.
Using the F349 fixture in lexicographic lower, upper and policy
order (open, right-open, left-open, closed), build 324 sets.
For zero-based index i add intervals numbered i and (73i+43) mod 324,
then remove (211i+31) mod 324. Compare the ordered components for
each pair of sets with the result of Boost operator ampersand.
All 104,976 pairwise set intersections agreed.

F352 uses the F351 sets. For each, compare membership at every
integer from −9 through 9 and coverage of all 324 fixture intervals
with Boost.ICL contains. Native tests cover widths through 64,
larger sets, unaligned tails, signed zero, infinities and NaN points.
All 111,132 point and interval decisions agreed.

### Continuous set timing procedure

Run [continuous_sets.mojo](../benchmarks/continuous_sets.mojo) and
the [ICL control](#joining-continuous-interval-sets) with
[shared settings](f-series/verification.md). Use Float64 intervals
with endpoints 4i and 4i+3, cycling open, right-open, left-open,
closed from i=0. For n of 7, 65, 257 and 4,099, time ascending
construction (mode 0), copying then subtracting the open interval
from n to 3n (mode 1), and intersecting with an otherwise identical
set shifted up by two (mode 2). Consume the component count and
destroy the result. Use max(2,512 div n) repetitions.

For membership prebuild k of 1, 4, 8, 9, 65 and 1,024 components
(mode 10+k). Use n of 7, 65, 4,099 and 65,539 points at offset one
with value (7919i) mod (4k+1) for physical index i. Consume the hit
count from widths 1, 4, 8, 16 and Boost.ICL scalar lookup. For
more than eight components all native specializations use binary
search. Use max(2,8192 div n) repetitions. For native allocation
probes use sizes 65 and 257 for every mode, one sample and one
then two repetitions.

## Tuple sequence control procedures

Use [Boost.Fusion](https://github.com/boostorg/fusion/tree/017a8399fd62e81cf11ecea8c4063d055088458e)
at `017a8399fd62e81cf11ecea8c4063d055088458e`, Boost Software
License 1.0, with the [existing Boost HEAD and tuple fixture](#boosthof-and-fusion-tuple-calls).
Read `include/boost/fusion/view/iterator_range/iterator_range.hpp`,
`iterator/advance.hpp`, `container/vector/convert.hpp`,
`view/joint_view/joint_view.hpp`, `algorithm/transformation/join.hpp`,
`algorithm/transformation/zip.hpp` and
`algorithm/iteration/{for_each,fold}.hpp`. Use the separate
[build and timing procedure](f-series/verification.md).

F353 compares values and order with conversion of a Fusion iterator
range to a vector. Take each of the 65,536 triples (a,b,c) in the
fixture. Compare all ten contiguous half-open slices, including
four empty slices. Use ordinary values in the external control.
Native tests compare field types to stdlib TypeList.Slice and
check destruction of omitted and returned move-only fields.
All 655,360 slices agreed on length and contents.

F354 splits the triple into a two-field prefix and one-field
suffix. Compare length and every field with Fusion join and
for_each. Join in both orders, double the prefix, prepend an
empty tuple to the suffix, append one to the prefix and join
two empty tuples. All 393,216 records matched. Also compare
with consuming Tuple.concat on fresh copies in native tests.

F355 pairs each triple with its one-field cyclic left rotation.
Use Fusion zip and for_each. Starting at zero, update a checksum
as 17 times the old value plus 257 times the first field plus the
second. Throw after position zero, one or two or finish normally.
All 262,144 call counts and ordered prefix checksums agreed.

F356 folds the F353 triples from 3 with s ← 17s − x. Compare
Fusion fold with fixed integer state and with signed widths
16, 32, 64 and a final machine integer in Mojo. Use short, int,
long and long long in the C++ control. All 65,536 pairs of
results agreed. Native tests cover ownership and error paths.

### Tuple sequence timing procedure

Run [tuple_sequences.mojo](../benchmarks/tuple_sequences.mojo)
and an independent [Fusion control](#tuple-sequence-control-procedures)
with the [shared settings](f-series/verification.md). For n of
1, 17, 257, 4,099 and 65,539 prebuild n records. Start x at
20261230. Before each record update x to 6364136223846793005x
plus 1442695040888963407 modulo 2⁶⁴. Use the low 8 bits of x
shifted right 48, the low 16 of x shifted right 32, the low 32 of x,
and x itself. Store unsigned fields at these widths.

Score fields in order from 3 with s ← 17s + field modulo 2⁶⁴.
Mode 0 reads four fields directly. Mode 1 materializes a slice of
the middle pair with Fusion iterator_range and as_vector as control.
Modes 2 and 3 use a record stored as two pairs. Mode 2 joins the
pairs for a direct call (Fusion join and functional/invocation/invoke.hpp).
Mode 3 visits both pairs in lockstep (zip and for_each), scoring
the first from 3 and the second from 0, then combining as 289
times the former plus the latter. Modes 4 and 5 fold with fixed
64-bit state and with 8, 16, 32, 64 and 64-bit state respectively.
All intermediate values before the final field fit the chosen
widths. Accumulate record scores into a trace from zero as 65599
times the trace plus the score modulo 2⁶⁴. Use max(1,16384 div n)
repetitions. Probe native aligned allocations separately for 17
and 257 records with one sample and one then two repetitions.

## Rearming and checked resource comparisons

Use [Boost.Scope](https://github.com/boostorg/scope/tree/57db3d715e86a29a7f7ae83f16d4ae39a91b00cc)
at `57db3d715e86a29a7f7ae83f16d4ae39a91b00cc` under the
Boost Software License 1.0, with the [pinned superproject](f-series/verification.md).
See `include/boost/scope/{scope_exit,scope_success,scope_fail,exception_checker,unique_resource}.hpp`.
Use the [original action semantics](#boostscope-actions-and-resources).
On the pinned standard library compare explicit destruction with
`std.traits.deinitable.deinit` and check error exits with the testing
context managers. Neither supplies a rearmable action policy.

F357 starts an exit guard active, moves it and applies eight ternary
commands from the least significant digit of 0 through 6,560. Zero
leaves it alone, one disarms and two arms. Compare with Boost set_active
and active after each step. Finish by normal return or an escaping
error. Count calls and preserve the original error. Re-entry after a
completed block is a native extension tested separately.
All 13,122 flag histories, action counts and caught values agreed.

F358 nests exit, success and failure guards in that order. Use
every initial three-bit active mask. For each guard independently
leave it unchanged, disarm it or arm it. On both normal and error
returns append digits 1, 2, 3 respectively when each action fires,
then 4 on catching an error. All 432 ordered traces agreed.

F359 uses the F358 nesting and action digits. Try all masks for
initial activity and for the three predicates returning true.
Record predicate evaluations as 5, 6, 7 respectively. Compose
Boost scope_exit conditions with check_exception for the success
and failure cases so that the exit kind is checked first.
Supplying the user predicate alone to Boost scope_success would
replace its failure detector. Kiln retains the exit kind.
All 128 ordered predicate, action and catch traces agreed.

F360 starts empty and executes every seven-command sequence.
Use five alternatives at each one-based position i. Reset, release,
offer an empty candidate, offer −1 or offer i. Make each present
candidate with Boost make_unique_resource_checked using −1 as
invalid. When allocated, take its value, release it and reset the
target to that value. Compare the resource held after every step,
released values and cleanup order through destruction. This is a
composition, since reset alone destroys the previous resource
unconditionally. All 78,125 traces matched.

### Guard and replacement timing procedure

Run [scope_control.mojo](../benchmarks/scope_control.mojo) and
the [Scope control](#rearming-and-checked-resource-comparisons)
with the [shared settings](f-series/verification.md). For n of
7, 65, 257, 4,099 and 65,539 prebuild n values from the top 31
bits of the [F356 generator](#tuple-sequence-timing-procedure).
In modes 0–3 consume values whose low two bits are both set.
Compare a direct branch, an initially inactive exit guard armed
in the body, an exit guard with initial bit zero and predicate
bit one, and a disarmed guard conditionally rearmed then moved.
These modes include construction and destruction per event.

Mode 4 starts with an empty resource, offers a candidate per value
and finally resets to empty. Use absent, invalid −1, valid index,
valid index respectively for low two bits 0 to 3, with zero-based
indices. Use the F360 Boost composition. Accumulate delivered values
or cleaned tickets in order from zero by multiplying by 65599 and
adding the next value modulo 2⁶⁴. Use max(1,32768 div n) repetitions.
For native allocation probes use n of 65 and 257, one sample and
one then two repetitions.

## Comparator sampling controls

Use the [Boost.Sort sample fixture](#boostsort-sampling) and
[shared settings](f-series/verification.md) with Boost.Sort
[efabef7d89b81f6ce6bf84c143942d672b49dea1](https://github.com/boostorg/sort/tree/efabef7d89b81f6ce6bf84c143942d672b49dea1),
Boost Software License 1.0. Inspect the comparator paths in
`include/boost/sort/{sample_sort/sample_sort,spinsort/spinsort}.hpp`.
The milestones and internal bucket counts remain private.
Use explicit sampling and Boost spinsort as a control for those
operations. Native tests compare with stable insertion sort and
with the pinned stable stdlib comparator sort.

For F361 use lengths 0 through 128 and all four F297 input modes.
Tag each key with its zero-based position. Use 1, 2, 8, 17 and
129 requested buckets and oversampling factors 1 and 3. Order by
ascending key, descending key or ascending key modulo five. Compare
the number of buckets and each selected tag in order, preserving
the stable choice among equivalent values.
All 15,480 plans agreed on bucket count and every cut tag.

F362 uses the F361 fixture. Independently sort all tagged records
with spinsort, advance one cursor across the cuts for each record
in sorted order and assign the resulting bucket to its original
position. Compare the full histogram and all input-order labels.
All 15,480 plans agreed, including empty and repeated-cut buckets.

F363 uses the F362 labels. Apply stable spinsort by label to a
fresh copy of the original records for each plan. Compare cumulative
endpoints beginning at zero and the complete sequence of tags.
Discard the initial control run which sorted the input in place
across successive policies. With a fresh source, all 15,480 cases
agreed. Independently grouping the F362 labels gave the same traces.

F364 repeats the [F300 trace](#sample-sort-trace) with all three
F361 comparators and all four worker budgets. Check every ordered
pair for inversion and original position within a tie, then compare
key and position checksums with boost::sort::sample_sort. All 720
traces matched. For additional native stress use the F300
[worker checks](f-series/review-wave75.md), now with the static
comparator policy over tagged keys.

### Comparator timing procedure

Run [sample_sort_by.mojo](../benchmarks/sample_sort_by.mojo) and
the [Boost.Sort controls](#comparator-sampling-controls) with the
[shared settings](f-series/verification.md) on CPUs 0 through 3,
four separate physical cores on both hosts. Use the same
Boost superproject for [Boost.Range](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494)
at `7481e429b023655a6e77799d5f2cf4788145d494`, Boost Software
License 1.0, `include/boost/range/algorithm/lower_bound.hpp`.
Use tagged 64-bit integer fields with original zero-based indices.
For n of 17, 4,099, 65,539 and 262,147 use the upper 31 bits from
the [F356 generator](#tuple-sequence-timing-procedure).

Time descending order (mode 0), ascending key modulo five (mode 1)
and descending order after zeroing all except every 23rd key
starting at zero (mode 2). Compare pinned stable sort (label 0),
native worker budgets 1, 2 and 4 (labels 1, 2 and 4) and Boost.Sort
sample_sort for those budgets (labels −2, −3 and −4 respectively).
Neither implementation must use the entire budget. For every sort
and scatter prepare fresh copies outside timing. Afterwards check
every output field against the stable reference in Mojo, and order,
stability and key identity in C++. Consume a rolling checksum over
all source positions as in F300.

Use eight buckets, oversampling eight and descending order on
unmodified keys for modes 3 through 5. Time construction and
destruction including the checksum over cut indices (3), counting
against a prebuilt plan including the checksum over counts (4),
and stable grouping including production of offsets (5). Use the
F361 control for construction, Range lower_bound per input key for
counts and labels, then the F363 grouping control. Labels 1 and
−2 identify the native and Boost cases. Use the same rolling
checksum for cut and count arrays, summing these checksums over
repetitions. Use 64 repetitions for construction and max(1,8192 div n)
elsewhere. Probe native aligned allocations separately with one
sample and one then two repetitions for sizes 65 and 4,099 on CPU 3.

For F364 compare the original classification at `3ecb613` with
repeated-cut handling at `dbf0429`. Repeat the full protocol on
each revision. Then alternate the order of the two Mojo binaries
over four fresh process pairs. Run the second build of the Boost
control after each pair. Discard the first trio and use the same
two warmup and seven timed samples per process as before. The
[review](f-series/review-wave91.md) uses these paired results.
Both revisions agreed on all 720 Boost traces.

## Dynamic bitset growth and intersection

Use [Boost.DynamicBitset](https://github.com/boostorg/dynamic_bitset/tree/6e5931fef13f0da404c5066918ce89e4736b8842)
at `6e5931fef13f0da404c5066918ce89e4736b8842`, Boost Software
License 1.0, with the [pinned superproject and build settings](f-series/verification.md).
See `include/boost/dynamic_bitset/dynamic_bitset.hpp` and
`include/boost/dynamic_bitset/impl/dynamic_bitset.ipp`. Use
64-bit unsigned blocks. Bit zero is the first bit of block zero.
Compare fixed-size membership and equal-size intersections directly
to the pinned stdlib BitSet. Use List of Bool for changes of length.

For F365 start at each length 0 through 129 filled with either
Boolean value. Advance the [F356 generator](#tuple-sequence-timing-procedure)
from its seed for each case. Push the high bit 129 times. After each
push compare length, count, last bit and the rolling checksum of
numeric words from low to high, starting at zero and multiplying by
65599 then adding each word modulo 2⁶⁴.
All 33,540 post-push observations agreed.

F366 drains every F365 result to empty. Compare the returned
Boolean to the final bit read before Boost pop_back, then compare
the new length, count and word checksum. All 50,310 removals
agreed. Empty-pop rejection is a separate native check.

F367 starts with 0 through 129 one bits, appends 0 through 131
blocks from the F365 stream, and checks size, count, any and
the F365 checksum. For msb_first reverse each block with a C++
bit loop before Boost append. Use a range offset by one word,
native width eight and both orders. All 34,320 observations agreed.

F368 uses all pairs of lengths m, n from zero through 257. In
the first set keep indices congruent to one modulo three. In the
second keep every other position and every index at least m.
Compare intersects in each direction, repeat after setting the
second set's last bit if present and test the first set against
itself. All 66,564 five-decision traces agreed.

### Bit growth timing procedure

Run [bit_growth.mojo](../benchmarks/bit_growth.mojo) and the
[Boost.DynamicBitset control](#dynamic-bitset-growth-and-intersection)
with the [shared settings](f-series/verification.md). For n of 1,
17, 257, 4,099 and 65,539 words, use n consecutive F365 values
after one unused word. For construction consume the full result
through a compiler barrier and check the length followed by bits
at zero, half the length rounded down and the last position,
doubling and adding each bit. Include destruction. For draining,
prepare a separate packed copy per repetition before timing.
Multiply by 65599 and add each popped bit in order, starting at
zero modulo 2⁶⁴. Use max(1,2048 div n) repetitions for pushing
all bits low first (mode 0) and draining (1).

Append the whole word span to an empty owner (2) or to thirteen
ones (3, 4). Mode 4 uses msb_first. Compose Boost append with a
[Boost.Iterator](https://github.com/boostorg/iterator/tree/9340e6ebdf17e487faf990b9d2ec7abd6cbac180)
transform iterator from the same superproject at
`9340e6ebdf17e487faf990b9d2ec7abd6cbac180`, Boost Software
License 1.0, `include/boost/iterator/transform_iterator.hpp`.
Swap adjacent bits, pairs and nibbles within bytes and reverse
the eight bytes. Use max(2,65536 div n) repetitions.

Prebuild 64n−3 ones opposite a bitset 71 positions longer with
one bit set at index 64n−3. Check intersections after additionally
setting bit zero (5), the last shared bit (6) or neither (7).
Consume the Boolean. Use 65,536 repetitions for an immediate match
and max(4,262144 div n) otherwise. Sum results over repetitions
for every mode. Labels give native width or −2 for Boost. Test all
seven widths for modes 2–7. For native allocation probes use n of
17 and 257 and one sample at one then two repetitions.

Recheck the original F368 timings with ten alternating native and
Boost process pairs. Compare `896a477` with `ec6e3ec` using the
[F364 paired procedure](#comparator-timing-procedure) on CPU 3.
After a short four-trio comparison, repeat with ten trios and
discard the first, yielding 63 samples per variant. Use the same
inputs, warmup and repetitions in each run. See the [review](f-series/review-wave92.md).

## Graph copies and property transport

Use [Boost.Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd)
at `fca983ec9ddb07bfc89c8da391757e09ca95bdfd`, Boost Software
License 1.0, and the [pinned build setup](f-series/verification.md).
See `include/boost/graph/{adjacency_list,copy,filtered_graph,breadth_first_search}.hpp`.
Use a directed adjacency_list with vecS for rows and vertices.
Assign source-major IDs to original arcs, counting parallel entries
separately. Copy bundled original vertex and arc IDs. Compare the
new row order, both vertex maps and every original position. For
arbitrary relabeling, compose copy_graph with a permutation of the
copied vertex IDs. Boost's default insertion order alone does not
provide caller-selected dense labels.

F369 uses V=4 and all 512 low-nine-bit masks. For set bit i in
increasing order append (i mod 3, 2−floor(i/3)). When bit zero is
set, append another (0,2). Vertex 3 is always isolated. For each
of the 24 permutations of old vertices build the inverse labels
and compare the native result with a fresh Boost copy. All 12,288
traces agreed, including every degree, translated endpoint, copied
vertex ID, old-to-new entry and original arc position.

F370 uses the F369 graphs and all 65 repetition-free sequences
of zero through four vertices. For each sequence filter the graph
by vertex membership with filtered_graph and keep_all on edges,
then use copy_graph with vertex_copy and edge_copy for original
IDs. Permute the result to the selected order. All 33,280 traces
agreed. A separate native graph exposes 50 million arcs in an
omitted row and rejects attempted reads of those neighbors.

F371 uses each of the four possible sources in every F369 graph.
Use copy_component with explicit vertex_copy and edge_copy callbacks
to keep the original IDs. Take its copied vertex sequence in order,
without a permutation. All 2,048 traces agreed. With GCC 13.3 the
three-argument overload at this revision failed to instantiate
because copy.hpp line 549 names make_vertex_copier and
make_edge_copier without the detail namespace. The named-parameter
overload works with the original headers. See
`profiling/F371/amd/{trace,named}.build`.

For F372 repeat F371 with vertex property 31u+7 and arc property
101i+13 for original vertex u and original flat position i. Compare
explicit Boost copy callbacks with native dense width four. Then
keep only even vertex IDs and arc IDs divisible by three, encoding
missing properties as −1 in the traces. All 4,096 pairs of ordered
property lists agreed.

### Graph copy timing procedure

Run [graph_copy.mojo](../benchmarks/graph_copy.mojo) and the
[Boost.Graph controls](#graph-copies-and-property-transport)
with the [shared settings](f-series/verification.md). For n of 7,
65, 257, 4,099 and 65,539 vertices split at ceil(2n/3). Within
each part number vertices locally from zero. At each u append a
loop, two arcs to u+1 and one arc to 5u+3, reducing destinations
modulo the size of that part. Use 64-bit IDs, the dense F372
values and max(1,8192 div n) repetitions.

Prebuild CSR in Mojo and the bundled adjacency_list in C++. Time
relabeling by (2u+n−1) mod n on global IDs (mode 0), inducing
even vertices in descending order (1) and copying the reachable
graph from zero (2). Apply the F369–F371 Boost operations, then
pack their output into CSR with identical maps, including the
inverse and original arc positions. Include intermediate storage
and destruction. This measures the cost of the full composition.
Boost's intermediate adjacency_list adds work that Kiln avoids.
Consume the copy through a compiler barrier and a checksum over
the two output counts, the original IDs at the middle vertex and
arc, and the first destination of the middle vertex. Start at the
vertex count and multiply by 65599 then add each next field modulo
2⁶⁴. Use integer division rounding down for middle indices.

For mode 3 prebuild the reachable copy. Gather both dense arrays
in copy order into new lists, with widths 1, 2, 4, 8 and 16 and
a [Boost.PropertyMap](https://github.com/boostorg/property_map/tree/e50f16089854fe0a987f8b10d65c19e69021ff78)
control at `e50f16089854fe0a987f8b10d65c19e69021ff78` from the
same superproject, Boost Software License 1.0,
`include/boost/property_map/property_map.hpp`. Read through
make_iterator_property_map with a typed identity index. Keep both
results and combine the middle entries with the same multiplier.
Sum checksums over repetitions. Label Boost −2. Probe native
aligned calls with n of 65 and 257, one sample, and one then two
repetitions.

## Environment, command splitting and help controls

Use [Boost.ProgramOptions](https://github.com/boostorg/program_options/tree/237118d52d75c3c48fe9c9e5eb913c421c3e55da)
at `237118d52d75c3c48fe9c9e5eb913c421c3e55da`, Boost Software
License 1.0, with the [existing static build](#program-options-extensions).
Consult `include/boost/program_options/{parsers,environment_iterator,options_description}.hpp`
and `src/{parsers,split,options_description}.cpp`.

For parse_environment link the C++ driver with
`-Wl,--wrap=environ`. Supply a null-terminated vector of synthetic
name=value strings through the test symbol `__wrap_environ`.
Keep the process environment untouched. Use ASCII names with
prefix matching in the C locale. Compare the returned ordered
name and value sequence on known names. Boost defers schema
checks until storage. Check native unknown names, flag normalization
and positions separately. Use the pinned String startswith and
lower, dictionary lookups and explicit pair lists as native models.
The stdlib getenv reads a process value, outside this contract.

For F373 declare string values host, font_name, font-name and
ui.mode. Take five entries with replacement from `X_HOST=top`,
`X_HoSt=`, `X_FONT_NAME=a=b`, `X_FONT-NAME=x#y`, `X_uI.MoDe=abc`,
`x_HOST=no`, `X_=also` and `OTHER=none`. Use prefix `X_`. All
32,768 occurrence sequences agreed on size, names and values.

F374 uses the same five-entry inputs. Map X_HOST and x_HOST to
host, X_FONT_NAME and X_FONT-NAME to font-name and X_ to ui.mode.
Skip other names with a missing result or an empty string. Check
that each side calls the mapper exactly five times. All 32,768
traces agreed. Native failure tests check the exact visited prefix.

F375 compares the toggle policy with ProgramOptions split_unix
using its default separators, quotes and escape. See also
[Boost.Tokenizer](https://github.com/boostorg/tokenizer/tree/743082f58e964e7cef353a9678edaae055691ca0)
at `743082f58e964e7cef353a9678edaae055691ca0` from the same
snapshot, Boost Software License 1.0,
`include/boost/{tokenizer,token_functions}.hpp`. Its
escaped_list_separator uses a single quote-state bit and
ProgramOptions discards empty strings. The paired policy adds
matching delimiters, empty arguments and unclosed-quote errors.
Use stdlib String.split on plain space-separated text without
empty fields and independent fixtures for the additional grammar.

Generate all suffixes of length zero through six over a, space,
tab, single quote, double quote, backslash, n and x in that order.
Use the base-eight digits of k, least significant first, and
prepend k mod 67 copies of A. Compare rejection or word count,
each byte length and all non-prefix bytes at width sixteen.
All 299,593 toggle cases agreed. Separately test 4,096 escaped
round trips and malformed input positions across all widths.

For F376 use a quiet,q flag and host argument with descriptions
of 1 through 128 copies of a, a path,p argument with A B and a
verbose flag with Log. Print with column 24 and 5 through 40
description columns. ProgramOptions reserves the last byte in
options_description.cpp. An initial equal nominal width comparison
differed on wrapped lines. Pass 25 plus the description width to
Boost and 24 plus that width to Mojo for equal usable columns.
Compare whole strings with LF represented by a vertical bar.
All 4,608 adjusted outputs agreed. Check Unicode, space folding,
narrow layouts and implicit values separately against native
expectations. No claim of identical terminal or word wrapping
outside this common subset.

### Option source timing procedure

Follow [the paired protocol](f-series/verification.md) with
`benchmarks/option_sources.mojo` and the same static link and
environment wrapper. No random seed. Prepare 7, 65, 257 and 4099
items outside timing. Cycle APP_HOST, APP_TAG, OTHER and APP_TAG
with decimal index followed by =abc as value. Declare composing
host and tag. In mode 0 strip APP_ and lowercase. In mode 1 map
APP_HOST to host and APP_TAG to tag, skipping other names. Use
prebuilt pairs in Mojo and the synthetic environ in Boost. Call
exact options_description::find on Boost results for validation.
Include the cost of splitting the environment entry in Boost.

Repeat `x' y'\ t ` for mode 2 or a single-quoted word of a–z,
0–9 and A–Z followed by a space for mode 3, once per item.
Use toggle splitting at powers of two from 1 through 64 against
split_unix. Mode 4 prints string arguments named opt followed by
decimal index, each described by Select a value. Include stream
construction and string extraction for Boost. Use 80 usable
columns and column 24 for descriptions.

Seed with result count, or zero for help. For names and values
in occurrence order, words in order, or the whole help string,
multiply by 65,599 and add byte length, then repeat that step for
each byte. Add results over max(1, floor(4096/n)) repetitions
modulo 2^64. Probe native aligned allocations separately with
one sample at 7 and 65 items and one then two repetitions.

## Projected pointer sets

Use [Boost.Pointer Container](https://github.com/boostorg/ptr_container/tree/43d147a4bd1c05a0e669698e2f6137e94eccfe32/include/boost/ptr_container)
at `43d147a4bd1c05a0e669698e2f6137e94eccfe32`, Boost Software
License 1.0, with [the pinned headers](f-series/verification.md).
See `ptr_unordered_set.hpp`, `ptr_set_adapter.hpp`,
`indirect_fun.hpp` and `detail/{associative,reversible}_ptr_container.hpp`.
Use ptr_unordered_set with indirect hash and equality on the same
field as the native projection. Boost hashes the pointee on demand.
Mojo caches the projected key. Require stable projections and compare
contents by key, never by bucket number or iteration order. Use
`std.collections.Set` for direct native comparisons of membership,
insertion and removal and a dictionary for first representatives.

For F377 take all seven-object streams with keys 0 through 3,
least significant two bits first. IDs are arrival indices. Hash
every key to the last bucket value (UInt64.max). Add each owner,
record the success mask, force rehash (137 buckets in Boost,
reserve 68 in Mojo at width 16) and read each retained identity
by key. Check address equality against the original owner,
destruction counts before and after dropping the set and total
size. All 16,384 traces agreed. Native negative compilation
checks that the set cannot lend mutable access to the payload.

For F378 repeat F377 with duplicate-preserving insertion. Native
insert returns a pending owner on a conflict. Boost's bare insert
destroys rejected objects. First use find and keep the original
unique_ptr outside the set on a hit. Retain every rejected owner
until after the set check. Compare also its ID and allocation
address at each failed insertion. All 16,384 traces agreed with
this composition. Separately test a native retry after editing
an immovable rejected object.

For F379 insert every subset of ten distinct keys in ascending
order using the F377 collision policy. Extract each key 0 through
10 from a fresh set, using Boost find and release(iterator).
Compare presence, address, ID, set size, remaining representatives
and destruction totals after dropping the extracted owner and
after dropping the set. All 11,264 traces agreed. Native tests
add distinct but equal key representations and verify the removal
of the original stored key, plus compile-time borrow invalidation.

For F380 choose two subsets of six keys independently. Use IDs
0–5 in the source and 6–11 in the destination. With F377 collisions
try a single transfer at each key and a bulk merge, starting
fresh for each. Compare Boost transfer(iterator, source) and
transfer(source) with native widths 16 and 1. Check both sets by
key, address, counts, identities moved and lifetime totals. All
28,672 traces agreed.

Also index objects first by ID and then by group (i times skew
plus one modulo five). For each n from 1 to 9, each subset of
0 to n−1 and each skew 0 through 4, transfer to the second index
in decreasing ID order, record successes, read all group winners
and transfer back in increasing group order. Boost uses separate
indirect hash and equality types over numeric fields. Mojo uses
Int and decimal String keys. All 5,110 traces agreed.

### Projected pointer set timing procedure

Run [pointer_hash_set.mojo](../benchmarks/pointer_hash_set.mojo)
and the [same Boost controls](#projected-pointer-sets) with
[shared settings](f-series/verification.md). For n of 7, 65,
4,099 and 65,539 use IDs i in increasing order and team floor(i/4).
Use 64-bit fields, multiply keys by 11400714819323198485 modulo
2^64 and try widths 1, 8, 16, 32 and 64. Use max(1, floor(4096/n))
repetitions. Sum each result modulo 2^64. No random seed.

- Mode 0 includes allocating each object, inserting, reading
  count plus the team at floor(n/2) and destroying the set.
- Mode 1 reads a prebuilt ID index. For k=17i mod n, consume the
  team for k then presence of k+n. Roll values into a UInt64 by
  multiplying by 257 and adding the next value, starting at zero.
- Mode 2 transfers everything to an empty ID index with room for
  n and back, reading the middle team in between. Return the first
  count times 257 plus the team and second count.
- Mode 3 transfers by ID in ascending order to an empty team index
  sized for ceil(n/4), and back by team in ascending order. Roll
  the first sequence of success bits, then each winner ID and
  return success bit as in mode 1. Both paths reuse the indexes.
  Boost uses find and transfer(iterator, source) at each step.

Use Boost rehash for the reserved destinations. Internal bucket
counts differ. Count native aligned allocations separately for
7 and 65 items, one sample with one then two repetitions.

## Property tree sibling edits

Use [Boost.PropertyTree](https://github.com/boostorg/property_tree/tree/7a7b02b09d38c542ff84d10c14eafdabc21105f1)
at `7a7b02b09d38c542ff84d10c14eafdabc21105f1`, Boost Software
License 1.0, with [the pinned headers](f-series/verification.md).
See `include/boost/property_tree/{ptree.hpp,detail/ptree_implementation.hpp}`.
Use ptree with exact case-sensitive std::string keys and data.
Compare the sequential child view, including duplicate names and
subtrees. Its associative find order need not match sibling order.
Check first occurrence indexes, slot ownership, generation and
PropertyKind on the native side. Use pinned List.reverse, stable
sort and simple lists of position IDs as native models.

F381 visits every sequence of length zero through seven over the
names empty, B and a (least significant ternary digit first).
Add lengths 31, 32, 33, 65 and 129 with seeds k from 0 to 127.
For a long row start at x=k, take x mod 3 and set x to floor(x/3)
plus 7i+k at each zero-based position i. Store i as decimal data
and a z child with data 7i. Reverse the root row and compare the
size and each name, value and nested value with ptree::reverse.
All 3,920 traces agreed.

F382 sorts two fresh copies of each F381 row, one by ascending
name and one by descending data modulo five. The latter uses a
native sort key computed once per child. With the default name
sort and a comparator on the remainder alone in Boost, all 7,840
primary orders and permutations agreed. Tied entries appeared in
a different order on 3,892 name sorts and 640 remainder sorts.
Even two equal names can change places in Boost. Kiln preserves
the input order of ties in all rows. Boost uses the sequenced
index merge in [Boost.MultiIndex](https://github.com/boostorg/multi_index/tree/ba30d1e16e3623c4f17c6b4f089cadb68901fa35)
at `ba30d1e16e3623c4f17c6b4f089cadb68901fa35`, Boost Software
License 1.0, `include/boost/multi_index/{sequenced_index.hpp,detail/seq_index_ops.hpp}`.

For equivalent stable output pass an explicit secondary ascending
original index to each Boost comparator. All 7,840 complete rows
then agreed. Retain the direct and adjusted outputs in
`profiling/F382/amd/{trace,stable}.tar.gz` and the ordering checks
in `profiling/blue0/dec29/382-review`. Native failure injection
checks every projection position, the prefix of visible effects
and destruction of exactly the keys built before failure.

For F383 erase each of the names empty, B, a and A on independent
copies of every F381 input. Compare Boost erase(key) with
erase_children including the direct match count, complete surviving
sequence and each nested value. All 15,680 traces agreed. Native
fixtures also check every removal mask over eight siblings, slot
reuse, repeated index updates and a chain of 30,000 descendants.

F384 makes each F381 row a subtree with data section and a sibling
with the same incoming name. Copy the first subtree with the
ptree copy constructor or clone_subtree. Clear or drop the original
and compare root data and all nested fields. All 3,920 traces agreed.
The native suite additionally clones all 512 possible starting
positions in a tree built using the LCG in test_clone_subtree
and checks a 30,000-deep chain.

### Property edit timing procedure

Use [property_edits.mojo](../benchmarks/property_edits.mojo) and
the [same Boost controls](#property-tree-sibling-edits) with the
[shared settings](f-series/verification.md). For n of 7, 31, 32,
65, 257 and 4,099, give each row i a literal decimal name 7i mod 13,
data 100000+i and a child z with data i. For modes 10–13 prefix
each row name with 64 copies of x. No random seed. Each sample
uses max(1, floor(768/n)) repetitions.

Prepare one fresh copy per repetition before timing the edits.
Time reverse (0), stable name sort (1) and erasure of all rows
whose name is the prefix followed by 0 (2). For Boost sort use
the fixed-width data as the secondary ascending order, preserving
the input order of ties. Boost sorts its sequenced index. Mojo
sorts IDs and maintains first-match lookup. For mode 3 time
cloning from the prebuilt root and destroying each result. Modes
10–13 follow the same procedure with the longer keys.

Consume the edited object across a compiler barrier. Start with
the direct erase count (zero for other modes), multiply by 65599
and add child count. Repeat for each byte of a copy of the first
and last child data if present. Sum results modulo 2^64. Reduced
allocation runs use n of 7 and 32 with one sample and one then
two repetitions. Counts include building all fresh inputs.

## Extended byte regex syntax

Use [Boost.Regex](https://github.com/boostorg/regex/tree/a640597d6e118bf76ca2067b629fa1336f58409a)
at `a640597d6e118bf76ca2067b629fa1336f58409a`, Boost Software
License 1.0, with [the pinned headers](f-series/verification.md).
See `include/boost/regex/v5/{basic_regex_parser,regbase,perl_matcher_common,regex_match,regex_iterator}.hpp`.
Use C locale, byte strings and normal syntax. For complete
matches compare captures as in [F230](#boostregex-capture-groups),
including participation, offsets and whole match. For disjoint
outer hits use match_posix and match_single_line with explicit
byte bounds. The pinned string module covers literal find and
ASCII lowercase on plain inputs. For regular languages use
explicit membership tables and independent boundary predicates.

For F385 use all ternary words over a,b,c of lengths zero to
seven, least significant digit first. Compare complete matches
and captures for the following twelve expressions.

```text
(?:ab)                (?:(a)|b)+(?:c)?      a(?:bc|c)*
((?:a(b))+)           (?:(?:a|ab)c)?        (?:a(b?))*(c+)
(?:a|bc)(b|a)         (?:ab)?(b)(?:ca)*     ((?:ab|ba)*)(?:c|a)
(?:^a|b$)             (?:a*)(b*)(?:c+)      (?:(?:(a))(?:(b)))+
```

All 39,360 traces agreed. Native tests include the last captured
a, sibling numbers, nearest enclosing numbered parent, a raw
NUL alternative and 12,000 nested noncapturing groups.

For F386 take all words of lengths zero to six over a, underscore,
exclamation and NUL, least significant base-four digit first.
Compare every disjoint capture span with the Boost iterator for
these ten patterns.

```text
\b          \B          \b(\w+)\b           \b(a)\B     \B(a)\b
(\B)!(\b)   \b(\w)(?:!|\b)   \B(!+)\B   (\b)\w+(\b)   \B(.)\B
```

All 54,610 traces agreed. Native checks exercise every individual
byte, each absolute search start on short inputs and unaligned
long searches at both sides of vector boundaries. The predicate
uses the same ASCII word membership as the class escape.

For F387 use F386 enumeration with bytes a, A, B and exclamation.
Set icase in Boost and ignore_case in Mojo. Use these ten patterns.

```text
a      AB      (A+)(b*)     [^A]+       ([a-b]+)
(?:b|a)(A)?    \x41+        (\bA+)\b    [aB](!+)    (A)(?:B|!)*
```

All 54,610 disjoint capture traces agreed. Native checks compare
all 65,536 pairs of byte values with an independent folding table,
verify ranges and complements, and compare lowercase ASCII literal
search against the pinned string module across unaligned tails.

For F388 follow F385 with `state_limit=256` for Kiln and these
fifteen expressions. All 49,200 full-match and group traces agreed.

```text
a{2}                ab{0,2}c            (?:a|b){1,3}
(a){2,4}            ((a)|b){1,3}        (ab){2,}
(ab){0,}            (?:ab+){2,}         ((a|bb){1,2}c){1,2}
a{0,0}(b){1,2}      (a?){3}             [a-b]{2,3}c{0,1}
(a{0,2})(b{0,2})    ((a)b?){1,2}(c*)    ((?:a|bb){0,2})c
```

Also repeat F386 on these eleven expressions with the same limit.

```text
a{2,4}   (a){0,}   ((a_){1,2}){2,3}   (?:a{2,4}){2,3}
(a!){0,2}  ((?:a|_){1,2}!){0,2}  (a){0}(_){1,3}
(a_?){2,3}   (?:a|_){1,4}\b   (?:a|_){0}   (\x00){2,}
```

All 60,071 sequences of whole spans agreed with POSIX mode.
60,070 agreed including captures. On `a_a_a_` with the third
expression Boost chose [2,6) for the last outer group. Kiln's
[priority rule](regex-captures.md) consumes two pairs first
and leaves [4,6). Keep that case in the suite. Repeating without
match_posix gives the same [4,6) in Boost. Its ordinary iterator
also emits an empty match immediately after a nonempty one on
8,611 inputs. Removing only such adjacent empties in the ordinary
iterator makes all 60,071 traces identical for these patterns.
The native suite additionally checks independent greedy ranges,
budget and grammar errors, NUL and 0xff and nested copies.

### Regex syntax timing procedure

Run [regex_syntax](../benchmarks/regex_syntax.mojo) and the
[dual-host procedure](f-series/verification.md) with one CPU.
Use `\b(?:warn){1,2}\b` in normal single-line POSIX iteration,
enabling ASCII case folding and icase in the C locale for
modes 1–3. Mode 0 stays case sensitive. Use Kiln limit 64.
Compile and consume one plus the capture count separately
(modes 10 and 11). Reuse compiled expressions for disjoint
searches. Collect all half-open ranges in owned contiguous
storage before hashing both endpoints plus one in base 257
modulo 2^64. Offset input by one byte, fill with exclamation
marks and overlay eight bytes every 257 bytes (modes 0 and 1)
or nine bytes (mode 2), truncating at the end. Use lowercase
warnwarn for mode 0 and mixed WaRnWaRn otherwise. Leave mode 3
all misses. The driver fixes the four lengths and repetitions.
For debugger allocation counts keep lengths 17 and 257, one
retained sample and one then two repetitions in every mode.

For the SIMD case-folded literal change, run the seven expressions
and 130 offsets in [the sparse checks](../tests/test_regex_ignore_case.mojo)
with Boost icase and POSIX single-line iteration. All 910 lists of
ranges agreed. On each CPU compare optimized and original binaries
in four alternating pairs, dropping the first pair before computing
the 21-sample medians. Keep the same inputs and checksums as above.

## JSON Merge Patch

Use [RFC 7396](https://www.rfc-editor.org/rfc/rfc7396), section 2
and Appendix A. Use [Boost.JSON and Charconv](#boostjson-document-edits)
with those exact revisions, files, Boost Software License 1.0 and
isolated build settings. Boost.JSON at
`053d6ae58d5d593fa4fb9ab3194bb08b88d6a09a` has no identified
Merge Patch API. Compose `boost/json/{object,value,parse,serialize}.hpp`
only in the external control. Pinned Mojo has no document merge
function. Exercise List order and indexed lookups directly, with
separately parsed expectations and an independent flat model.

For F389 build a corpus starting with null, zero, false, the
string x, an empty array, [null], an empty object, {"a":null},
{"a":1} and {"q":[1],"z":null}. In that order of values, and
with outer keys a, ~/ and the empty name as the outer loop, add
all two-member objects whose first key has one of those values
and whose second key b has null, one or {"c":0}. Use all 10,000
ordered pairs. Copy the first value, recursively replace nonobject
patches, initialize missing objects with emplace_object, and
use stable_erase and keyed subscript for null and non-null
members respectively. Compare compact bytes including order.
All 10,000 agreed. The native tests also check 4,096 flat pair
combinations, decoded duplicate rejection, all fifteen Appendix A
examples and 12,000 nested updates.

For F390 use each corpus element as patch text with zero to
127 spaces before and LF and tab after. Parse it with Boost.JSON
and apply the same composition to {"a":1,"z":[2],"":true}.
Compare serialized bytes to the text overload. Compare error
locations separately with the pinned Kiln document parser on
every proper prefix of a nested UTF-8 input. Native tests also
exercise decoded duplicates, finite mode, unaligned spans and
source ambiguity.

All 12,800 F390 text outputs agreed. For F391 use the 100 F389
documents as an indexed list. For all source indices i and
first indices k, apply patches k, (17i+7k) mod 100 and (13k+23)
mod 100. In the Boost control edit the copied source three times
without skipping any step. Compare compact bytes with one native
plan call. All 10,000 agreed. Also compare 4,096 native sequences
with individual edits and verify validation of discarded prefixes,
source aliasing, empty plans and 20,000 changes to a single key.

F392 uses all F389 ordered pairs as source and target. On Boost
values generate a patch recursively. A nonobject is copied. For an
object, collect missing source names in source order using a null
value, skip members equal under Boost value equality, then insert
new or changed members in target order, descending into objects.
Fail on any new or changed null member. The native implementation
uses a bottom-up pass instead. Compare exact generated bytes and
reapply to verify value equality on both sides. All 5,700 generated
patches and 4,300 rejections agreed. Native tests exercise exact
numeric equality, first failing preorder position and depth 12,000.

### Merge patch timing procedure

Use the [shared procedure](f-series/verification.md) with
[json_merge.mojo](../benchmarks/json_merge.mojo) and the above
Boost composition. Construct n members keyed by k followed by
decimal i from 0 to n−1. Set each to [i,true], then append drop
with value true. Change each eighth member starting at zero to
[i,false], delete drop and add last with [0]. Hold the original
documents live and consume fresh results including destruction.

Measure one prepared patch (0), one compact text patch including
parsing (1), a three-step sequence adding stage with true then
removing stage and adding end with [0] (2), and patch generation
between the original and the first result (3). For mode 4 follow
the first patch by false and the original patch. The Boost sequence
edits one copy throughout. Kiln checks uniqueness and builds new
snapshots for the required suffix. Check generated patch equality
before timing. Keep the output live, then starting at the member
count fold the first and last key bytes and their child counts
in base 257 modulo 2^64. Use n in 1, 17, 257 and 4,099 and
max(1, floor(512/n)) repetitions. For native allocation runs use
1 and 17, one sample and one then two repetitions in each mode.

## Intrusive list order

Use [Boost.Intrusive](https://github.com/boostorg/intrusive/tree/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive)
at `de5924929620f34073ff21abe1ca0f84ba3bdb54` from the
[December HEAD checkout](#boostgraph-augmentation-and-clustering)
under Boost Software License 1.0. Read `list.hpp`,
`list_hook.hpp` and `circular_list_algorithms.hpp`. Compile as
for the earlier [treap](#intrusive-treap). Use two lists with
one safe member hook per record, stable backing storage and
constant-time sizes. Restrict comparisons to valid memberships.
The pinned stdlib has List.reverse, Deque.rotate and stable
sorting of copied indices. It lacks matching embedded hooks.

For F393 take each length n from 0 to 128. Alternate the lowest
and highest unused index, starting at zero. For each cut from
zero through n put the prefix and suffix into separate lists.
Reverse the first. Compare both sizes and every forward and
backward ID with Boost list::reverse. All 8,385 traces agreed.
Native tests also reverse a second hook independently, follow
reversals with splices and unlinks, and compare with List.reverse.

For F394 put every alternating sequence above in the first
list. For each n and each signed shift from −n through n,
call shift_forward for negative amounts and shift_backwards
otherwise, passing the magnitude. Compare both directions.
All 16,641 traces agreed. Compare signed rotations with the
pinned Deque on nonempty data with spare capacity. Check the
full Int range and empty lists against modular index arithmetic.

For F395 assign each record key ID modulo seven and enumerate
the same lengths and cuts. Put all IDs below the cut in the
first list, the rest in the second. Within a list insert in
increasing key then ID order. Merge the second into the first
with a strict key comparator. Both complete traversals and sizes
agreed in all 8,385 cases. The native oracle applies the pinned
`sort[stable=True]` to a concatenation of the original ID lists.
Also test a reverse ordering with move-only records and count
destructions, moves and comparisons. A compile probe checks that
a throwing comparison cannot be passed to merge.

F396 puts the alternating ID sequence in one list for all
129 lengths. For seeds s from zero through 63, use key
(i·(s+5)+31s) modulo (1+s) for ID i. Compare ascending stable
sort with list::sort. All 8,256 forward and reverse traces
agreed. Native tests compare all ternary key sequences of
length at most eight to the pinned stable sort, verify comparison
bounds for long runs and check a descending ordering on a
secondary hook with move-only payloads.

### Intrusive list order timing procedure

Run [intrusive_order](../benchmarks/intrusive_order.mojo) and the
[dual-host procedure](f-series/verification.md) with one CPU.
Both drivers use contiguous 32-byte records. Boost has 64-bit key
and ID plus two pointers. Kiln has an Int key, one group and two
neighbor indices. Reuse prepared storage. Rebuild memberships
before every timed edit. Keep the lists live across the timer
and restore the original
links outside the timed interval. Start the result at list size,
fold every ID plus one in traversal order with multiplier 257
and sum repetitions modulo 2^64. Traversal and cleanup are
outside timing. Each repetition includes a clock pair, which
limits interpretation on small inputs.

Use n in 7, 65, 257, 4,099 and 65,539. For each value use
max(1, floor(8192/n)) repetitions. Insert IDs 0 through n−1
in order and use key floor(ID/4) unless specified. Reverse
(0), rotate right floor(n/3) (1), merge odd IDs into even
IDs (2), and sort by key (3–6). Mode 3 sets keys to
(109i+floor(i/37)) modulo 257. Mode 4 is sorted. Prepend
instead of append for 5. Rotate as in mode 1 before timing
mode 6. Use Boost's safe member hooks and ascending comparisons.
Reduce to n of 7 and 257 for allocation counts, one retained
sample and one then two repetitions.

For the F396 monotone optimization add eight keys per length.
At logical position p use floor((n−1−p)/d) for each d from
one to eight. All 9,288 traces, including the original 8,256,
agreed. Alternate both Mojo binaries for four process pairs.
Drop the first pair before computing 21-sample medians. Keep
the original inputs, checksums and Boost control.

## Cartesian views

Use [Boost.Iterator](https://github.com/boostorg/iterator/tree/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator)
at `9340e6ebdf17e487faf990b9d2ec7abd6cbac180`,
[Boost.Range](https://github.com/boostorg/range/tree/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range)
at `7481e429b023655a6e77799d5f2cf4788145d494` and
[Boost.Tuple](https://github.com/boostorg/tuple/tree/704830d883825357a83e49a2aed2a07e734a74bb/include/boost/tuple)
at `704830d883825357a83e49a2aed2a07e734a74bb` from the
[December HEAD checkout](#boostgraph-augmentation-and-clustering).
All use the Boost Software License 1.0. Compose counting_iterator.hpp
and transform_iterator.hpp over flat integer positions with
iterator_range.hpp and tuple.hpp for borrowed cells. Dereference
an advanced iterator to avoid returning a reference to a temporary
through an indexed range proxy. No direct equivalent runtime
Cartesian view was identified in Boost.Range or the pinned stdlib.
Use nested loops over Span and compare addresses directly.

For F397 take every pair of lengths zero to 32. Offset the first
sequence of decimal index strings by one, the second sequence of
three times the index by two. Compute the tuple at each flat
position by quotient and remainder and compare all rows. All
1,089 traces agreed. Native checks include signed strides, move-only
owners and overflow arithmetic without fabricating invalid spans.

F398 visits valid coordinate pairs for those shapes in reverse
order. Form a Boost transform iterator advanced by the pair's
flat ordinal. Compare the iterator distance and the two referenced
addresses relative to each base with the Kiln ordinal and inverse
coordinates. All 278,784 cases agreed. Check invalid positions
natively, including empty factors. The last row of a 65,539-square
view exercises a position above 2^32 with linear backing storage.

For F399 enumerate all 1,331 triples of lengths from zero
through ten. Use decimal index strings from position zero,
signed integers equal to three times the index from position
one, and unsigned bytes equal to the index plus two from
position two. Borrow all three references in each Boost tuple.
Every ordered value trace agreed. Native tests additionally
check identity, mixed mutability, exact inverse coordinates and
a zero axis combined with otherwise overflowing sizes.

For F400 use outer UInt8 values 2, 5 and 8. In triples use
middle Int32 values −2, 5 and 11. Use inner Int16 values j−18
at length n for n from 0 to 65, with a one-cell offset. For
all page starts from zero to the full length and capacities
0, 1, 7, 16, 19 and 65, take the corresponding bounded subrange
of a Boost transform iterator. Compute three times the outer
value plus the inner, subtracting twice the middle for triples.
Compare count and ordered outputs at width 16. All 155,232
traces agreed. Native tests include all widths 1 to 64 by powers
of two, signed strides, typed conversions, guard cells and a
fallible ordered callback. A compile probe rejects width three.

### Cartesian page timing procedure

Use [cartesian.mojo](../benchmarks/cartesian.mojo) and the
[dual-host procedure](f-series/verification.md) with one CPU.
For UInt32 use outer values 2, 3, 7, 9, 13, 16 and 21 and
middle values 1, 8 and 19. For inner length n use storage
values 3i+1, 0 ≤ i ≤ 2n. Start at offset one. Use a unit
stride or reverse the stride-two sequence. Compute 17 times
the outer plus the inner, adding five times the middle in
triple modes. Use prepared views and a reused output span
offset by one. Fill full products of pairs (0 contiguous,
1 reversed) and triples (3 contiguous, 4 reversed). For mode
2 fill only n+5 contiguous pair results from position n−3.
Boost copies the corresponding transformed counting range.
Each driver checks all elements before timing. Retain the output
and fold the first, middle and last value in base 257 starting
at the written count. Use n of 7, 65, 257 and 4,099, widths
1, 4, 8, 16, 32 and 64 and max(2, floor(32768/count))
repetitions. Reduce to n of 7 and 65 for debugger allocation
counts, one sample and one then two repetitions.

### BiMap edits

Use [the two unordered sides](#boostbimap-two-unordered-sides) including
the linked repository, headers, Bimap `87f5f8105191fdd334cdfd20c680933f00ab2e24`
and MultiIndex `ba30d1e16e3623c4f17c6b4f089cadb68901fa35` from Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, Boost Software License 1.0.
Inspect the left and right map views and the pinned Dict and List.
Use signed 64-bit keys and constant hash 17 on both sides. Unless
specified, seed (i,500−i) for 0 ≤ i < n. Compare outcomes, sizes
and both lookup directions over the full key universe after every edit.

- F401 uses n = 0…64. Probe i on the left or 500−i on the right,
  −1 ≤ i ≤ n, from a fresh map. Compose find, read both keys in
  left-right order and erase on a hit. Compare all 4,420 traces.
  Native tests separately check ownership and equivalent probes.
- F402 uses n = 0…16. Independently vary old left k, new left
  l and index r of new right 500−r from 0 to n. Compare 23,409
  left-view find and replace attempts including misses, unchanged
  rows and one- and two-sided conflicts. Probe n+1 possible keys
  in each direction after each attempt.
- F403 uses n = 0…32, both probes independently 0…n.
  Compose two finds and, for distinct hits, erase both and
  reinsert with partners exchanged. Include both boundary
  probes in the dump. Compare all 12,529 rows.
- F404 seeds the source as above, n = 0…32. Seed the destination
  with (i,500−((i+m) mod n)) for i from start to n exclusive by
  step. Vary start and m from 0 to 7, step from 1 to 8. Iterate
  source left keys and erase only after successful insertion in
  the destination. Compare transfer count and both owners over
  16,896 runs. The native tests also clear and retry the rejects.

### BiMap edit timing procedure

Run [bimap_edits](../benchmarks/bimap_edits.mojo) and the
[dual-host procedure](f-series/verification.md) with one CPU.
Use identity hashing and n = 7, 65, 257, 4,099 and 65,539.
Before each of max(1, floor(4096/n)) repetitions insert
(i,n−1−i) into A for i in [0,n). B starts empty except for
(4) even i or (5) all i mapped to 2n−1−i. Time one batch.

- (0) Extract i in order using left i when even, right n−1−i
  otherwise. Fold returned left then right into h starting from
  zero, multiplying by 257 and adding each value plus one.
- (1) Replace row i with (n+i,2n−1−i) in order. (2) Exchange
  partners of i and (i+1) mod n in order. Let h count successes.
- (3–5) Merge A into B. Use transfer count for h. Use the same
  Boost compositions as the edit controls, with iteration order
  local to each engine. Default growth, shrink and node policies
  are part of these operations.

Outside timing compute each owner digest from its size. Visit
present left keys in increasing order and fold their partner and
the lookup back to the left as in mode 0. Sum 257h + 31A + B
using these digests, modulo 2^64. Reduce to n = 7 and 257, one
retained sample, one then two repetitions for allocation checks
including preparation and cleanup.

### Live cache edits

Use [Boost.MultiIndex](https://github.com/boostorg/multi_index/tree/ba30d1e16e3623c4f17c6b4f089cadb68901fa35)
`ba30d1e16e3623c4f17c6b4f089cadb68901fa35` from Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, Boost Software License 1.0.
Inspect `include/boost/multi_index_container.hpp` and the
`multi_index/{sequenced_index,hashed_index,member}.hpp` headers,
plus pinned stdlib `collections/{list,dict}.mojo`. Follow the
[existing cache composition](blue1/horizon.md#d01) with sequenced
oldest first and hashed_unique on key. This is a control built
from two indices. Capacity and charge decisions are explicit.
Use Int64 keys and values, UInt64 charges and constant hash 17
in the C++ traces. Vary n from zero to 64. Insert keys i from
0 to n−1 in order with value 11i+5 and weight (i+p) mod 5.
For count caches use unit charge. Start with capacity n or
unlimited weight. Relocate keys starting at p mod 3 by threes
to the tail in ascending order. Default phase p is zero.
Compare returned entries, length, total and every survivor
in order with all fields, including original charges.

- F405 probes each key from −1 through n independently for each
  cache. Read and erase the hashed hit if present. Compare 4,420
  traces. Native tests force equal and colliding keys and use a
  separate linear order, Dict and move-only destructor counters.
- F406 uses p = 0…4 for each cache and length. Read and
  pop the sequenced head n times then once on empty. Compare
  all 21,450 steps, including the complete remaining order.
- F407 uses the count cache with p = 0…2. For every new limit
  from zero through n+1 independently pop the oldest entries
  while size exceeds the limit. Compare limit, victims and
  survivors for all 6,630 changes.
- F408 uses the weighted cache with p = 0…4. For each new
  budget from zero through 2n+8 independently debit and pop
  the oldest row until total ≤ budget. Compare all 23,725
  settings, victim sequences and resulting states.

### Cache edit timing procedure

Run [cache_edits](../benchmarks/cache_edits.mojo) and the
[dual-host procedure](f-series/verification.md) with one CPU.
Use default hashing on both engines. Prepare n bindings in
insertion order as above without relocations, p = 0. Take n
from 7, 65, 257, 4,099 and 65,539. For each of max(1, floor(2048/n))
repetitions use a fresh count limit n or weight limit 4n.
Exclude setup and final cleanup from the timed interval.

- Modes 0 and 1 remove all entries in descending key order or
  repeatedly pop the head. Include consuming each returned row.
- Mode 2 lowers the count to floor(n/2). Mode 3 lowers the
  weight limit to n. Mode 4 uses a single charge of one at the
  tail with all preceding charges zero, then a limit of zero.
  Mode 5 raises the budget to the UInt64 maximum. Use the same
  Boost compositions as the traces with a vector for returned
  rows. Reserve the exact victim count in both engines for
  mode 2 only. Include collecting but exclude consuming the list.

Fold victims starting at zero, then remaining size (for count)
or total charge (for weight), then survivors in recency order.
For each record fold key plus one, value and charge. Each fold
multiplies by 257 and adds the field, summing repetitions modulo
2^64. Use n = 7 and 257, one sample and one then two repetitions
for allocation checks including setup, validation and cleanup.

### Breadth-first events

[Boost.Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd)
`fca983ec9ddb07bfc89c8da391757e09ca95bdfd` from Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, Boost Software
License 1.0. Use `include/boost/graph/{adjacency_list,breadth_first_search,visitors}.hpp`.
Inspect the pinned `collections/{list,deque}.mojo`. Native tests
use a Deque of vertex-depth pairs and scan the original arc log
with separate colors. Also compare original BFS labels with the events from both
adjacency list and CSR representations.

- F409 uses directed adjacency_list with vecS vertices and
  outgoing edges. Store the zero-based row position as the edge
  index. For masks 0…511 take set bits i in increasing order and
  add i mod 3 → floor(i/3). Repeat with each arc satisfying
  (i+mask) mod 3 = 0 duplicated immediately. For every root
  compare the nine visitor hooks of breadth_first_search in
  order, including both endpoints, position and source depth.
  Set root depth to zero and propagate on tree edges. Compare
  all 3,072 traces including initialize for unreachable vertices.
- F410 repeats both F409 phases for masks from 0 to 511 by
  sevens. Stop after event 1 through 48 independently. Throw a
  dedicated C++ stop marker after recording that event and catch
  outside the traversal. Compare completion and the full delivered
  prefix over 21,312 runs. Native tests inject visitor errors at
  every position and a graph error on the second neighbor.
- F411 uses all F409 graphs, roots and depth limits 0…3.
  Compute reference distances by unlimited Boost traversal.
  In a separate copy clear outgoing rows of vertices at or
  beyond the limit. Compare a second ordinary Boost traversal
  to the limited native traversal over 12,288 traces. Synthetic
  graphs separately reject any read of a boundary row.
- F412 uses the same 12,288 graph, root and depth combinations.
  Compose Boost record_distances and record_edge_predecessors
  on tree edges. Follow predecessor descriptors back to the
  root and reverse. Compare every distance and every ordered
  (source, row index, target) path including absent results.

### BFS event timing procedure

Run [bfs_events](../benchmarks/bfs_events.mojo) and the
[dual-host procedure](f-series/verification.md) with one CPU.
Use prebuilt adjacency lists of n = 7, 65, 257, 4,099 and 65,539.
Each i has edges to (i+j) mod n for j = 1, 17, 1, 0 in that
order. Use root 0. Take max(1, floor(2048/n)) repetitions.
Include labels, work queues, traversal, digest and destruction
in timing. Use the same Boost visitors as the controls.

- Modes 0, 1 and 2 stream, collect then consume, or stop on
  discovery of floor(n/4). Use the C++ stop marker for 2.
  Mode 5 streams with limit 2. Prepare the pruned reference
  graph outside timing as for F411.
- Mode 3 consumes ordinary BFS distance plus one, parent plus
  one and discovery-order entry, interleaved by array offset.
  Mode 4 uses F412 and consumes distance plus one then the
  incoming tree event if any, in vertex order.

From zero multiply by 257 and add each value, summing repetitions
modulo 2^64. Use event value 3u + 5(v+1) + 7(i+1) + 11(d+1)
for vertex, target, row position and depth, adding 13 for a tree
edge and 17 for a black target. For allocation checks include
setup, reduce to n = 7 and 257, one sample and one then two
repetitions.

### Incremental Base64

Follow [RFC 4648 §§3–5](https://www.rfc-editor.org/rfc/rfc4648.html#section-3).
Inspect [Boost.Beast](https://github.com/boostorg/beast/tree/94fc9398f64bf049195e0d9ec5be8a7602c660fb)
`94fc9398f64bf049195e0d9ec5be8a7602c660fb` from Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, Boost Software
License 1.0, `include/boost/beast/core/detail/base64.{hpp,ipp}`.
Use the internal header-only encode and decode controls on
whole messages. This is a partial overlap with a Beast detail
helper. Kiln provides no Beast networking stack. Compare native
results directly with the pinned stdlib `base64/{base64,_b64encode}.mojo`
on standard padded input. Use independent checks for progress,
retry, end of input, invalidation and errors.

- F413 uses n from 0 to 128, seed s from 0 to 15 and byte i
  equal to (179i + floor(i/5) + 37s) mod 256. Feed at most
  1 + (s mod 7) input bytes per call and use output windows of
  1 + (s mod 9) bytes through finish. Compare each of the 2,064
  concatenated results with Beast encode.
- F414 decodes the same 2,064 valid padded messages, varying
  window sizes as for F413. Compare every decoded byte with
  Beast. Its decoder can stop at padding or invalid input.
  Compare diagnostics independently, including bad padding,
  discarded bits, a failure after prior output and absolute
  positions crossing a chunk boundary.
- F415 repeats all 2,064 messages with the URL-safe alphabet.
  Translate plus to hyphen and slash to underscore after Beast
  encoding, reverse this substitution before Beast decoding.
  Compare encoded text and every decoded byte. This controls the
  alphabet by composition. The native suite separately rejects
  mixtures and compares against a translation of std.base64.
- F416 checks both alphabets without padding for all 4,128
  message and alphabet pairs. Remove final equals signs after
  Beast encoding and restore them before Beast decoding. Check
  every result twice, with short scalar windows and again at
  width 16 with input chunks of 161 + s bytes and output capacity
  193. Independently sweep invalid lanes and incomplete tails.

### Base64 timing procedure

Run `benchmarks/base64_stream.mojo` and the Beast control per
[the common measurement protocol](f-series/verification.md).
Use n = 1, 23, 49, 1025, 65539 bytes with i from zero and
byte (179i + floor(i/5) + 11) mod 256. Shift both source and
destination one byte. Reuse disjoint buffers. Prepare the input
outside timing and compare every byte before sampling. Modes 0
and 1 encode and decode padded standard text. Modes 2 and 3
encode and decode unpadded URL-safe text. Include stream setup,
one feed and one finish for each width 1, 2, 4, 8, 16. The Beast
control performs one whole-message conversion. Include translation
and trimming on URL encode, or translation and padding restoration
into preallocated scratch on URL decode. Only valid inputs overlap.

Use max(2, floor(8192/n)) repetitions per sample. Fold the output
length then bytes at zero, half-length rounded down and the last
position in base 257. Sum modulo 2^64. For allocation checks include
setup at n = 23 and 1025, one sample and then one extra repetition.

### Numeric IP prefixes

Inspect [Boost.Asio](https://github.com/boostorg/asio/tree/b97820897acb0b02bd6a8cb88762311e652e4079)
`b97820897acb0b02bd6a8cb88762311e652e4079` under Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, Boost Software
License 1.0, `include/boost/asio/ip/network_v{4,6}.hpp` and
`impl/network_v{4,6}.ipp`. Compare numeric values only, with
zero IPv6 scope. Use Asio's explicit canonical() before equality
and text output since its constructor preserves host bits.
The pinned std.net.addr Ipv4Addr and Ipv6Addr cover address
values and network-order octets. No corresponding prefix type
was found. Test masks and inclusion with independent bit loops.

- F417 takes i from 0 to 255 and x = 2654435761i modulo 2^32.
  For every valid length compare canonical network, broadcast,
  netmask, strict subnet and equality with the canonical prefix
  of length i mod 33 after toggling bit i mod 32, numbering from
  least significant. Check all 8,448 rows.
- F418 uses all 129 lengths for i from 0 to 63. Set octet j to
  (109i + 73j + ij) mod 256. For the other prefix toggle bit
  i mod 8 of octet i mod 16, most significant bit first, and
  use length 13i mod 129. Compare all network octets, strict
  inclusion and equality for all 8,256 cases. Compute the upper
  endpoint independently. Asio host iteration has different
  endpoint conventions.
- F419 reuses the 16,704 source addresses and lengths in F417
  and F418. Compare a native write, parse and second write
  against canonical Asio network_v4.to_string and canonical
  Asio IPv6 network bytes formatted by
  [Boost.URL](https://github.com/boostorg/url/tree/7129f9c84d21c98bd158a0a08fac357e7f41876c)
  `7129f9c84d21c98bd158a0a08fac357e7f41876c`,
  `include/boost/url/ipv6_address.hpp` and `src/ipv6_address.cpp`
  under the same license, then slash and decimal length. Asio
  delegates IPv6 address spelling to the platform. Use URL's
  explicit convention for single zero runs and dotted suffixes.
- F420 takes length p = 0…128 for IPv6 and p mod 33 for IPv4.
  Start from 192.0.2.255 and its IPv4-mapped IPv6 value.
  For n = 0…67 toggle bit (41i + p) mod 128 of that address
  for each position i = 0…n−1, most significant bit first,
  reducing modulo 32 for IPv4. Check 8,772 batches by comparing
  the two network() values at the selected length. Compare every
  flag and both counts. Use widths 16 and 4 for IPv4 and IPv6
  flags respectively, reversing those widths for counts.

### Prefix membership timing procedure

Apply [the common procedure](f-series/verification.md) to
`benchmarks/network_matches.mojo` and the same Asio composition.
Use the F420 generator at p = 73 for the input only. Test fixed
lengths 19 and 73 for IPv4 and IPv6 respectively. Shift the input
by one address and the initialized output by one byte. Reuse
the buffers and verify all results before timing. Mode 0 counts
IPv4 matches and 1 counts IPv6. Modes 2 and 3 write every IPv4
or IPv6 flag respectively. Test widths 1, 2, 4, 8, 16 against
the Asio loop with the same network equality test. IPv6 Asio
values also store a zero scope ID. This is a whole-query cost.

Use n = 7, 65, 4099, 65539 with max(2, floor(32768/n))
repetitions. Sum counts or, for flags, n followed in base 257
by output positions 0, floor(n/2) and n−1. Use unsigned 64-bit
sums. For allocations use one sample including setup at n = 65
and 4099 with one and then two repetitions.

### Composite archive controls

Use [Boost.Serialization](https://github.com/boostorg/serialization/tree/6134eca78b7512466f670699cbf10dfd05bfca4b)
`6134eca78b7512466f670699cbf10dfd05bfca4b` under Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, Boost Software
License 1.0, headers in `include/boost/serialization/`. Use
serialization visits with a custom field sink for Kiln bytes.
Boost binary archive metadata and object tracking are outside
the comparison. Test the transactional reader, item budget and
partial cleanup with independent native fixtures. The pinned
stdlib offers Tuple and scalar byte conversions. It has no
matching archive policy in the inspected tree.

- F421 calls serialize in `utility.hpp` on a pair of signed 16-bit
  and unsigned 32-bit fields. Use i = 0, 7, … below 65,536
  and 2654435761i modulo 2^32, taking i's raw 16-bit pattern.
  Emit each visited field by shifting in big then little endian
  respectively. Check all 9,363 wire images and verify native
  reads recover the input.
- F422 uses [Boost.Fusion](https://github.com/boostorg/fusion/tree/017a8399fd62e81cf11ecea8c4063d055088458e)
  `017a8399fd62e81cf11ecea8c4063d055088458e`, same license,
  `include/boost/fusion/include/{std_tuple,for_each}.hpp`.
  Visit four fields and pass each to the F421 sink via
  Serialization's `nvp.hpp`. No direct Serialization tuple
  adapter was identified. Use the same inner pair of fields
  with i stepping by 11, preceded by its low byte and followed
  by its high byte. Compare all 5,958 encodings and check native
  reads. The pinned Tuple initializer supports heterogeneous
  fields. Use Optional slots to allow a later failing read.
- F423 uses Serialization's `variant.hpp` save for a three-way
  std::variant, writing the visited index as one byte and then
  the selected payload in little endian. For each i = 0…4095
  use all three cases, unsigned 16-bit 12345i, signed byte i
  and unsigned 32-bit 2654435761i, truncating to the low bits.
  Compare 12,288 encodings. Check decoded values and tags using
  the pinned `std/utils/variant.mojo` and every invalid tag for
  the three-choice fixture.
- F424 uses `map.hpp` save, `collections_save_imp.hpp` and
  `utility.hpp` serialize on each entry. Map the collection size
  to UInt32 and omit the item version. For n = 0…128 and seed s
  = 0…15 insert keys 293i+s (UInt16) and values 2654435761i+s
  (UInt32), i = 0…n−1. Use little-endian fields. Check all
  2,064 tables. The pinned Dict visited this corpus in the same
  ascending order as the C++ ordered map. That order is not
  guaranteed for arbitrary Dicts. The native suite separately
  checks actual iteration after deletion, equality independent
  of order, duplicate rejection and nested rollback.

### Composite archive timing procedure

Run `benchmarks/archive_composites.mojo` and the controls above
with [the common procedure](f-series/verification.md) for n =
1, 37, 1025, 16387 and max(2, floor(8192/n)) repetitions.
Generate i from 0 to n−1, y = 2654435761i + 9 modulo 2^32,
b the low byte of y. Unless marked as a byte use UInt32.
Prebuild input values and the table wire image. Measure fresh
output allocation through consumption and destruction.

- Modes 0, 1 and 2 write n consecutive unframed pairs (i, y),
  triples (i, b, y), or alternatives (byte b at odd i, word y
  at even i, in that schema order). All fields little endian.
- Mode 3 writes a counted dictionary mapping i to y. Mode 4
  decodes that valid image into a fresh dictionary. Use a
  checked count and a Serialization pair visitor with hinted
  ordered-map insertion on the C++ side. Reject duplicates.
  This compares whole operations including different containers
  and growth policies. Use no tracking or version metadata.

Fold byte count then first, middle (floor) and last bytes in
base 257, or table size followed by the values at those key
positions. Sum modulo 2^64. For allocations include setup at
n = 37 and 1025, one sample and one then two repetitions.

### DOT port controls

Use [Boost.Graph](https://github.com/boostorg/graph/tree/fca983ec9ddb07bfc89c8da391757e09ca95bdfd)
`fca983ec9ddb07bfc89c8da391757e09ca95bdfd` under Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, Boost Software
License 1.0, `src/read_graphviz_new.cpp` and
`include/boost/graph/detail/read_graphviz_new.hpp`. Inspect the
internal tokenizer and parser_result before conversion to graph
properties, which loses port information. The pinned StringSpan
offers byte searches and slices, with no corresponding DOT parser.

- F425 uses all triples from a, sw, N3, 0, −1 (ASCII minus),
  quoted node, quoted p:a and the quoted concatenation of x and
  z. Between the first two use a colon, colon after a block
  comment containing a colon, colon after a line comment with
  a colon or two adjacent colons. Separate the last two by
  a spaced colon. Compare kind and decoded text at width 16
  for 2,048 inputs. Check positions against the source bytes
  and pinned string rfind.
- F426 takes ordered pairs of F425 names, each of n, ne, e, se,
  s, sw, w, nw, c, underscore and other as a compass ID, and
  zero, one or two suffix components. Place the endpoint before
  a directed edge to sink. Compare all 2,112 source names and
  location lists after parsing. Check empty names, ownership and
  malformed input offsets separately.
- F427 tests all directed and undirected three-endpoint chains
  over the following 16 spellings, with a single x=q attribute.
  Use a, b, a:p, b:p, a:sw, c:p:n, c:q:w, b:s:e, "u:v",
  "u:v":c, a:"p:q", b:"node":_, 0:1, −2:u (ASCII minus),
  a:p:q and b:p:s. Compare 8,192 ordered chains, both locations
  and node names on both links, plus the attribute. Check
  reversed strict updates and loops with independent fixtures
  because Boost's strict-edge rules differ as noted in F335.
- F428 uses all F427 inputs. Construct the expected document
  from Boost parser_result. Emit the header, then each node in
  first occurrence order, then each edge in order with the one
  attribute. Quote each ID and location separately. Verify all
  8,192 strings byte for byte and parse them again with Boost
  and Kiln. Compare edge components and attributes on the C++
  side and idempotent output on the native side. The ordinary
  `include/boost/graph/graphviz.hpp` writer does not recover
  these location lists. The emitting control is a composition.
  Use native fixtures for arbitrary escapes and strict repeats.

### DOT port timing procedure

Run `benchmarks/dot_ports.mojo` and the Boost.Graph composition
with [the common procedure](f-series/verification.md) for n = 1,
33, 1025, 4099 directed parallel edges between a and b. Emit the
two node statements first, then n identical lines of the form
`  "a":"P:x":"ne" -> "b":"out";` with LF. Modes 0 and 1 use
this text. Modes 2 and 3 append 256 lowercase a characters to
P:x. Use widths 1, 16, 32, 64. Check output equality before
timing. Modes 0 and 2 parse a prebuilt String. Modes 1 and 3
write an owned String from a prebuilt document, using the
parser_result composition and a scalar quote scan on the C++
side. No subgraphs or attributes in this timing corpus.

Use max(2, floor(512/n)) repetitions per sample. Fold edge
count, node count, middle source port byte length and final
target port byte length in base 257 for reads. For writes
use byte count, then first, middle and last byte. Sum modulo
2^64. For allocations include setup at n = 1 and 33 with
one sample at one and then two repetitions.

### Windows filename controls

Use the [Windows lexical setup](#windows-lexical-paths) with
[Boost.Filesystem](https://github.com/boostorg/filesystem/tree/3caed883713842f40299884e2940b61ee4f7b393)
`3caed883713842f40299884e2940b61ee4f7b393` at Boost HEAD
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43`, BSL 1.0,
`src/path.cpp` and `include/boost/filesystem/path.hpp`.
Use the same v4 Linux lexical control and ASCII limitation.
Check common slash inputs against pinned std.pathlib.Path and
Windows-only behavior and UTF-8 boundaries with native fixtures.

Take all 27 F341 roots followed by every ordered pair of the
17 F341 tails extended with .log, ..q, ..., x., a..b, .t.k,
a.b:c and /d.e/f. Compare the original input and equal byte
spelling of each result on 16,875 paths, native width 16.

- F429 compares filename(), including empty and trailing cases.
- F430 compares parent_path(), preserving redundant root separators
  only for a path with no relative part. Check common slash parents
  against pinned std.os.path.dirname and span addresses directly.
- F431 compares stem() and extension() on every input. The pinned
  Path.suffix covers ordinary final extensions across slash paths.
  Compare UTF-8 byte offsets independently at all seven widths.

### Windows leaf timing procedure

Run `benchmarks/windows_leaf.mojo` following the
[F-series protocol](f-series/verification.md) at F431. Construct
`C:/tmp//`, n copies of q, `.name.` and n copies of a before
timing, with n in 1, 17, 257, 4099. At widths 1, 16, 32, 64
consume the filename length, the parent length or 257 times the
stem length plus the extension length in modes 0, 1, 2. Keep the
input and all resulting views live. Use max(8, floor(32768/n))
calls per observation. Check results before timing. Use the
preceding Boost.Filesystem setup at width label −2, with the
same path, calls and checksums. Boost returns owning wide paths
on this Linux lexical harness. This measures the cost of obtaining
the same spelling via each API, including ownership and encoding
differences. It does not isolate scan throughput between languages.
Compare native widths for that. Count aligned allocation calls in
one sample at one and two repetitions with all sizes retained.

## Numerical panels from E233

The [Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
at HEAD on 2026-12-29 pins the following comparison modules and
dependencies under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use their include trees at the recorded gitlinks. Keep the sources,
notices and adapters under ignored `sources/`. Build isolated C++17
adapters with GCC 13.3, `-O3 -DNDEBUG -ffp-contract=off -MD`. Inspect
dependencies for system Boost headers. Use the [pinned stdlib](#shared-sources-for-the-cpu-algorithms)
and `pixi run --locked mojo build -O3 --fp-mode contract=off -I src`
for the native counterparts under `experiments/<ID>/tests/`. Compare
the complete output streams. Timings use separate programs.

### Boost.uBLAS compressed vectors

Use [vector_sparse.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/vector_sparse.hpp)
at `212d9b43ad02080bb5a5d8729fcbc2e281516708`. Use a zero-based
`compressed_vector<double>` with std::vector index and value arrays.
For s from 0 to 1,023 set n = s mod 41. For n positive insert the
following pairs in increasing j for 0 ≤ j < (31s mod 89).

- i = (17j+s+j²) mod n
- v = (19j+11s) mod 23 − 11
- Also insert (i,−v) immediately after (i,v) when j mod 7 = 0.

Use `a(i) += v` in Boost. Its storage can retain explicit zeros, so
skip them when reporting the support. Compare the size, normalized
nonzero count, every retained index and value and all n logical
weights as integers. These sums are exact. Native [assembly tests](sparse-vector.md)
also exercise inputs for which serial addition can lose a residual.

For [vector_expression.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/vector_expression.hpp)
at the same revision, form b by replacing s with s+193 in the pair
generator while keeping n fixed. Set α = s mod 7 − 3 and
β = ⌊s/7⌋ mod 9 − 4. Materialize αa+βb as a compressed vector.
Compare the same normalized fields. General binary64 inputs can
differ because Kiln rounds the two products together.

For each of those two inputs compare `inner_prod(a,b)` and
`inner_prod(a,a)` using the sparse iterator path in
[functional.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/functional.hpp).
Check integer results exactly in both Kiln modes at widths 1, 2, 4
and 8. Boost performs ordered product and sum rounding, so the exact
mode uses a separate BigRational oracle for arbitrary exponents.

For [matrix_expression.hpp](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_expression.hpp)
form a as before, and b with seed s+193 and dimension 17s mod 23.
Materialize `outer_prod(a,b)` in a row-major compressed matrix.
Compare shape, every cell in row order and the count of nonzero
values. Include empty dimensions.

### Boost.Math binary64 steps

Use the [numerical panel setup](#numerical-panels-from-e233) with
[Boost.Math next.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/next.hpp)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10`. For encoded exponents
0 through 2045, use fractions 0, 1, 7, 2⁵¹, 2⁵²−3 and 2⁵²−1 and both
signs. Compare the raw bits from `float_advance` at steps −7, −2, −1,
0, 1, 2 and 7, retaining any Boost exceptions separately.

All 171,858 results returned by Boost agreed. Six other calls threw
while computing distance to an infinite binade boundary. These start
one or three representable positions below 2¹⁰²³ in magnitude and
move past it by a finite jump. The [native tests](../tests/test_float_advance.mojo)
check both signs against repeated `nextafter`. The two APIs also differ
in the accepted count type, C++ int versus Mojo Int128.

For `float_distance` from the same header draw 65,536 ordered pairs.
Start s = 20261230. For each value update s to
6364136223846793005s + 1442695040888963407 modulo 2⁶⁴. Interpret the
bits as binary64 after toggling bit 52 if all exponent bits were set.
Index pairs from zero. Replace b by the neighbor of a toward zero
at indices 0 mod 4, and by −a at indices 1 mod 4. Compare the raw
bits of the Boost result to the correctly rounded conversion of the
Kiln Int128 count. Round-trip through Kiln advance using the integer
count. All pairs agreed after conversion and all round trips passed.
49,099 counts lost precision in binary64, by up to 1,022 positions.
Every count through 2⁵³ in magnitude is exactly representable. Beyond
that point the spacing doubles at each power of two.

For [ulp.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ulp.hpp)
use the advance grid with the same fractions and signs and extend
the encoded exponents through 2046. Compare Kiln spacing and Boost
`ulp` bitwise. All 24,562 returned values matched. At both largest
finite magnitudes Boost reports overflow, while Kiln and pinned Mojo
`std.math.ulp` use the inward gap 2⁹⁷¹.

For [relative_difference.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/relative_difference.hpp)
repeat the distance panel, this time retaining nonfinite encodings.
Add all 256 signed pairs over magnitudes 0, least and greatest
subnormal, least normal, 1, greatest finite, infinity and quiet NaN.
Compare both diagnostics bitwise after saturating a positive Boost
relative overflow to the greatest finite value, as specified by
[the contract](float-steps.md#e240--relative-and-epsilon-differences).
All 65,792 pairs agreed for both diagnostics. Boost returned positive
infinity for 4,113 relative differences. Neither epsilon path needed
any correction.

### Boost.Math conditioning and convergence

Use the [E233 numerical setup](#numerical-panels-from-e233) and
[condition_numbers.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/condition_numbers.hpp)
at Boost.Math `4786dccb6968cc60996879e6eefd19bcc8ad0f10`.
For cases k = 0 through 4,095 start each accumulator empty. Draw
k mod 129 words from the continuous [step generator](#boostmath-binary64-steps)
with seed 20261230. Use bits 32–43 minus 2,048, replacing every
term by zero when 11 divides k. Also subtract each term immediately
after adding it when 7 divides k. Compare sum, L1 norm and condition
of `tools::summation_condition_number<double>` (default Kahan mode)
with Kiln width four. Compare bits, classifying NaNs together. All
12,288 fields agreed. These short integer sequences have exact
intermediate totals. Kiln's exact merging and rounding for general
finite inputs are stronger guarantees.

For `tools::evaluation_condition_number` in the same header use
x = i/64 for 32 ≤ |i| ≤ 256, with x², x⁵ and exp(x). Compare default
finite-difference estimates with each other and with 2, 5 and |x|
respectively. Require absolute error divided by 1 plus the analytic
answer at most 10⁻⁸. The largest of the 1,350 pairwise discrepancies
was 5.63 × 10⁻¹⁴ in these units. The Kiln analytic comparison peaked
at 3.34 × 10⁻¹⁴ with nine calls per estimate. Boost uses its own step
and fallback policy. Select the Kiln stencil explicitly for half-line
domains. Invalid samples raise an error immediately.

For [agm.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/agm.hpp)
use Boost.Multiprecision
[cpp_bin_float_quad](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
at `a585504efa59a27ab9c1a2d4f1daca6b152f6588` from the same
superproject and license. Evaluate Boost AGM at 113 bits then convert
to binary64. Also evaluate directly in double if both arguments
are in [2⁻⁵⁰⁰,2⁵⁰⁰], avoiding overflow and loss of the geometric
iterate in Boost's unscaled product. Require at most eight binary64
steps for either comparison.

Start the step generator at 20261230. For k = 0 through 15, then
i = 0 through 2046, use two successive low 52-bit fractions with
positive sign and encoded exponents i and (41i+387k) mod 2047.
Append all pairs of positive subnormal indices 1 through 128,
the pairs (max finite, least subnormal) and (1, least subnormal),
then (0,0). The worst gap was three steps in 49,139 wide comparisons.
All 7,819 ordinary double comparisons agreed exactly.

For [centered_continued_fraction.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/centered_continued_fraction.hpp)
use the same Boost.Math revision. Compare `partial_denominators()`
with all Kiln terms for each integer k from −32 through 32 and
k ± 2⁻ᵖ for p = 1 through 20. Both recurrences terminate at the
same integer in this domain. All 2,665 lengths and 5,265 coefficients
agreed. Elsewhere Boost uses floating reciprocals, a tolerance and a
bounded coefficient type. Kiln's exact quotient choices, truncation
and reconstruction use separate rational tests.

### Boost.Math exact counting

Use the [E233 setup](#numerical-panels-from-e233),
[Boost.Math factorials.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/factorials.hpp)
at `4786dccb6968cc60996879e6eefd19bcc8ad0f10`, and
[Boost.Multiprecision cpp_int.hpp](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp)
and [cpp_bin_float.hpp](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
at `a585504efa59a27ab9c1a2d4f1daca6b152f6588`. Use the superproject
gitlinks and Boost Software License 1.0 linked above. Require exact
decimal equality to `cpp_int` products. For the floating reference
use `number<cpp_bin_float<Bits, digit_base_2>>`.

Accumulate an integer factorial and separate odd and even products,
all initialized to one. Compare n! and n!! at each n from 0 through
1,024. All 2,050 fields agreed. For n through 170 also evaluate
Boost.Math `factorial` and `double_factorial`. At 1,024 bits, converting
the results to integers matched 341 of 342 values. Boost.Math's 170!
was five too high, though the true result has only 1,020 bits. This
configuration's [table limit](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/detail/unchecked_factorial.hpp)
is 100. Larger factorials use a gamma evaluation and rounding. A
second adapter reproduced the discrepancy and checked both functions
at 1,536 bits against exact integer products before conversion. All
342 higher-precision results agreed.

For rising and falling products in the same header use all starts
−48 through 48 and orders 0 through 64. Also check both signs of
2ᵈ for d in {63,64,127,128,255,400} and orders 0 through 20. Both
Kiln products agree with successive `cpp_int` multiplication on all
13,114 fields. For the small starts also evaluate the corresponding
Boost.Math functions at 1,024 binary digits. Before rounding to an
integer require absolute error below 1/4. Of the 12,609 comparable
values, 11,627 were exact and the other 982 met that bound. At
(0,0) Boost's falling factorial returns zero, while its rising
factorial, pinned `perm(0,0)` and both Kiln empty products give one.
Boost's reciprocal extension for negative rising orders is outside
this integer contract.

For [binomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/binomial.hpp)
use the same configuration. Compare every coefficient for 0 ≤ k ≤ n
through row 256 to `binomial_coefficient` at 1,024 binary digits
and to the exact `cpp_int` recurrence. Also compare the latter
for k = 0 through 120 at rows 4,096, 2³² and 2⁶³−1, plus the
middle coefficient of row 4,096. All 33,517 fields agreed. For
k > n Boost.Math reports a domain error and pinned Mojo and Kiln
return zero.

For [fibonacci.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/fibonacci.hpp)
use `fibonacci<cpp_int>(n)` and the first two outputs of
`fibonacci_generator<cpp_int>` after `set(n)`. Compare the scalar to
the first term and print both integers in decimal. Check n = 0
through 2,048 and 2ᵉ−1, 2ᵉ, 2ᵉ+1 for e = 12 through 17.
All 2,067 scalar checks and 4,134 pair fields agreed.

### Boost.Math uniform splines and vector curves

Use the [E233 setup](#numerical-panels-from-e233), including
the Boost Software License 1.0, with
[cardinal_b_spline.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/cardinal_b_spline.hpp)
at Math revision `4786dccb6968cc60996879e6eefd19bcc8ad0f10`.
For n in {0,1,2,3,4,5,8,13,32,64}, evaluate at i/128 for all
integers with |i| ≤ 64(n+3). Compare double values and first
derivatives and, for n ≥ 3, second derivatives to the
[centered basis](uniform-splines.md#e249--centered-cardinal-basis).
Use a 4×10⁻¹⁴ absolute budget. All 20,746 values and 20,488
comparable first derivatives agreed exactly. The largest absolute
gap among the 19,207 second derivatives was 2.23×10⁻¹⁶ or less.

At the two degree-zero jumps Boost returns signed infinity and
Kiln signals an undefined derivative. For degree one beyond the
support Boost's first derivative returns −1 to the right and +1
to the left (256 queries). Kiln uses the derivative of the constant
zero exterior. Boost rejects second derivatives below degree three
at compile time. Kiln tests the quadratic directly against its
piecewise second derivative including all four jumps.

For [cardinal_quadratic_b_spline.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cardinal_quadratic_b_spline.hpp)
and [its detail header](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/cardinal_quadratic_b_spline_detail.hpp)
use the same revision and double precision. For n in {3,4,8,17,64,257}
sample (((67i + 3i²) mod 89) − 44)/16 for i = 0,…,n−1. Use origin
−1.5 and h in {1/8,1,4}. Independently supply slopes 1.25 at left
and −0.75 at right or omit them (NaN for Boost). At each sixteenth
of a cell, including the last sample, compare value and h times
`prime` to Kiln value and h times `derivative`. Use a 2×10⁻¹²
absolute budget. The maximum discrepancies in 66,696 pairs were
8.89×10⁻¹⁶ and 1.78×10⁻¹⁵ or less. Kiln rejects extrapolation
past the final sample even though the Boost detail guard admits
a further step beyond its advertised `t_max()`.

For [cardinal_quintic_b_spline.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cardinal_quintic_b_spline.hpp)
and [its detail header](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/cardinal_quintic_b_spline_detail.hpp)
use the quadratic protocol with n in {8,9,17,64,257}. Also independently
supply second derivatives −0.5 and 0.25 or omit them. Pass the
endpoint pairs in (first, second) order to Boost. Compare value,
h times first derivative and h² times second derivative, using
absolute budgets of 2×10⁻¹¹, 2×10⁻¹⁰ and 2×10⁻⁹. Across 269,040
triples the worst differences were below 3.82×10⁻¹⁴, 8.89×10⁻¹⁴
and 3.70×10⁻¹³ respectively. Boost requires eight samples even
when derivatives are supplied. Shorter Kiln cases use independent
quintic fixtures.

For [vector_barycentric_rational.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/vector_barycentric_rational.hpp)
and [its detail header](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/detail/vector_barycentric_rational_detail.hpp)
use the same revision with vectors of double times and three-coordinate
double arrays. For n in {2,4,8,17,65,257} use all degrees from 0
through min(n−1,6). At i = 0,…,n−1 take xᵢ = (3i + (i mod 2))/4 − 2
and coordinate k = 0,1,2 equal to (((i+19)(k+3)17 mod 83) − 41)/8.
Compare Boost `eval_with_prime` to `value` and `tangent` at each
sixteenth of every interval and at the final knot. Use absolute
budgets 2×10⁻¹⁰ and 2×10⁻⁸. The exponent-scaled implementation's
116,022 coordinate pairs agreed within 4.27×10⁻¹⁴ and 4.03×10⁻¹³.
Repeating the vector panel with normalized signed weights and
width one gave maximum differences of 4.27×10⁻¹⁴ and 4.02×10⁻¹³
or less across the same 116,022 coordinate pairs.

### Boost.Random draws from existing laws

Use the [E233 setup](#numerical-panels-from-e233), including
Boost Software License 1.0, with Boost.Random
`edf1d832230b608ab633d9e0756469a309430b68` and Boost.Math
`4786dccb6968cc60996879e6eefd19bcc8ad0f10`. Use double precision.
Separate deterministic comparisons and distribution checks.
For the latter generate 131,072 draws with Kiln MT19937 and with
[Boost mt19937](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/mersenne_twister.hpp),
each freshly seeded with 20261230. At the analytic quantiles for
p = 0.01, 0.25, 0.5, 0.75 and 0.99 require the number ≤ the quantile
to lie within 7√(np(1−p))+8 of np. Do not equate streams when the
samplers consume different bits. For coordinate comparisons use
the error |Kiln−reference|/max(1,|reference|).

For [Laplace](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/laplace_distribution.hpp)
use a = 1.5, b = 2.25. Compare `from_unit` to
[Boost.Math quantile](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/laplace.hpp)
on u = (i+1/2)/16384 for i = 0,…,16383. Maximum normalized error
was 6.67×10⁻¹⁶ or less against a 2×10⁻¹³ budget. The maximum
absolute standardized frequency deviations were 1.40 for Kiln and
2.08 for Boost or less. Boost's stream replay used a fresh unit-rate
[exponential](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/exponential_distribution.hpp)
then [uniform_01](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/uniform_01.hpp)
below 1/2 for the negative sign. All draws and the next word
735454622 matched that replay. Kiln tests its midpoint consumption
independently, including a non-power-of-two source.

For [Cauchy](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/cauchy_distribution.hpp)
use the same parameters and grid. Supply a custom engine with
range [0,2⁵³−1] returning (2i+1)2³⁸ for the ith grid coordinate.
Boost divides by 2⁵³. Compare the direct tangent in Boost to the
smaller-tail approach in Kiln with a 3×10⁻¹¹ normalized budget.
The maximum difference was below 1.33×10⁻¹². For the frequency check
use the usual MT19937 engines. The largest absolute standardized
deviations were below 1.40 for Kiln and 1.83 for Boost.

For a matched stream, feed Boost the odd 53-bit integer made
by concatenating the low 26 bits of two successive MT words and
a final one bit. Compare to Kiln draws and a second Kiln engine
replaying the midpoint integers. Multiply normalized error by
min(u,1−u) to account for angular sensitivity near the poles.
Use a 3×10⁻¹⁵ budget. The maximum was below 3.02×10⁻¹⁶. All
131,072 midpoint integers and the following word 122753383 agreed.

For [lognormal](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/lognormal_distribution.hpp)
use `boost::random::lognormal_distribution<double>` with log-location
−0.5 and log-scale 0.75. Its deprecated namesake outside the random
namespace takes different parameters. Run 16,384 Boost draws alongside
[standard normal](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/normal_distribution.hpp)
draws from a second engine, both seeded 255. Check the mapped
exponentials and next engine words for equality in the adapter.
Pass the unrounded standard normals as binary64 values into Kiln's
width-four transform. Maximum normalized error was below 3.88×10⁻¹⁶
against a 2×10⁻¹³ budget. For the independent frequency panel the
absolute standardized deviations stayed below 2.51 for Kiln and
1.85 for Boost.

A separate exponent stress test uses every z = i/256 from i =
−190976 through 181704, location zero and scale one. Compare
width eight to the standard exponential used by Boost.Random.
All 372,681 results met a 3×10⁻¹⁵ relative budget plus one least
subnormal.

For [hyperexponential](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/hyperexponential_distribution.hpp)
use weights (1,0,3) and rates (0.5,1,3). With the Laplace panel's
midpoints uᵢ choose rate 0.5 below 1/4 and 3 otherwise. Compare
the conditional wait at u₍₃₇ᵢ mod ₁₆₃₈₄₎ to the corresponding
[Boost.Math exponential quantile](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/exponential.hpp).
Maximum normalized difference was below 1.12×10⁻¹⁶ against
2×10⁻¹³. For the frequency panel bisect the mixture CDF on
[0,100] for 80 iterations. Absolute standardized deviations were
below 2.82 for Kiln and 0.82 for Boost. Replaying a Boost
[discrete](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/discrete_distribution.hpp)
and an exponential draw on a separate copy of the Boost engine
matched every wait and the next word 311879798, with no inactive
phase selected.

Independently scale the binary64 coordinates and weights by 2¹⁰⁷⁴
using [Boost.Multiprecision integers](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp).
Check the first strict prefix by cross multiplication. Use MT19937
seed 256 for 2,048 nine-phase mixtures. For each weight concatenate
two words (high first) modulo 0x7ff0000000000000 as a positive
binary64 encoding. Cycle by mixture between replacing with the
next word modulo 15, scaling by 2⁻¹⁰³⁰, replacing with
(1+(word mod 128)/128)2^(−1000 + (word mod 2000)), and keeping
the original. For the two-word replacement draw the exponent
first. Force indices 1 and 6 to zero and ensure positive total by
setting the last entry to one if needed. Probe zero, the predecessor
of one and each rounded rational cut with its two neighbors,
clipped to the same endpoints. All 59,392 phase indices agreed.

### Boost.Math digit expansions

Use the [December Boost tree](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
For the [Engel header](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/engel_expansion.hpp)
compare `boost::math::tools::engel_expansion<double>::digits()`
with Kiln on i/1024 for 1 ≤ i ≤ 4095. All lengths and digits
agreed. Boost uses a growing floating tolerance and a fixed-width
default digit type. Kiln requires positivity and stops only at a
zero remainder or the requested term cap.

For an exact model use [cpp_int and cpp_rational](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp).
Include the same inputs and a positive binary64 for each exponent
field e = 0,…,2046. Starting at 20261230 apply
s ← 6364136223846793005 s + 1442695040888963407 modulo 2⁶⁴
before taking the low 52 bits for each field. For a/b use
d = (b+a−1) div a and a ← ad−b. Independently accumulate the
prefix forward by p ← pd+1 and q ← qd from 0/1. With 37 terms
at most, all 6,142 completion flags, lengths, digit sequences and
reduced prefixes agreed exactly.

For the [Lüroth header](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/luroth_expansion.hpp)
use the convention in `boost::math::tools::luroth_expansion<double>`
at a reciprocal boundary. Compare integers m = −8,…,8, the values
m+2⁻ⁱ for i = 1,…,20 and m+1−2⁻ⁱ for i = 1,…,17. All 646
sequences agreed exactly. Boost's tolerance-based stopping rule
is separate from Kiln's finite budget.

For an exact comparison add all a/b with −63 ≤ a ≤ 63, 1 ≤ b ≤ 63.
Start p/q at floor(a/b) over one and reduce a modulo b to [0,b).
At each fractional digit d = (b−1) div a take
a ← d((d+1)a−b), p ← pd(d+1)+d and q ← qd(d+1).
Compare both endpoints p/q and (p+1)/q, every digit, length
and completion flag, including the integer part in the 19-term
cap. All 8,647 cases matched the integer and rational model above.

To stress the word-sized paths, reset s to 20261230 and use
successive outputs of the recurrence above (with low bit forced
on after each update, retaining the original state) as unsigned
numerator and denominator. For 4,096 pairs compare Engel with cap
37 and Lüroth for both signs with cap 19. Check length, completion
and exact prefix plus the upper Lüroth endpoint against the same
integer models. All 12,288 expansions agreed.

### Boost.Math square and box integration

Use the same Boost.Math revision and Boost Software License as for
the [digit panels](#boostmath-digit-expansions).
[van_den_bos_unit_square](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/van_den_bos_unit_square.hpp)
uses a reduced nested hierarchy. Kiln uses complete nested Fejér
tensor grids. Both avoid endpoints. Use tolerance 10⁻¹² for Boost
and both Kiln tolerances. Count calls and save estimates and errors
separately. Their nodes, ceilings and roundoff tests differ.

Check xⁱ yʲ for i,j = 0,…,16 and exp(−kx)exp(−ky) for k = 1,…,16
against 1/((i+1)(j+1)) and (−expm1(−k)/k)² with a 2×10⁻¹¹ absolute
budget. Both maximum errors were below 5.56×10⁻¹⁷ for these 305
smooth cases. Kiln reported convergence using 49, 225, 961, 3,969
or 16,129 calls. Boost used 133, 293, 549, 1,113 or 2,197.

Separately exercise rough cases at the same requested tolerance.
All three exhausted the available levels (16,129 and 2,197 calls).
The following absolute observed errors and reported estimates are
rounded. Neither estimate certifies the result.

| Function | Integral | Kiln error | Estimate | Boost error | Estimate |
|---|---:|---:|---:|---:|---:|
| √x √y | 4/9 | 1.81e−7 | 1.26e−6 | 3.61e−7 | 3.80e−6 |
| abs(x−y) | 1/3 | 1.67e−5 | 5.02e−5 | 5.70e−5 | 2.61e−5 |
| Indicator x+y < 0.7 | 0.245 | 5.62e−4 | 3.97e−4 | 4.06e−3 | 1.01e−2 |

For [naive_monte_carlo](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/naive_monte_carlo.hpp)
use one thread, finite [0,1]², no singular boundary transforms,
goal 0.01 and seeds 20261230 through 20261237. Use
[Boost.Random MT19937](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/mersenne_twister.hpp)
and [Boost.Multiprecision binary floats](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
from the same Boost checkout and license. Count calls and require
agreement with the reported total. Boost polls asynchronously.
Kiln takes exactly 65,536 points per seed. For x+y² the mean is
5/6 and variance 31/180. Require absolute deviations within seven
theoretical standard errors and reported errors within 5% of
√(31/(180n)). Kiln reached 1.81 standard errors and 0.72% relative
error or less. Boost took 15,593,473 to 15,853,569 calls in the
recorded run and reached at most 1.91 standard errors and 0.021%.

Independently replay Kiln's stream using two successive low 26-bit
chunks per coordinate, first chunk high, adding half a bin on
the 2⁻⁵² grid. Evaluate in binary64 with contraction off and sum
both moments in `cpp_bin_float_quad`. Means, standard errors rounded
to binary64 and the next word agreed for all eight seeds.

For observation-level checks reset a UInt64 state to 20261230 per
panel. Before each observation apply s ← 6364136223846793005 s +
1442695040888963407 modulo 2⁶⁴. Retain the sign and fraction and
set the exponent field to e. Reuse each sample for volumes 1,
2^(1023−e) and 2^(e−1023). Check result bits or overflow.

- For each e = 0,…,2046 take two observations and use their
  half-sum and absolute half-difference in quad precision. Rounding
  variance first missed 1,352 ties. Direct integer root rounding
  agreed in all 6,141 cases including 512 overflows.
- For every third e starting at zero take 3, 7, 17 and 31 fresh
  observations in that order. Compare both moments and the final
  uncertainty formula using `cpp_bin_float_100`. All 8,196 results
  agreed including 684 overflows.

### Boost.Math elliptic complements

Use Boost [b814cc4](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt),
with [Multiprecision](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
and the linked Math headers. Compare identical binary64 arguments
at `-O3` without contraction. Retain the native double comparison
separately from higher precision. Compute the latter with
`cpp_bin_float_quad` and round to binary64 on output.

For [ellint_rg](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rg.hpp)
use all ordered triples of zero, the two smallest and the greatest
positive subnormals, the least normal, 10⁻³⁰⁰, 2⁻¹²¹, 2⁻¹²⁰, 2⁻¹¹⁹,
10⁻⁸, 1/2, one and both neighbors, two, 10¹⁵⁰, 10³⁰⁰ and the
greatest finite value. Append 32,768 triples. Start UInt64 s at
20261230 and set s ← 6364136223846793005 s + 1442695040888963407
modulo 2⁶⁴ before each coordinate. Use its low 52 bits for the
fraction and the high 12 bits modulo L plus (2047−L)/2 for the
exponent field. Use L = 121 on even zero-based triples, 2047 on
odd. Force the first coordinate of every 17th triple to zero
starting at zero, still consuming its word.

A run with the default iteration cap stalled within the subnormal
panel. Use `max_series_iterations<2048>` for all RG comparisons.
Evaluate quad both directly and after dividing by the maximum and
rescaling by its square root, handling all-zero separately. They
agreed to one binary64 step, as did direct x86 long double against
unscaled quad. Kiln met a 3×10⁻¹⁴ relative budget on all 38,600
triples, with positive zero at the origin and maximum observed
relative error below 1.06×10⁻¹⁵. In a separate direct binary64
Boost run (53-bit evaluation) 3,644 calls threw, 2,051 returned
NaN and 325 more fell outside budget. For example RG(0,t,2t) at
the least positive subnormal t gave 1.74575×10⁻¹⁶² in that run
and 2.12284×10⁻¹⁶² in both higher precisions and Kiln.

For [ellint_d](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_d.hpp)
use the same 2,048-iteration policy with `cpp_bin_float_100` to
resolve squared cosines at the unit pole. For the high-precision
comparison only, pass the binary64 quarter Q = π/2 as a complete
call. Compare rejection or overflow separately. Accept 3×10⁻¹³
relative error plus four least subnormal units.

* For k = i/513, i from −512 to 512, test complete and angles
  −17.125, −Q/2, −0.01, 0, 10⁻¹⁰⁰, 10⁻⁷, Q, 3.625, 2⁴⁹, 10²⁸⁰.
* For k = 1−2⁻ⁱ, i from 1 to 53, test complete, Q−2⁻ʲ for
  j from 0 to 60, the successor of Q, 3Q, 5Q and −10¹⁸.
* For x = 2⁻ⁱ, i from 0 to 1074 by two, test complete at x and
  angle x with moduli x and 1. For k = 2ⁱ from i = 28 through
  1023 by five, use angle 1/k and both neighbors. Finish at k = 1
  with Q's predecessor, and k = 0.99 with the greatest binary64.

All 16,989 cases met budget, including 201 rejected inputs and
one overflow. Maximum relative error on nonzero results was
below 1.50×10⁻¹⁵. The direct 53-bit Boost call missed the
high-precision budget or status on 1,532 cases, including small
arcs and inputs close to a pole. Native tests distinguish the
complete unit pole from an arc outside the real domain.

For [Jacobi zeta](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/jacobi_zeta.hpp)
compare modulus and amplitude in radians. Use the same policy and
100-digit arithmetic as for D. For angles beyond Q reduce by the
nearest multiple of π in a 420-decimal-digit `cpp_bin_float` before
the higher-precision call. Use |k| for the even continuation and
exact zero at ±Q, ±2Q and k = 0. For the direct double call pass
the original signed modulus and binary64 angle. Use 8×10⁻¹³ relative
plus four least subnormal units as the comparison budget.

The amplitude panel uses 15,930 pairs.

1. For i from −256 to 256 take k = i/256 and angles −17.125, −2Q,
   −Q, −Q/2, −0.01, −10⁻³¹⁰, 0, 10⁻¹⁰⁰, 10⁻⁷, Q, 2Q, 3.625,
   2⁴⁹, 10²⁸⁰ and the greatest finite value.
2. Repeat the k = 1−2⁻ⁱ angle sweep for D, omitting complete calls.
3. For x = 2⁻ⁱ from i = 0 through 1074 by two, test k = x at
   0.75, Q's predecessor, 3.75 and x. Also use angle x with
   k = 1, 0.75 and the predecessor of one.
4. Reset the RG generator and use one word per exponent field
   e from 1023 through 2046. Preserve sign and fraction and replace
   the exponent with e for the angle. Take k = 0.75 for odd e and
   the predecessor of one for even e.

All native cases met budget with at most six binary64 steps.
The direct Boost call rejected 15 cases at −1 and missed budget
on 2,468 canonical endpoints and 603 other inputs. For k = 2⁻³⁵⁸
and phi equal to k or either neighbor, evaluate the defining
difference of [first](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_1.hpp)
and [second](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_2.hpp)
kinds in 520 decimal digits. The central value in least subnormal
units lies 7.86×10⁻²¹⁷ below 1/2. All three rounded outputs agree
after specializing the small-modulus coefficient.

For [Heuman's lambda](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/heuman_lambda.hpp)
use the same 15,930-pair amplitude panel and budget. For the
high-precision calculation add twice the signed count of removed
π periods. Use the linear identity at |k| = 1 and signed one or
two at ±Q or ±2Q. On all other reduced arcs check the 100-digit
reference to 10⁻⁴⁸ relative against the complementary first- and
second-kind identity in [the contract](elliptic-complements.md).
All Kiln calls met budget with maximum relative difference below
7.78×10⁻¹⁶ and at most seven binary64 steps. Direct binary64
Boost calls on the original inputs rejected 1,614 cases and
missed budget on another 48. Endpoint and outside-quarter domains
differ, particularly where 1−k² rounds to one.

## Boost.Accumulators weighted tails

Use the [Boost tree](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Take [Accumulators](https://github.com/boostorg/accumulators/tree/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics)
at the linked gitlink, including `stats.hpp`, `sum.hpp`, `tail.hpp`,
`tail_variate.hpp`, `tail_quantile.hpp` and `weighted_tail_quantile.hpp`.
Build a C++17 adapter with GCC 13.3, `-O3 -DNDEBUG -ffp-contract=off`
and the merged pinned headers. Compare against locked Mojo 1.3.0
`-O3 --fp-mode contract=off`. See [contracts](weighted-tails.md).

For s = 0…1023 use n = 17 + (37s mod 191), with full capacity
when s is a multiple of three and floor(n/2)+1 otherwise. Start
u at 20261230+s. Before each word replace u with
6364136223846793005u + 1442695040888963407 modulo 2⁶⁴.
For zero-based row i, take h = u >> 32, x = 256((h mod 201)−100)+i
and w = (1 + u mod 13)/4. On multiples of five replace x with
(h mod 7)−3 to force ties.

For each side and p = j/16, j = 1…15, stable-sort by extreme first
and compare integer quarter weights to the exact target. On covered
distinct keys also call `weighted_tail_quantile` with
`tag::tail<Side>::cache_size` set to the same capacity and double
sample and weight. All 16,576 such results agreed. Compare tied rows
against the stable model because heap tie order is unspecified in
Boost. All 4,157 ties-panel results and 9,987 missing queries agreed,
checking weight, index and rank as well as value for every hit.

For a separate exact comparison use [Multiprecision cpp_int.hpp](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp)
with checked 8,192-bit signed integers. Use the same seeds and capacity
rule with n = 11 + (37s mod 23). For each row draw a then b. Preserve
a's binary64 sign and fraction with exponent field (a >> 12) mod 2047.
On multiples of four use (a mod 7)−3 instead. For the weight use b's
fraction with low bit set, positive sign and exponent field
(b >> 12) mod 2047. On multiples of five alternate fields 0 and
2046 starting at 0. Use the two smallest positive binary64 values,
10⁻³⁰⁰, 10⁻¹⁶⁰, 10⁻³⁰, .01, .1, 1/3, .5 and both neighbors,
.7, .9 and the predecessor of one. Scale weights and probabilities
by 2¹⁰⁷⁴, stable-sort and compare integer cross products. All 28,672
results agreed, including the exact bits of 19,637 covered cuts.

For whole-row means include `weighted_tail_mean.hpp` and
`tail_mean.hpp`. Request `non_coherent_weighted_tail_mean<Side>`.
Repeat both panels. Compare the first to the integer dot product
divided by the sum of quarter weights through the crossing row.
All 16,576 eligible Boost calls agreed exactly. In the exponent
panel, binary-search the positive binary64 encodings for the largest
value no greater than the exact absolute mean by cross multiplication.
Compare twice the numerator with the sum of adjacent scaled values
times the denominator, select the even encoding on a tie, then
restore the sign. This checks rounding independently of long division.
All 59,392 query results across the two panels agreed bitwise or
raised the expected missing-prefix error.

For associated variates enable
`BOOST_NUMERIC_FUNCTIONAL_STD_VECTOR_SUPPORT` before including the
framework. Include `variates/covariate.hpp` and
`weighted_tail_variate_means.hpp`. Request absolute and relative
weighted tail variate means for a `std::vector<double>` attached
as `covariate1`. Only query covered prefixes. The missing-prefix
branch for floating output in the linked header can repeat without
advancing the index or leaving its loop.

Use columns (7i−16, 3x−5, (i mod 9)−5) in the quarter-weight
panel. All 16,576 eligible absolute triples matched Boost exactly.
The relative triples agreed within two binary64 steps against a
four-step allowance. Boost multiplies a rounded mean by the
weight sum to recover the denominator. The exact model divides
the column dots by the sample dot directly. Two tied queries had
zero denominators. In the exponent panel use (w, −x, (i mod 9)−5)
and the same midpoint search, with 2¹⁰²⁴ for the neighbor above the
largest finite number. All bits and errors in the two panels
matched the integer models, including 1,627 relative overflows.

For coherent weighted interpolation, `tail_mean.hpp` supplies
a unit-weight estimator and `weighted_tail_mean.hpp` supplies
the whole-row estimator. No equivalent weighted fractional
operation was identified. Defer that direct comparison. Repeat
the two variate panels with an independent budget scan. Multiply
the quarter units by 16 or the exponent-panel units by 2¹⁰⁷⁴
and consume the lesser of each row weight and the unused budget.
Check the sample and each column, absolute and relative, with the
same integer midpoint rule. All 59,392 queries agreed, including
1,554 relative overflows. The native tests also duplicate integral
weights into individual rows and compare against `TailSummary.mean`.

## Boost.NumericConversion floating destinations

For [checked floating casts](float-conversion.md) use the
[Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use [Numeric Conversion](https://github.com/boostorg/numeric_conversion/tree/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion)
`cast.hpp`, `converter.hpp`, `converter_policies.hpp` and
`detail/converter.hpp`. The built-in integer-to-float checker
assumes range coverage. Use direct `boost::numeric_cast` on
integer types up to 64 bits for float and double, and a separate
integer model for all pairs. Defer direct comparisons for binary16
and extended integers where the built-in type assumptions differ.
Build the external C++17 adapter with GCC 13.3 and
`-O3 -DNDEBUG -ffp-contract=off` against the merged pinned headers.
Compile Kiln with locked Mojo 1.3.0 and `-O3 --fp-mode contract=off`.

For each signed and unsigned width 8, 16, 32, 64 and 128, and each
destination, reset u to 20261230. Generate two consecutive words
per q = 0…4095 using the [tail recurrence](#boostaccumulators-weighted-tails).
Concatenate high then low, replacing these ranges before narrowing
to the source type modulo its width in two's complement.

| q | Replacement |
|---|---|
| 0…511 | q−256 |
| 512…1023 | 2^floor((q−512)/4) + (q mod 4)−2 |
| 1024…1279 | 65504 + q−1152 |
| 1280…1535 | −65504 + q−1408 |
| 1536…1791 | (2²⁴−1) × 2¹⁰⁴ + q−1664 |

Compare to [Multiprecision](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp)
`checked_int256_t` magnitudes. Check the exact input range,
then retain the high 11, 24 or 53 bits. Use `bit_test` on the
guard bit and `lsb` to distinguish a tie from a larger residue.
Increment on a tie with odd retained coefficient. Restore scale
and sign, then compare the binary64 bits after widening. All
122,880 cases agreed, including 102,884 successful conversions
and 65,536 direct Boost calls.

For the nine floating pairs reset u to the same seed per pair.
For q = 0…65535 generate one word. Take q itself as raw binary16.
For the wider source let F be 256 or 2048 exponent fields. Use
q mod F for the field and the low bit of floor(q/F) for sign.
For h = floor(q/(2F)) mod 8, take fraction 0, 1, all ones minus
one, all ones for h = 0…3. Otherwise use the low fraction bits
of the word. Compare all finite float/double pairs directly to
`boost::numeric_cast`, including its directional exceptions.

Use the same Multiprecision header with checked unsigned 128-bit
integers. Decode the source as an integer coefficient times a
power of two. Compare at the exact finite endpoint and align the
coefficient to the destination binade or subnormal spacing. Divide
by a power of two, using the remainder to round ties to even.
Restore the original sign bit even on zero. All 589,824 cases
agreed, with 493,136 successes, 7,008 nonfinite errors and 89,680
overflows. The 261,568 eligible Boost comparisons all agreed.

Repeat both destination panels under `.exact` and `.saturating`.
For integers shift the rounded coefficient back and compare the
result with the original magnitude. For floats test for any nonzero
residue before rounding. Reject all nonfinites and handle finite
overflow before inexactness. Replace a finite overflow by the
signed endpoint only in saturating mode. No directly equivalent
built-in Boost policies were identified for these two modes.
All 712,704 pairs of results agreed with the Multiprecision model.
The integer panel rejected 33,118 in-range values as inexact, the
floating panel 104,020.

For masks and batches, no equivalent Boost.NumericConversion
group API was identified. Check against the scalar policy results
for all 13 sources, three destinations, five widths and three
policies. On the AMD matrix run use the same generator and draw
two words for each of 1,025 positions. Start with small integers
and mix in raw floating patterns, infinity, NaN and integers near
the binary16 and binary32 endpoints. Skip the first position and
compare all 1,024 lanes per configuration with inactive holes.
Use offsets 1 through 970 by 17 and lengths (7 × offset) mod 41
to check ordered span outputs and first errors. All 585 variants
agreed. Durable tests also cover the pinned stdlib cast on valid
inputs, every position of the first invalid value in a short span,
and inactive lanes with invalid values.

## Boost.MultiArray signed views

For [indexed tensors](indexed-tensor.md) use the
[Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use [Boost.MultiArray](https://github.com/boostorg/multi_array/tree/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array)
`multi_array_ref.hpp`, `base.hpp`, `index_range.hpp`,
`storage_order.hpp` and `view.hpp`. Compile the C++17 adapter on
AMD with GCC 13.3 and `-O3 -DNDEBUG -ffp-contract=off` against
the pinned headers, including the superproject's
[Functional](https://github.com/boostorg/functional/tree/3c468dd0246577c20c3d6f88b2d42be92adaafa6)
dependency. Build Mojo 1.3.0 with `-O3 --fp-mode contract=off`.
Compare valid coordinates only. Directly test invalid inputs,
lifetime errors and extreme labels in Mojo.

Initialize 10,000 machine integers by position. Start data at
4,096 to keep even the adjusted C++ origin inside this allocation.
Vary x = 1…4, y = 1…5, z = 1…7. Make a `multi_array_ref` of shape
(x,y,z+2) and slice the last axis to [0,z). In Kiln borrow (x,y,z)
with two padding elements. Use `reindex` for every triple of bases
from (−3,0,9), (−7,0,5), (−11,0,2) respectively. Visit each point
in logical row-major order and compare the C++ address difference
from the storage start and cell value with Kiln's offset and
indexed read. All 113,400 pairs agreed.

For reversal use the same sizes and guard offset without padding.
Apply all six axis permutations and eight reversal masks, followed
by labels (−3,5,−11). On Boost construct the permuted extents
with `general_storage_order<3>`. List axes from innermost to
outermost, using the inverse permutation to locate each original
axis. Use ascending flags where the corresponding output axis
is not reversed. Every one of the 201,600 address and value pairs
agreed.

For signed selection borrow shape (7,11) at offset 4,096 and
reindex to (−3,5) after choosing each of four axis directions.
Use every valid start and every pair of nonzero steps with
magnitudes up to four and five respectively. For Boost take
`index_range(start,finish,step)` with finish one past the last
label for a positive step or one before the first for a negative
step. In Mojo enumerate until outside the axis to get the count.
Compare the two output extents and all positions in zero-based
order. All 24,640 shapes and 176,352 address and value pairs agreed.

For nested slices start with (5,7,9) at the same offset and
all eight axis directions. For each of eight step-sign choices
take the full first axis and every other position of the next
two axes from the corresponding ends. Reindex to (−3,5,11).
Fix the middle label in turn to 5…8. Reverse the first remaining
axis and take labels 11,13,15 on the second. Fix each row and
reverse its three elements. Use scalar indices alongside Boost
index ranges to remove axes and compare every final absolute
offset and value. All 3,840 pairs agreed. Four Kiln probes
separately rejected mutation through an immutable projection,
use after moving the owner, width 32 and fixing the only axis.

## Boost.QVM exact integer matrices

For [exact matrices](exact-matrix.md) use the
[Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and its [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Inspect [QVM](https://github.com/boostorg/qvm/tree/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm)
`mat.hpp`, `mat_operations.hpp`, the dimension specializations
and `detail/{determinant_impl,cofactor_impl}.hpp`. For exact
comparison use [Boost.Multiprecision](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp)
`cpp_int`. Compile the C++17 adapter on AMD with GCC 13.3 and
`-O3 -DNDEBUG -ffp-contract=off`. Compile locked Mojo 1.3.0
with `-O3 --fp-mode contract=off`.

At each size n = 1…8 take q = 0…95. Reset u to 20261230+q and
advance the [tail recurrence](#boostaccumulators-weighted-tails)
once per row-major position. For q < 64 use the unsigned high
word modulo 13 minus six. Otherwise interpret u as signed Int64
in two's complement. Replace q = 0,1,3 with identity, zeros and
ones respectively. For q = 2 or 71 and n > 1 replace the last
row by the first.

Compute the determinant and each deleted submatrix determinant
in row-major deletion order. Use independent fraction-free
elimination in cpp_int. At each column swap in the first nonzero
pivot when needed and track the sign. Return zero if none exists.
Update each trailing entry by the two-by-two determinant with the
pivot divided by the previous pivot, initially one. The final
signed pivot is the determinant. Set the empty determinant to one.
For q < 64 and result dimensions 2 through 5 also compare directly
with QVM `determinant` on signed 64-bit matrices. All intermediates
fit for this bounded panel. All 20,352 results agreed, including
5,760 direct QVM calls. Negative probes rejected rectangular,
nine-row and floating input matrices.

Repeat the panel for signed cofactors. Apply the checkerboard sign
to each reference minor and check both the individual Mojo result
and the entire table. For q < 64 at n = 3, 4 and 5, also evaluate
QVM's internal `qvm_detail::cofactor_impl` on Int64 inputs. Its
generic helper requires subdeterminants of size at least two.
All 19,584 entries matched, including 3,200 internal QVM results.

For adjugates transpose the reference cofactor indices and emit
the determinant first. Use QVM's `transposed` in
[`map_mat_mat.hpp`](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/map_mat_mat.hpp)
on the same bounded cofactor subset. The paired and standalone
adjugates agreed, as did all 20,352 emitted results including
3,200 transposed QVM entries.

For inverses use independent Gauss–Jordan elimination over
`cpp_rational`, augmenting by the identity. Swap in the first
nonzero pivot, normalize its row and eliminate all other rows.
A missing pivot indicates singularity. For dimensions two through
four also run QVM `inverse` on
`number<cpp_rational_backend,et_off>` and specialize
`boost::qvm::is_scalar` for that type. Use the generated
`gen/mat_operations{2,3,4}.hpp` overloads. Compare every reduced
numerator and denominator and catch `zero_determinant_error`.
All 18,715 entries of 728 inverse matrices agreed. All 40
singular cases were rejected. The QVM subset covered 2,617
entries and 18 singular cases.

## Boost.GIL intensity maps

Use [Boost HEAD](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [GIL](https://github.com/boostorg/gil/tree/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil)
at the linked commits under the
[Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use `histogram.hpp` and `image_processing/histogram_matching.hpp`.
Build as in the [matrix panel](#boostqvm-exact-integer-matrices).
The pinned Mojo standard library has no image matching routine.

The comparison uses a **guarded adapter**. The upstream histogram
overload looks up the next key even when the current key is
already last. Copy the header into the ignored harness with
its license intact. At line 101 prepend
`start + 1 < std::ptrdiff_t(ref_keys.size()) &&` to the comparison
inside the if condition, followed by one space. Include this copy
directly. Omit the GIL umbrella header and verify dependencies
with `-MD`. The resulting SHA-256 is
`99499d70794266e64b059c406b7d02b8e8bfd3fd84e3b36f4079266b9a41c649`.
Discard the initial run whose include order selected the original
header. All results below for matching refer to the adapter.

Initialize u = 20261230 and use the [tail recurrence](#boostaccumulators-weighted-tails)
continuously. For q = 0…511 take N = 2^(q mod 10) and
M = 2^(floor(q/10) mod 10). Take the high 32 bits of each new u
modulo 256. For the N source values instead reduce modulo four
when q is divisible by four. For the following M reference values
reduce modulo five when q is divisible by five. Build sparse
`histogram<uint8_t>` counts by incrementing `h(value)` once per
sample. Call the three-histogram overload of `histogram_matching`,
check the destination sum and apply its map in source order. The
power-of-two sample sizes ensure exact CDF scaling in binary64.
All 52,176 output bytes matched width eight on AMD. Unused levels
and empty distributions are tested with the native model.

For E282 reset u to 20261230 and use the same generator, always
reducing the high word modulo 256. At q = 0…511 select source
and reference orders by q mod 4 and floor(q/4) mod 4 respectively
in RGB, BGR, RGBA, BGRA order. Generate all source bytes followed
by all reference bytes, with N = 2^(floor(q/16) mod 9) and
M = 2^(floor(q/48) mod 8). Copy the source. Run the same guarded
sparse matching procedure three times for red, green and blue and
overwrite just those channels. All 87,584 bytes agreed with the
native width-eight result including retained alpha.

For E283 use the unmodified `image_processing/adaptive_histogram_equalization.hpp`
and `image_processing/histogram_equalization.hpp` at the same GIL
revision. Test `detail::clip_and_redistribute` on a dense
256-key histogram with N = 4096 and fraction f/256. GIL searches
for a threshold and redistributes a floating quotient. Kiln
enforces an integer cap with a conserving final partial round.
These rules agree on the following whole-round cases.

For q = 0…511 set j = q mod 4, f = 1+2^j, d = 7+j, and
t = 16f−d. Start p at 2^(floor(q/4) mod 7) and halve it until
pt ≤ 4096−256d. Assign t+256d/p units to each of the first p
bins. Divide the remaining mass as evenly as possible among the
other bins, one extra unit at each of the earliest positions
for the remainder. Permute bin i to ((2q+1)i+q) mod 256.
There are exactly 256d units above t and the other counts are
below t. Check GIL's actual threshold times N equals t before
redistributing. Verify the total and call `histogram_equalization`
on the new histogram. Compare every bin count and every intensity
of the native map for a 64×64 image with those counts. All
131,072 pairs agreed.

A separate threshold check at q = 0 with d = 8 yielded 23 in
GIL and the exact whole-round threshold 24. The GIL search can
stop with the last singleton interval unevaluated. This case is
outside the matching subset. Use the independent round-by-round
model for all distributions, including partial rounds.

For E284 compare GIL `non_overlapping_interpolated_clahe` on
full odd-sized tiles with unit bin width, clip fraction one and
no mask. The reference uses integer centers and pads the image.
In a licensed local copy of `adaptive_histogram_equalization.hpp`
skip unused padded tiles before making a subimage. Otherwise the
routine can try to normalize zero histogram mass. Immediately
before `auto img_view = subimage_view(` insert the following
line with the same indentation.

```cpp
                    if (j - sample_x1 < top_left_x || j - sample_x1 >= bottom_right_x || next * tile_width_y >= bottom_right_y) continue;
```

The adapted header SHA-256 is
`fcf8da01e7ba9d9e1f5562a444bf1f721b6f3ddd5e9bd91ab817284d0368b9a7`.
Include `boost/gil/typedefs.hpp` and this copy directly, verifying
the dependency list. Use `gray8_image_t` for both views. Reset u
to 20261230 and use the same generator as E282. For q = 0…95 set
tile width 3+2(q mod 4) and height 3+2(floor(q/4) mod 4).
Use 3+(q mod 3) columns and 2+(floor(q/3) mod 4) rows of tiles.
Generate all bytes in row order. Compare against width eight
with factor 256.

Independently count values at or below each pixel key in each
surrounding tile and floor the scaled CDF. Clamp coordinates to
the outside centers and form the exact four integer weighted
products before dividing and flooring once. Require exact native
agreement. Allow GIL's long double interpolation followed by a
truncating cast to fall one unit below an exact integer only.
All 50,304 native bytes agreed with exact evaluation. GIL agreed
on 50,002 and was one lower at 302 integral values. Even tile
sizes, partial edges and integer clipping use the native model.

## Boost.Math mixed partials

For [mixed jets](mixed-jet.md) use the
[Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Boost.Math autodiff.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/autodiff.hpp)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Build on AMD with the [exact matrix panel flags](#boostqvm-exact-integer-matrices).
The pinned Mojo standard library has SIMD elementary functions
and fixed arrays. It has no matching automatic differentiation API.

For each of widths 1, 2, 4 and 8 take q = 0…2047, x = ((q mod
64)−32)/16 and y = (floor(q/64)−16)/8. Use
`make_ftuple<double,2,2>(x,y)` and extract `derivative(i,j)` in
order (0,0), (1,0), (0,1), (2,0), (1,1), (0,2). Emit the same
fields per native lane in ascending point order. For dyadic
polynomials multiply by 2²⁰ and require exact integers before
comparing. Otherwise use round-trip precision and absolute error
at most 2e−11 × (1+|reference|) for each field.

For E285 compare x+x−y, xy+x−y and −(x+y). Seed the xy term in
Mojo with gradient (y,x) and packed curvature (0,1,0).
Boost differentiates the product directly. All 147,456 fields
agreed exactly. Negative compilation probes rejected dimensions
zero and 17 and SIMD width 16.

For E286 compare x²y+y²x+(xy)² exactly and compare (x+y)/(y²+1)
and (xy+x²)/(x²+y²+1) with the stated tolerance. All 49,152
polynomial fields agreed exactly. Across the 98,304 rational
fields the respective maximum absolute differences were
8.89e−16 and 4.45e−16 rounded upward.

For E287 let u = xy+x+7. Compare exp(xy), log(u), sqrt(u), sin(u),
cos(u) and sin(xy)exp(x+y)+sqrt(log(u)). All 294,912 fields met
the budget. Maximum absolute differences in order were below
2.85e−14, 8.89e−16, 3.34e−16, 8.89e−16, 8.89e−16 and 2.85e−14.
A negative compilation probe rejected a first-order primitive in
place of a second-order rule.

For E288 extend the same grid through q = 2050. Let
z = (((37q+11) mod 31)−15)/4. Use
`make_ftuple<double,2,2,2>(x,y,z)` for x²y+y²z+xz+z³. Emit the
value, three first derivatives in coordinate order and all nine
second derivatives in row order, including both copies of each
off-diagonal. For row i and column j request the derivative
multi-index eᵢ+eⱼ. Feed native batches from a contiguous span
of triples starting after one guard scalar. All 106,652 fields
matched exactly at the dyadic scale. A compile probe rejected
batch width 16.

## Boost.Interval elementary functions

For [elementary enclosures](interval-elementary.md) use the
[Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Boost.Interval](https://github.com/boostorg/interval/tree/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval)
`transc.hpp`, `rounded_transc.hpp`, `rounding.hpp`, `hw_rounding.hpp`
and `constants.hpp`. The independent high-precision check uses
[Boost.Multiprecision cpp_bin_float.hpp](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp).
These sources use the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).

Use the [exact matrix panel procedure](#boostqvm-exact-integer-matrices)
on AMD with additional GCC flags `-frounding-math -fno-fast-math`.
Select `interval<double, policies<save_state<rounded_transc_std<double>>,
checking_base<double>>>`. Emit input and result bit patterns, ignoring
the sign of zero in comparisons. Separately compute a high-precision
point result, convert it to binary64 and compare the converted value
back at high precision. Take the neighbor in the direction of the
difference to obtain a bracketing pair. Require the Kiln bounds to
contain the pair. Report additional width and Boost.Interval coverage
separately. This finite-precision cross-check complements the proof.
The hardware rounding policy depends on system math behavior.

Use a common point panel. Take k/16 for k = −12,800…12,800. For
each exponent field 0…2,046 use both signs with fraction field 1.
Then take 4,096 words of the [tail recurrence](#boostaccumulators-weighted-tails)
seeded with 20261230. Reinterpret the updated words as binary64,
keeping finite inputs, for 33,790 points in total.

For E289 use `cpp_bin_float_100` for exp, with analytic brackets
for |x| < 2⁻⁵⁵, x ≤ −1075 and x ≥ 1024 as in the
[exponential proof](interval-elementary.md#e289--natural-exponential).
Kiln matched all 33,790 pairs. Boost.Interval matched 32,779 and
missed coverage of 371 pairs. For example, both of its bounds at
−705.25 were the lower neighbor of the high-precision result.

For E290 take the strictly positive common points, every 2ᵏ
for k = −1074…1023 and the bit pattern of 1.0 plus each integer
−4,096…4,096. Use `cpp_bin_float_100` for log. Kiln matched
all 27,199 bracketing pairs. Boost.Interval contained every
pair and matched 27,198 exactly. Test domain cuts separately
in the native suite.

For E291 use the common panel and both signs of the largest finite
value. For k = 1…1024 also multiply k by the binary64 pattern
0x3ff921fb54442d18 and take the resulting pattern plus each
integer −3…3. For sine use analytic tiny bounds through 2⁻²⁷,
100 decimal digits through 2⁶⁰ and `cpp_bin_float<400>` beyond
that magnitude. Convert the last result to 100 decimal digits
before extracting neighbors.

Check wider intervals by taking the endpoint hull and enumerating
integer multiples of π/2 in the interval using 100 decimal digits
and [Boost.Math constants](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/constants/constants.hpp).
Add the exact value at each such multiple. Use [−1,1] for spans
at least seven radians.

- Let t be the same binary64 multiple with k = −1024…1024.
  Pair its immediate neighbors. Also add offsets (−1/8,1/8),
  (1/8,49/8) and (1/16,101/16) to t.
- For k = 0…54 take 64 adjacent pairs starting at 2ᵏ.
  Include their negatives with endpoints exchanged.
- From the same seed use 8,192 recurrence words u. Set the
  left endpoint to (u >> 24)/262144 − 2097152 and add the low
  sixteen bits divided by 8192 for the right endpoint.

Kiln matched all 40,960 point and 23,428 interval brackets.
Boost.Interval matched 47 and 6,556 respectively, with 3,622 and
1,061 failing to cover the high-precision brackets on this build.

For E292 repeat the E291 panels with cosine, using the tiny cosine
bounds and the shifted integer extrema. Kiln matched all 40,960
point and 23,428 interval brackets. Boost.Interval matched 54 and
6,496 respectively, with 7,797 and 1,120 missing coverage. The
discrepancies motivate checking comparable timing inputs individually.

## Boost.Histogram mixed axes

Use the [Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Boost.Histogram](https://github.com/boostorg/histogram/tree/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Read `axis/integer.hpp`, `axis/regular.hpp`, `axis/variable.hpp`,
`axis/category.hpp`, `histogram.hpp`, `algorithm/reduce.hpp` and
`algorithm/project.hpp`. Use the [exact matrix build procedure](#boostqvm-exact-integer-matrices).
The [mixed histogram API](mixed-histogram.md) keeps upper edges
exclusive. Boost regular axes without overflow can instead put an
exact upper edge in the last bin. Use default flows for shared runs.

Construct an integer axis [−3,5), eight regular bins on [−2,2),
variable edges [−4,−2,0,0.25,3,7] and integer labels [17,−2,31,9].
Use `make_histogram_with` and a UInt64 vector. For i = 0…65,536
draw four successive high 32-bit words from the
[tail recurrence](#boostaccumulators-weighted-tails) seeded with
20261230. Apply the following operations in signed arithmetic.

- Reduce the first modulo 14 and subtract six.
- Reduce the second modulo 25, subtract twelve and divide by four.
  Use NaN if 71 divides i.
- Reduce the third modulo 57, subtract twenty and divide by four.
  Override with −∞, +∞ or NaN if 73, 79 or 83 divides i,
  respectively, with later overrides taking precedence.
- Use the fourth modulo six to select from [17,−2,31,9,10,−7].

For E293 compare the four logical indices from the Boost tuple
of axes with `MixedAxes.indices`. All 262,148 fields agreed exactly.
Separate compiler probes rejected rank zero, indexing past the
last axis and an integer in a string coordinate.

For E294 repeat E293. Fill a count histogram and a second one
from `make_weighted_histogram` with `weight(((i mod 19)−9)/8)`.
Use `make_histogram.hpp`, `weight.hpp` and
`accumulators/weighted_sum.hpp`. Iterate logical indices including
flows in nested axis order, last axis fastest. Compare count,
64 times weight sum and 64 times sum of squares as integers.
All 10,500 fields agreed exactly.

For E295 reuse both E294 tables. Independently visit every nonempty
half-open window of each axis, keeping the others unchanged. Compare
`algorithm::reduce` with `algorithm::slice` in modes `shrink` and
`crop` against `slice[d,8]` in modes `to_flows` and `discard`.
Compare the E294 triples for lost first, using differences of
`algorithm::sum` from `algorithm/sum.hpp`, then for every stored
output cell. These dyadic sums are exact. All 1,127,982 fields
agreed across 194 reductions of both tables. Compile probes also
rejected a nonexistent dimension and width three.

For E296 visit every permutation of every nonempty subset of
the four E294 axes. Pass their zero-based indices as unsigned
integral constants to `algorithm::project`. Repeat for
`coverage::all` and `coverage::inner`, mapped to native
`inner=False` and `inner=True` at width eight. Compare every
triple in projected axis order with flows, even if excluded
from input traversal. All 577,092 fields agreed for 128 selections
and coverage modes. Compile probes rejected empty, negative,
out-of-range and repeated selections and width three.

## Boost.Charconv 128-bit integers

Use the [Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Boost.Charconv](https://github.com/boostorg/charconv/tree/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use the [exact matrix build procedure](#boostqvm-exact-integer-matrices).
The [earlier integer panels](#arbitrary-base-integers) cover
8–64 bits. For 128 bits read `to_chars.hpp`, `from_chars.hpp`,
`detail/to_chars_integer_impl.hpp` and
`detail/from_chars_integer_impl.hpp`. These integer overloads
are header-only. Require `BOOST_CHARCONV_HAS_INT128`.

Start from state 20261230 and use the [tail recurrence](#boostaccumulators-weighted-tails).
For each base 2 through 36 in order, and each i = 0…1,024,
take two whole successive states as the high and low halves of
a 128-bit word. Override the first six words in each base with
0, 2¹²⁷, 2¹²⁷−1, 2¹²⁸−1, 2⁶⁴ and 2⁶⁴−1, in order.
Continue the recurrence across bases.

For E297 interpret the word as two's complement
`boost::int128_type`. Write `to_chars` into 129 available bytes,
requiring success. Compare the exact spelling and a second copy
with letters converted to ASCII uppercase. Check both cases at
widths 1, 8, 16 and 32. All 71,750 strings agreed. Compile probes
reject width four and a floating-point source.

For E298 reset the generator and use `boost::uint128_type`
with the same bits. Compare both cases at all four widths.
All 71,750 unsigned strings and the repeated 71,750 signed
strings agreed.

For E299 repeat each generator from its initial state, signed
then unsigned. Uppercase the spelling when i is divisible by
three. Insert (17i mod 65) zeros after any minus. Append a zero
when i mod 5 equals one and another 97 zeros if i is divisible
by 13. Append `?tail`. Immediately after i = 0 in each base add
the 15 literal fields from F006 in the same order. Compare
`from_chars` with all four native widths, recording success,
syntax or range, consumed bytes and, on success, the high and
low words interpreted as unsigned. Independently scan the
digit prefix, parse with BigInt, apply the exact signed or
unsigned bounds and export the magnitude of the result modulo
2¹²⁸. All 72,800 native results agreed with the independent
model, including 54,677 successes, 624 syntax failures and
17,499 range errors.

GCC 13.3 with `-std=gnu++17` also agreed on all 72,800.
In the initial strict `-std=c++17` build, 605 signed nondecimal
range errors returned success in Boost. All other records
agreed. In `detail/from_chars_integer_impl.hpp`, when
`__GLIBCXX_TYPE_INT_N_0` is absent, a nondecimal signed 128-bit
conversion doubles the quotient threshold. For example, with
base two and i = 1, the signed minimum followed by an extra
zero represents −2¹²⁸. The strict build consumed all 147 bytes
and returned zero. Use the GNU mode for shared overflow timings.

For E300 replay E297 and E298. Use `to_chars` to obtain the
lowercase spelling and length n, then supply exactly n and
n−1 bytes at offset 1+(i mod 32) in a 170-byte buffer. Require
the same spelling and end pointer on the exact fit and
`value_too_large` on the shorter buffer. Only Kiln promises
that failure leaves the buffer intact. Check this and all guards
against byte 160 at all four widths. The length, spelling and
short-buffer status agreed for all 71,750 words.

## Boost.Decimal special values

Use the [Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Boost.Decimal](https://github.com/boostorg/decimal/tree/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use the [exact matrix build procedure](#boostqvm-exact-integer-matrices).
Read `decimal64_t.hpp`, `cmath.hpp`, `detail/cmath/nan.hpp`
and `detail/write_payload.hpp`. Use `decimal64_t` without fast
math. Preserve the [finite decimal procedures](#boostdecimal-finite-quantities)
for existing operations.

For E301 visit positive then negative. Construct unsigned
coefficient zero with each exponent from −398 through 369 and
the explicit sign, then infinity via `numeric_limits`. Generate
8,193 payloads per sign using consecutive full states of the
[tail recurrence](#boostaccumulators-weighted-tails) seeded once
with 20261230. Reduce modulo 10¹⁵, overriding the first two
payloads per sign with 0 and 10¹⁵−1. Use unpadded digit strings
with `nan<decimal64_t>` and `snan<decimal64_t>` in order. Apply
unary negation for negative specials. Compare kind, sign bit,
`read_payload` (zero outside NaNs) and finite `quantexpd64`
(zero outside finite values). Require exact native text round
trips independently. All 137,240 fields agreed.

For E302 use `detail/cmath/fpclassify.hpp`, splitting the NaN
class with `issignaling`. Seed the same recurrence with 20261230.
For each sign and quantum in E301 order visit zero and, for
p = 10⁰…10¹⁵, magnitudes p, 10p−1 and p + (next state mod 9p).
Use unsigned coefficients and explicit sign. After each sign's
finite values append its infinity and quiet then signaling
NaNs at payloads 0 and 10¹⁵−1. Compare class, `isfinite`,
`isinf` and `isnan` for all 75,274 values. All 301,096 fields
agreed. Cross-check the six class totals at widths 1, 2, 4,
8 and 16 separately and require width three to fail compilation.

For E303 read `detail/cmath/comparetotal.hpp`. Construct the
following positive values in order, prepend their negations
in reverse and compare every ordered pair.

- Zero at exponents −398, −384, −383, −5, −1, 0, 1 and 369.
- Powers 10ᵉ at e in [−398,−397,−384,−383,−382,−255,−22,
  −1,0,1,22,255,368,369,370,383,384]. For d descending from 15
  to zero use coefficient 10ᵈ and exponent e−d whenever it
  lies in [−398,369].
- Infinity, then signaling and quiet NaNs, each with payloads
  0, 1, 9 and 10¹⁵−1 in that order.

For all 458² = 209,764 pairs, require the native total order
to match indices. For numeric comparison rank powers by signed
magnitude, coalesce both zeros and mark all NaNs unordered.
All numeric results agreed with Boost using `isnan`, `<` and
`>`. The predicate `total_compare <= 0` agreed with
`comparetotal` for all pairs without NaNs. Among pairs with
NaNs there were 5,360 differences. The header returns false
on 16 self-pairs, true on 32 positive-before-negative pairs
of different NaN kinds and true on 5,312 reversed pairs of
a number and a NaN. In the last case the ordering falls
through to the quantum test. Retain the independent order
table as the contract and exclude NaNs from shared total-order
timings.

For E304 read `cfenv.hpp`, `decimal64_t.hpp`,
`detail/cmath/fma.hpp` and `detail/cmath/frexp10.hpp`. Select
`rounding_mode::fe_dec_to_nearest`. Form the following list of
positive values and append their negations in the same order.

1. Zeros at exponents 0 and −398, then 1, 0.5 and 2.
2. The smallest positive subnormal, the largest finite value
   and infinity.
3. Quiet NaN with payload 42 and signaling NaN with payload 7.

For every ordered pair evaluate sum, difference, product and
quotient. For each third value evaluate `fma` on the triple.
Then generate 16,385 triples from the E301 recurrence reset
to 20261230. Use one state per operand. Take magnitude modulo
10¹⁶, exponent (state shifted right 12) mod 768 minus 398
and sign from the top bit. For i starting at zero, at multiples
of 7 replace x by list item i mod 20. At multiples of 11 replace
y by item floor(i/11) mod 20. At multiples of 13 replace z by
item floor(i/13) mod 20. Repeat the same four binary operations
and one fused operation per triple.

Compare kind, sign, magnitude or payload and exponent. Remove
trailing zeros on nonzero finite results from `frexp10` and
use zero exponent for zeros and specials. All 81,925 generated
results and 9,492 of the 9,600 table results agreed. The
108 differences all returned quiet NaNs. In 32 cases of
zero times infinity plus a quiet diagnostic, Boost returned
the invalid-form NaN. In 76 cases with a signaling addend
and a prior signaling operand, the result signs differed.
Kiln consistently chooses the first signaling operand and
gives input diagnostics priority. Test this rule separately
with distinct diagnostics at each position. Keep these cases
out of shared arithmetic timings.

## Boost.Units custom dimensions

Use the [Boost superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
and [Boost.Units](https://github.com/boostorg/units/tree/f39b667d7803a6428d869c0087d92128b1212685/include/boost/units)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use the [exact matrix build procedure](#boostqvm-exact-integer-matrices).
The [earlier SI checks](#boostunits) cover the fixed SI family.

For E305 read `base_dimension.hpp`, `base_unit.hpp`,
`derived_dimension.hpp`, `make_system.hpp`, `unit.hpp`,
`dim.hpp`, `detail/dimension_impl.hpp` and
`detail/dimension_list.hpp`. Define frame, tick and channel
base dimensions with IDs 501 through 503. Give their base
units IDs 511 through 513. Use that order in `make_system`.
Compare the three base vectors and scalar, then every triple
of exponents in [−1024,−1,0,1,1024] in lexicographic order.
Read the three powers by walking the unit's dimension list
by `tag_type`, requiring denominator one and supplying zero
for missing terms. Compare the scalar flag by type identity.

Construct `derived_dimension` with the nonzero terms only,
using `dimensionless_type` when none remain. All 516 fields
agreed. Explicitly listing the three zero exponents in Boost
yields a distinct type, confirmed by a separate static
assertion. The initial dense adapter therefore differed on
the scalar flag of that one row. Kiln's canonical vector
always has one exponent per base.

Compiler probes reject an empty system, empty symbol,
duplicate base, nonmember lookup, short or long power vector,
powers −1025 and 1025, an out-of-range symbol position and
an unconstrained integer in place of a base.

For E306 use `unit.hpp` and `pow.hpp` in the same system.
For p in [−5,−1,0,2,7] and q in [−3,0,1] construct units A
with dimension (p,q,−p) and B with (1−p,q,p+q). Compare
the vectors and scalar flags for A×B, A/B, A⁻³, B⁵,
the seventh root of A⁷ and A/A. Use `decltype` of unit
arithmetic and `power_typeof_helper` and `root_typeof_helper`
with `static_rational`. Require integral components. All 360
fields agreed. Compiler probes reject mixed systems, assigning
a different dimension, positive and negative exponent overflow,
an excessive power, zero root order and an inexact root.
Repeat the root probe using only the computed type and check
overflow of two successive powers.

For E307 use `conversion.hpp`, `quantity.hpp` and
[Boost.Rational](https://github.com/boostorg/rational/blob/421b19c3eaa3fc8019b435faeb02666ad929493b/include/boost/rational.hpp)
under the same license. Define four more base units with
the frame dimension and IDs 521–524. Register factors to
frame with `BOOST_UNITS_DEFINE_CONVERSION_FACTOR` and
`BOOST_UNITS_DEFAULT_CONVERSION`. Use `boost::rational<int64_t>`
for both factors and quantity storage. Set dozen, gross, centi
and block to 12, 144, 1/100 and 30000/1001 frames respectively.

Use 16,385 states of the [E301 generator](#boostdecimal-special-values)
reset to 20261230. For state u, form numerator (u mod 2000001)
minus 1000000 and denominator 1 + ((u shifted right 32) mod 997).
Construct destination quantities from source quantities. Compare
dozen to frame, frame to dozen, gross to centi, block to dozen
and centi to block. All 163,850 numerator and denominator fields
agreed. Separately reject negative and zero scales, zero
denominator, unreducible overflow, a nondimension, incompatible
powers and a different system at compile time.

For extreme ratios use
[Boost.Multiprecision](https://github.com/boostorg/multiprecision/tree/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision)
`cpp_int.hpp` and `rational_adaptor.hpp` under the same license.
Reset the generator. Take 8,193 pairs, using the first word as
a signed numerator and the second shifted right one bit with
low bit set as denominator. Let M = 2⁶³−1. For i mod 8 equal
to 0…5 respectively use (M−1)/M, set numerator to −2⁶³,
use 1/M, set denominator to one, use zero, or replace the
numerator by its truncating remainder modulo 997 and the
denominator by M. Leave the final two residues unchanged.

Apply each of M², 23M/(19(M−1)), M(M−2)/((M−1)(M−3)) and
2⁶³ and its reciprocal. Use `cpp_rational` and compare
reduced components or overflow. A native BigRational model
forms both full products before reduction. All 65,544 records
agreed, including 53,203 overflows. For the last reciprocal
divide by `cpp_rational(cpp_int(1) << 63)`. With a `cpp_int`
divisor the pinned mixed overload of `eval_divide` instead
returns zero over 2⁶³ on zero input. The unreduced denominator
caused 1,025 false overflows in the initial adapter. A separate
probe dividing `cpp_rational(0,35)` confirmed this behavior
and the canonical 0/1 result with the rational divisor.

For E307 integral batches reset the generator and take 65,539
integer numerators x as in the ordinary panel. Use x gross to
centi, 1,001x block to dozen and 14,400x centi to gross.
Require unit denominators in Boost, compare all three outputs
and check the direct integer factors 14,400, 2,500 and 1
relative to x at widths 1, 2, 4, 8 and 16. Start each span
at offset one with guard elements. All 196,617 results agreed.
Separate native checks cover first failure, transactionality
and overwide ratios. Compiler probes reject width three,
read-only destinations, different dimensions and overlapping
borrows from a single list.

For E308 reset the ordinary E307 generator. Use 16,385 pairs
of consecutive readings x and y. Construct gross x, dozen y
and tick y. For sums, differences and all comparisons convert
gross to dozen in Boost and use its same-unit operators. Check
the trichotomy and all six Boolean comparisons. Multiply and
divide gross by tick, divide gross by dozen and check the last
quotient again after conversion to coherent scalar. For this
last check divide the two dozen readings in Boost. Skip
divisions with zero y. Compare exact canonical components of
every reading. All 114,695 records agreed.

For cancellation and overflow use 8,193 groups of four states.
Use the E307 extreme recipe on the first two states for x and
the unmodified signed numerator and positive odd denominator
recipe on the second pair for y. For i mod 7 equal to 0…4
respectively use y = x, y = −x (keep x when the reduced
numerator is −2⁶³), y = 0, (x,y) = (2/M,M), or use x's input
denominator for y. For each of (M,M−1), (M²,1), (1,M²)
and (9,10) as tick multipliers, compare trichotomy, sum and
difference to full `cpp_rational` arithmetic. Use unit scales
(M,M−1), (M,1/M), (1/M,M) and (6/35,4/21). Also compare x
in scale M/(M−1) with y in scale (M−2)/(M−3). All 106,509
records agreed, including 50,865 overflow outcomes.

Ten compiler probes reject unlike sums and orderings, implicit
scale changes, conversion to unlike dimensions, common tick
and product scale overflow, exponent overflow, negative scales,
products across systems and an invalid sum used only through
`type_of`. The native suite also evaluates a derived speed
times a duration plus a length without intermediate annotations.

## Boost.uBLAS sparse transforms

Follow the [E233 setup](#numerical-panels-from-e233), including
the superproject pin, license and isolated build flags. Use
[Boost.uBLAS](https://github.com/boostorg/ublas/tree/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas)
`matrix_sparse.hpp`, `matrix_proxy.hpp`, `storage.hpp`
and `vector_sparse.hpp`. Use a zero-based row-major
`compressed_matrix<double>`. Start the [generator](#boostdecimal-special-values)
at 20261230. In nested loops over m, n in [0,1,2,7,8,15,32,63,129]
and density h in [0,1,5,16], draw one word u per cell in row-major
order without resetting the state. Let v be ((u shifted right
24) mod 17) minus 8. Append v/8 only when v is nonzero and
((u shifted right 56) mod 16) < h. Complete the row offsets.

For E309 visit offsets −m−2 through n+2 inclusive. Use
`matrix_vector_slice<const M>` with matching unit-stride
slices from the top or left edge. Collect nonzeros into a
`compressed_vector<double>`. Return an empty vector for an
empty intersection. Compare logical length, stored count and
each index paired with eight times its value. All 105,658
records agreed. Separate native checks include extreme offsets,
duplicate cancellation and subnormal values.

For E310 use the same matrices with `matrix.hpp` and
`operation_sparse.hpp`. For each p in [1,4,19] put weights
((13i+7) mod 17 − 8)/4 at indices i divisible by p and
zero elsewhere. Assemble a square compressed diagonal D,
omitting zeros. Use `sparse_prod<M>(D,A)` for positive
dimensions. The initial reference run including zero axes
terminated in the C++ adapter. The row-major implementation
uses a temporary of length n and considers index zero even
on an empty row when n is zero. Use the mathematical empty
result for a zero axis and test those shapes independently in
Mojo. Compare shape, stored size and each coordinate with its
value scaled by 32. Require identical canonical output from
dense and sparse factors at widths 1, 2, 4, 8 and 16.
All 106,363 records agreed, including 204 empty-shape headers.
Compiler probes reject width three and integer factors.
Use `bitcast[.float64](UInt64(1))` for the least subnormal
in native tests. The pinned `ldexp(Float64(1), -1074)` gave
a large negative value in the initial fixture.

For E311 repeat the E310 panel with D indexed by column
and the right product `sparse_prod<M>(A,D)`. All 106,206
records agreed, again including 204 empty-shape headers.
Cross-check the product via transposed row scaling. Native
tests include sparse supports separated by thousands of
entries, matching SIMD groups with partial underflow,
unreferenced nonfinite factors and aliasing with matrix
storage. Compiler probes reject width three and integer
factors.

For E312 reuse the E309 panels with `operation.hpp`,
`matrix.hpp`, `matrix_expression.hpp` and `vector.hpp`.
For a vector x with x[i] = ((3i+1) mod 17 − 8)/8, use
`axpy_prod(x,A,y,true)`. For p in [0,1,3,7,17,33] set
B[i,j] = ((3i+1+11j) mod 17 − 8)/8. Use
`noalias(C) = prod(trans(A),B)`. Initialize outputs with
zeros and skip the Boost product for any empty axis.
Print each output size and 64 times each value in row-major
order. Products and sums in this panel are exactly
representable, so the arithmetic agrees despite distinct
contraction settings in the kernels. Check all widths against
the scalar result. All 575,892 records agreed. Native checks
use an ordered FMA oracle for inexact products. Compiler probes
reject width three for vectors, width 32 for matrices and an
integer matrix as the right-hand side.

## Boost.Odeint adaptive Rosenbrock steps

Use the [E233 pin, build and Boost Software License 1.0](#numerical-panels-from-e233).
Compare [rosenbrock4.hpp](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/rosenbrock4.hpp),
[rosenbrock4_controller.hpp](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/rosenbrock4_controller.hpp)
and [rosenbrock4_dense_output.hpp](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/rosenbrock4_dense_output.hpp)
at Odeint `485a46baa908df8569756ae80d72b0861427788c` with
[uBLAS](https://github.com/boostorg/ublas/tree/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas)
at `212d9b43ad02080bb5a5d8729fcbc2e281516708` for vectors,
matrices and LU. Specialize `rosenbrock4<double,ClockPolicy>`
with a derived default coefficient policy defining
`d4 = -0.03620000000000023` as in the
[forced-system check](e-series/review-wave48.md#time-as-a-state-variable).
This matters for nonzero partial derivatives with respect to time.

For E313 use the [E192 stiff system](#boostodeint-separable-and-stiff-steps)
for s from 0 to 16,383. Take one signed step from the initial
state. When s is divisible by 16 replace the first diagonal
rate by −1000 in both callbacks. Save the input to each of
the six right-hand-side calls. Recover increments one through
four by subtracting the initial state and previously recovered
weighted increments from the next callback state and dividing
by a21, a32, a43 or a54, respectively. Subtract the fifth
input from the sixth for increment five. Use the returned error
as increment six. Compare calls and times exactly. Require
each solved increment and trial component to be finite and
agree within 2×10⁻¹¹ times one plus the larger magnitude.
At width eight all 16,384 headers and 1,146,915 floating
values passed. Peak absolute difference was 2.20×10⁻¹³ or less.
Compiler probes reject width three, interchanged callbacks,
a stage view live across discard and returning such a view
from a local stepper with the initial input's origin.

For E314 repeat the E313 trials. Cycle atol through 10⁻⁵,
10⁻⁴ and 10⁻³ in order. Set rtol = 10 atol. Call
`rosenbrock4_controller<R>::error` on the endpoints and
correction. Print each component separately using the same
scale. Require exact lengths, finite values and differences
at most 5×10⁻⁸ plus 5×10⁻¹⁰ times the larger magnitude.
All 180,229 values agreed within 2.85×10⁻¹². The Boost
routine squares the raw correction before dividing twice.
Use independent extreme cases in Mojo to exercise norms
where these squares overflow or underflow. Compare moderate
inputs directly with the pinned standard library's `hypot`
recurrence and use exact integer sums of squares and
prescribed sixth corrections for the large values.

For E315 use the first 4,096 E313 systems and both tolerances
10⁻⁸. Carry a single controller per system through four
accepted steps with a limit of 64 attempts. Compare each
`try_step` to a width-eight controlled step with zero retries.
Feed each solver its own next proposal. Count agreement
requires identical decisions, cumulative acceptances,
attempts and callback counts including the Jacobians.
Check direction exactly and allow absolute 2×10⁻⁸ plus
5×10⁻⁸ times the larger magnitude for each clock, proposal
and solution component. Kiln uses the actual time difference
and scaled RMS accumulation. The reference uses the proposed
step in the equations and an unscaled sum. All 20,594
attempts agreed, including 4,210 rejections. All 248,537
values passed with differences at most 7.16×10⁻⁹.
Resolution limits, tolerance changes and extreme predictors
are covered separately by native tests.

For E316 take the first 4,096 E313 trials. Call the stepper's
`prepare_dense_output` and `calc_state` directly to avoid
changing the grid through controller feedback. Evaluate at
k/8 through the step for k from 0 to 8. Independently
differentiate the unique cubic through the Boost values at
k = 0, 2, 6 and 8. Use the product rule on each Lagrange
basis in C++ long double, then multiply by 8/h and convert
to binary64. Require finite values and a tolerance of
2×10⁻¹¹ absolute and relative for values, 2×10⁻⁹ absolute
and 2×10⁻¹⁰ relative for slopes. Add the absolute term to
the relative term times the larger magnitude. All 368,784
pairs at width eight agreed. Maximum absolute differences
were below 1.25×10⁻¹⁴ and 4.33×10⁻¹² respectively.
Compiler probes reject width three for values and width 32
for slopes.

## Boost.Polygon orthogonal overlays

Use the [E233 pin, build and Boost Software License 1.0](#numerical-panels-from-e233).
Compare [Boost.Polygon](https://github.com/boostorg/polygon/tree/ddb9c8adadbbb539fe52cb7f8ee0a446ba5ead04/include/boost/polygon)
at `ddb9c8adadbbb539fe52cb7f8ee0a446ba5ead04`. Include
`polygon.hpp` and use `polygon_90_data.hpp`,
`polygon_90_set_data.hpp`, `polygon_90_set_concept.hpp`,
`detail/polygon_90_set_view.hpp` and `rectangle_data.hpp`.
Use `polygon_90_set_data<int>` throughout with operators from
`boost::polygon::operators`. Compare regularized orthogonal
regions on the integer lattice.

For E317 take s from 0 to 2047. Generate the following
operands with i starting at zero.

* A contains (37s mod 23) rectangles at
  x = ((53i+7s) mod 17)−9, y = ((7i+13s) mod 19)−9.
  Width is (19i+5s) mod 8 and height is (5i+17s) mod 8.
  Insert positive-area rectangles in Boost.
* B contains (13s mod 17) rings at
  x = ((31i+11s) mod 17)−9, y = ((11i+5s) mod 19)−9.
  Width w = 2+((17i+7s) mod 5) and height
  h = 2+((7i+3s) mod 5). Relative to (x,y) visit (0,0),
  (w,0), (w,h), (0,h). For odd i+s replace (w,h) by
  (w,1), (1,1), (1,h). Reverse the sequence if i+s is
  divisible by three. Call `set_points` on each polygon and
  XOR its singleton set into B to match parity.

For each of A, B and `A | B`, call `get_rectangles` and
mark their unit cells. Check `area` against their count.
Count exposed sides by four-neighbor differences. Emit
area, perimeter and 26 bit masks, one per y from −10 through
15 with bit x+10 for occupied cells at x from −10 through
15. Compare these with the native set's measures and cell
queries. All 6,144 records, 172,032 fields, agreed. Native
tests also cover retracing and the extreme coordinate box.
Compiler probes reject a single flat vertex list as a list
of walks and a rectangle list passed as a union operand.

For E318 repeat the 2,048 E317 operand pairs with
`C = A & B`. Emit C as above followed by a second record
containing `!C.empty()` and `area(C)`. Check the first
against the native intersection and the second against
the allocation-free predicate and area query. All 4,096
records, 61,440 fields, agreed. Native checks compare
overlaps and positive intersections directly with the
pinned standard library's half-open `Interval[Int]`.

For E319 repeat E317 with `C = A - B` and `D = B - A`.
Report both regions and their emptiness flags and areas.
Compare each flag with inclusion in the opposite operand
and each area with the allocation-free difference measure.
All 6,144 records, 122,880 fields, agreed. Verify unit
cells independently by half-open stdlib membership and
sections by `IntervalSet.difference`.

For E320 repeat E317 with `C = A ^ B`. Report C and
`area(C)` in separate records, checking the latter
against the native area-only operation. All 4,096 records,
59,392 fields, agreed. Compare half-open interval membership
by parity, check symmetric difference of sections against
`IntervalSet`, and verify that double application restores
the original region.

## Boost.Geometry spherical paths

Use [Boost.Geometry f39de8c30322067d0ed2c99b52ab9a140ea53c66](https://github.com/boostorg/geometry/tree/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry)
at [Boost b814cc4b177ee46477139c5a2f4e9af5c80b4e43](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
Use the superproject's matching dependency headers and
check the compiler dependency file for accidental system
Boost includes. See `geometries/point.hpp`, `core/cs.hpp`,
`util/math.hpp`, `formulas/spherical.hpp` and
`strategies/spherical/` under `include/boost/geometry`.
Use GCC 13.3, `-std=c++17 -O3 -DNDEBUG -ffp-contract=off`
for the external panels and the locked Mojo compiler
with `-O3 --fp-mode contract=off`.

For the comparison harness include `<cmath>` and bring
`std::sin`, `std::cos` and `std::asin` into scope **before**
including Geometry. Its unqualified calls then see the
long double overloads. Use `model::point<long double,2,
cs::spherical_equatorial<degree>>`. For integer k ≥ 0 let
P(k) have longitude ((1423k+917) mod 2881 − 1440)/8 and
latitude ((751k+317) mod 1441 − 720)/8. Canonicalize
the dateline to −180 and polar longitudes to 0.
Use pairs A = P(i), B = P(371i+137j+13) in increasing
i from 0 to 511 and j from 0 to 128.

For E321 apply `strategy::distance::haversine<long double>`
from `distance_haversine.hpp` at radii 1 and 6371. Check
the unit angle, scalar distance and all four batched
widths, using 129 targets from each A. Require absolute
error divided by the radius ≤ 4×10⁻¹⁴. Initial unqualified
lookup without the using declarations exceeded this limit
in zero-based rows 22115 and 23580. With the overloads
above, all 396,288 values were within 5.8×10⁻¹⁶ after
conversion of the reference to binary64. The independent
Mojo Cartesian chord formula also agreed within 9×10⁻¹⁶
radians for all 66,048 unit angles.

For E322 add `std::atan2` and `std::sqrt` to the overloads
above and include `azimuth.hpp`. Pass both points in
radians via `get_as_radian` to the two-output
`strategy::azimuth::spherical<long double>::apply`.
Compare the first and second outputs with the departure
and arrival headings in the direction of travel. Require
canonical Kiln headings and absolute circular differences
≤ 3×10⁻¹³ radians. All 132,096 passed within 9×10⁻¹⁶.
Exercise ambiguous directions separately in the native
suite because the external strategy returns numbers even
for indeterminate headings.

For E323 add `std::acos` before including
`line_interpolate.hpp`. Call
`strategy::line_interpolate::spherical<long double>::apply`
with A, B, (j mod 9)/8, the output point and 1 for the
unused distance. Compare with `at` and the last lane of
the first complete block in each width of `sample` on
nine repeats. Require longitude and latitude in their
canonical ranges and a central discrepancy ≤ 5×10⁻¹³
radians measured as twice the arcsine of half the
Cartesian chord. All 330,240 points were within 1.3×10⁻¹⁵.
Test exact endpoints, constant paths, antipodes, reversal
and near-antipodal rotations independently.

For E324 include `distance_cross_track.hpp` using the
E323 trigonometric overloads. For Q = P(823i+731j+999)
compare `strategy::distance::cross_track<long double,D>`
with unit radius and long-double haversine strategy D
against both traversal orders of the shorter arc and
the separation from the returned closest point. Use a
3×10⁻¹² radian absolute limit. All 198,144 distances were
within 10⁻¹⁵ radians. Require the fraction in [0,1].
The unsigned point-to-segment strategy has no output
for signed distance to the unbounded great circle.
Compare the sine of that angle with the independent
Cartesian dot product Q·(A×B)/|A×B|. All 66,048 values
agreed within 3×10⁻¹⁴ against a 3×10⁻¹² limit.

## Boost.Accumulators threshold tails

Use [Boost.Accumulators 6bd97b3843f3488af28c18aa9d0f06275b6c6c75](https://github.com/boostorg/accumulators/tree/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics)
at [Boost b814cc4b177ee46477139c5a2f4e9af5c80b4e43](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43),
[Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
Use the matching dependency headers and the compiler
settings for the spherical comparison above. See
`stats.hpp`, `count.hpp`, `peaks_over_threshold.hpp`
and `pot_quantile.hpp`. Use the explicit threshold rule
and both tail directions, with strict comparisons.

For s = 0,…,1023 use u = ((47s mod 1025)−512)/16.
Take 259+(s mod 127) samples. At zero-based i divisible
by 11 set x to u. Otherwise use x =
(((i(71+s mod 17)+151s) mod 4093)−2046)/16, with
71 added to the remainder of s modulo 17. Process
each stream first as a lower tail, then as an upper tail.

For E325 run two `accumulator_set<double,stats<tag::count>>`
instances over the full and strictly selected inputs.
The external adapter supplies the selected subsequence,
since the threshold estimator does not expose it. Emit
both counts and the selected samples multiplied by 16
as integers in arrival order. Kiln width eight agreed
on all 302,890 fields. Native tests compare every prefix
with the pinned standard library's `Span.count`. Compile
a call to `update_all[32]` or a merge of opposite
directions separately and require rejection.

For E326 use the same selected streams with `mean.hpp`
and `variance.hpp`. Feed long-double accumulators with
`tag::mean` and `tag::lazy_variance` for the original
levels and absolute excesses respectively. Compare both
means and the latter population variance to within
10⁻¹⁴ times max(1, |reference|). All 6,144 comparisons
passed within 1.7×10⁻¹⁶ on that scale. Splitting each
stream at s modulo its length and merging at each of
the five native widths gave identical results.

For E327 use `stats<tag::pot_quantile<Side>>` on long
doubles with `pot_threshold_value=u`. Supply raw values
including all ties and nonpeaks. After the final update
take `peaks_over_threshold` once. Elements 2 and 1 of
the zero-based tuple are ξ and βp^ξ respectively.
Recover the conditional scale by multiplying element 1
by p^(−ξ). All 4,096 comparisons passed within 2.9×10⁻¹⁶
times max(1, |reference|) against a 5×10⁻¹⁴ limit. Check
all five native widths using the E326 split. Query the
Boost estimator after the last sample, since its result
method overwrites internal raw sums.

For a separate exact comparison use
[Boost.Multiprecision cpp_int.hpp](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp)
at the same superproject and license. Use s = 0,…,8191
and generate positive binary64 values V(j) by bit pattern.
Take raw exponent (181s+83j) mod 2047, omitting 83j for
s divisible by 4. Set the fraction to the low 52 bits
of (s+1)×6364136223846793005+j×1442695040888963407,
then set bit zero. Use u = −V(0) if s is divisible by 3
and 0 otherwise. Insert V(j) for j = 1,…,2+(s mod 17).
For odd s negate all observations and u and use the lower
side. Express raw levels as integers in units of 2⁻¹⁰⁷⁴
and evaluate the [moment and fit ratios](threshold-tails.md#e327--fit-a-generalized-pareto-tail).
For each ratio use integer bit lengths and a shifted
comparison to find its leading exponent e. Round directly
at 2^max(−1074,e−52) by comparing twice the remainder
with the divisor, choosing even on ties. Compare the
three empirical results and the two model parameters
by bits, recording overflow of either parameter as one
rejection. All 40,875 fields agreed, including 85 rejected
fits.

For E328 reuse the E327 stream and fit. Extract
`tag::pot_quantile<Side>` with `quantile_probability`
equal to q = 2⁻ʲ for lower and 1−q for upper, j = 3,…,22.
Compare to Kiln at q and periods 2ʲ, scalar and four
period widths. All 245,760 levels passed within
6.6×10⁻¹⁶ times max(1, |reference|) against a 3×10⁻¹²
limit. Maximum absolute error after mapping the rounded
level back to a probability was 2.82×10⁻¹⁵ or less.
Relative error reached 1.18×10⁻⁸ near a finite bound.

Check the limits separately with
[Boost.Multiprecision cpp_bin_float_100](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
and the [direct formulas](threshold-tails.md#e328--return-levels-and-probabilities).

* Rate 2⁻ᵏ for k = 0,1,7,23,61,512,1022.
* Probability 2⁻ⁿ with n = min(k+j,1074) for j =
  1,2,7,51,193,777,1023,1074.
* Shapes −100, −1, −0.5, −10⁻²⁰⁰, −10⁻¹⁰, 0,
  10⁻¹⁸, 1/8, 1, 2, 10 and 100 as binary64.
* Scales 2ᵉ at e = −1022,−700,0,700,1023. Cutoffs
  −β/2, 0 and β/2. Compare upper and mirrored lower
  quantiles and, when n ≤ 1023, finite periods 2ⁿ.
* Also test upper probabilities at cutoff 0 for levels
  2 raised respectively to −1074,−1022,−600,−60,0,500,700
  and 1023 in the same order as the eight j values.

Require matching infinity signs and error ≤ 5×10⁻¹²
times the absolute reference plus two minimum subnormals.
For inverse levels use the larger magnitude of the cutoff
and reference as the scale. All 10,080 rows passed.

## Boost.Math Fourier transforms

Use [Math tools/fft.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/fft.hpp)
at [Boost b814cc4b177ee46477139c5a2f4e9af5c80b4e43](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43).
Use the [E233 build and Boost Software License 1.0](#numerical-panels-from-e233).
The pinned Mojo standard library provides complex arithmetic,
conjugation and squared magnitudes. Use these directly
for the native quadratic reference and energy checks.
No public FFT plan was found there.

For E329 construct `boost::math::tools::fft<std::complex<long double>>`
and call `transform(input,output)`. Instantiate a plan
per length and reuse it for s = 0,1,2. Use n = 1,…,129,
201, 251, 255, 256, 257, 353, 511, 512, 513, 701, 997,
1000, 1024, 1217, 1998, 2048, 4096, 4099 and 8192.
For j from zero to n−1 use the following components.

```text
re[j] = (((37j+s) mod 29)−14)/8
im[j] = (((j²+11j+2s) mod 31)−15)/16
```

Compare every component at widths 1, 2, 4 and 8. Allow
10⁻¹¹ times max(1, sum of input magnitudes). All 442,392
complex bins agreed within 3.85×10⁻¹⁶ on that scale.
Compile a separate `FFTPlan[16](2)` and require rejection.

For E330 use the same inputs as spectra and call
`inverse_transform(input,output)`. Divide the input
magnitude sum by n before taking the maximum with one.
All 442,392 complex outputs agreed within 3.69×10⁻¹⁶
on this scale at the same tolerance.

For E331 apply `real_fft<std::complex<long double>>::transform`
to the real parts at the same lengths and seeds. Check
the stored bins with the E329 bound. Separately take the
E329 values as the low half of a spectrum, set DC and
even-length Nyquist imaginary parts to zero and reconstruct
the omitted conjugates. Boost supplies only a forward
real transform here. Apply the E330 complex inverse and
compare its real parts with the native real inverse using
the E330 bound on the reconstructed spectrum. Across
four widths all 222,516 bins and 442,392 inverse samples
agreed within 3.30×10⁻¹⁶ on the respective scales.

For E332 take n, s and the first factor from the E331
real panel. Use a second factor of length
1+((11n+17s) mod 73) with the E329 imaginary component
formula. Pad each real input separately to the smallest
power of two covering the output. Use two forward complex
transforms, pointwise multiplication and the normalized
complex inverse from the same Boost.Math header. Keep
the first n+m−1 real coefficients for second length m.
This uses a different spectral product from the single
packed transform in Kiln. Allow 10⁻¹¹ times the larger
of one and the product of the two absolute input sums.
All 506,588 coefficients across four widths passed
within 8.79×10⁻¹⁷ on this scale.

## Boost.Histogram growing axes

Use [Histogram f9017f94684583eeef80eb230768c932a8a6e76c](https://github.com/boostorg/histogram/tree/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram)
at [Boost b814cc4b177ee46477139c5a2f4e9af5c80b4e43](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43).
Use the [E233 build and Boost Software License 1.0](#numerical-panels-from-e233).
Read `axis/integer.hpp`, `axis/regular.hpp`,
`axis/category.hpp`, `axis/option.hpp` and
`detail/fill.hpp`. Set `axis::option::growth_t` alone
and use `make_histogram_with(std::vector<uint64_t>(),axis)`.
Keep a separate copy of the axis to observe `update`
and signed shifts. Kiln's pinned standard library has
lists and dictionaries but no matching histogram API.
Use dictionary counts as a separate native model.

For E333 start an `axis::integer<int>` with the above
options at [−2,3). Set unsigned 64-bit state to 20261230.
Advance by multiplying by 6364136223846793005 and adding
1442695040888963407 modulo 2⁶⁴ before each i = 0,…,65536.
For i < 1024 use x = i for odd i and −i for even i.
Otherwise use the high word modulo 2049 minus 1024.
Insert with weight i mod 17, including zero. Emit the
prior index, new index, signed shift, low and high
endpoints and new cell count. For i divisible by 1024
also emit all counts in bin order. All 524,358 integer
fields matched exactly.

For E334 use the E333 stream of integer keys k with
`axis::regular<double>` and the growth option. Start
five bins from −0.5 to 0.75 with step 1/4. Sample
(k+0.5)/4, strictly inside a bin. Multiply endpoints
by four and round to integers for reporting. All
524,358 fields agreed.

Check boundaries separately. For n = 1,…,512 on n bins
from 0 to n compare `index(j)` at j = 0,…,n. Kiln
returned j for all 131,840 inputs, including the upper
sentinel. With no overflow option Boost's nonmutating
lookup includes the upper endpoint in the last bin for
all 512 lengths. Its growth update uses a separate rule.
At 4,560 interior points the evaluation of (j/n)×n in
binary64 produced a value just below j and Boost
returned j−1, first at n = 22 and j = 15. Kiln checks
the actual rounded boundaries. The native suite verifies
both lookup and growth against the exact integer model.

For E335 start `axis::category<int>` with labels −2 and
3 in that order. Use the same state sequence and weights
as E333. Use the high word modulo 257 minus 128 at every
i, including the prefix. Replace the two endpoint fields
with the selected label and number of labels. Preserve
the full count snapshots and prior and updated indices.
All 409,665 fields matched. The external axis uses a
linear lookup. Kiln requires stable hashable keys and
stores a dictionary in addition to the insertion order.

For E336 extend the three previous generators without
resetting between batches. Restart the state per axis.
Repeat lengths 1, 2, 7, 8, 15, 16, 19, 64, 127, 254,
1025 and 4099 twelve times. Use i mod 17 on even
zero-based batches and one on odd batches. Replay the
Boost scalar updates and count the total prepended and
appended bins separately. After each batch emit both
totals, current length and every count. Compare all
three axes at Kiln widths 1, 2, 4, 8 and 16. All
2,949,185 integer fields agreed. Check atomic failure
and first-error priority independently with native
overflow, invalid weight, nonfinite coordinate and
dictionary tests. Separate builds reject width three
and a fixed `IntegerAxis` in the growing histogram.

## Boost.Random noncentral samplers

Use Boost superproject
`b814cc4b177ee46477139c5a2f4e9af5c80b4e43` with
[Random](https://github.com/boostorg/random/tree/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random)
and [Math distributions](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions)
under BSL-1.0. Use the same isolated header tree and
contract-off builds as the earlier distribution panels.
The pinned standard library supplies random primitives.
These noncentral laws and their ordered stream policies
are additional APIs.

Restart `mersenne_twister.hpp` MT19937 with seed
20261230 per case, and separately restart Kiln's
MT19937 with the same seed. For each implementation
count draws ≤ x among 131,072 draws for each of 15
thresholds. Compare with Np for the long-double
Boost.Math CDF at the binary64 threshold, accepting
absolute count error ≤ 7√(Np(1−p)) + 10. Stream
consumption differs, so compare empirical probabilities.
Independently replay Kiln's specified component draws
and check subsequent engine words in the native suite.

E337 uses `non_central_chi_squared_distribution.hpp`
for positive λ and `chi_squared_distribution.hpp` for
zero, with `non_central_chi_squared.hpp` as the CDF.
Boost.Random uses a shifted normal square plus a central
draw above one degree. Kiln uses the Poisson mixture
throughout. Test (df, λ) = (0.5, 0), (0.5, 0.25),
(1, 4), (1.5, 2), (2, 20), (5.5, 9), (16, 100),
(64, 500). Use x = 0.01, 0.1, 0.25 and the powers
of two from 0.5 through 1024. Both passed all 120
checks. Maximum absolute CDF errors were 0.003181
for Kiln and 0.002829 for Boost, rounded up.

E338 uses `non_central_f.hpp`. No dedicated noncentral
F sampler was found in the pinned Boost.Random tree.
Compose the E337 draw X with an independent central
chi-square Y and compute (X/df1)/(Y/df2), in that
order. Use (df1, df2, λ) = (0.5, 7, 0), (0.5, 1, 0.25),
(1, 5, 4), (1.5, 2, 2), (2, 9, 20), (5.5, 3.5, 9),
(16, 64, 100), (64, 128, 500). Compare at 0.001,
0.01, 0.05, 0.1 and powers of two from 0.25 through
256. Both passed all 120 checks. The maximum absolute
CDF errors were under 0.002916 and 0.003053 respectively
for Kiln and the Boost composition.

E339 uses `non_central_beta.hpp`. No dedicated
noncentral beta sampler was found in the pinned
Boost.Random tree. For each E338 tuple use shapes
df1/2, df2/2 and the same λ. Form X/(X+Y) with
the same two Boost.Random draws. Check x = 0.001,
0.01, 0.05, 0.1 through 0.9 in tenths, 0.95, 0.99
and 0.999. All 120 checks passed for both. The
maximum absolute CDF errors were below 0.003138
for Kiln and 0.002359 for the Boost composition.

E340 uses `non_central_t.hpp`. No dedicated noncentral
Student sampler was found in the pinned Boost.Random tree.
Draw Z from `normal_distribution.hpp` and Y from
`chi_squared_distribution.hpp`, then compute
(Z+δ)/√(Y/df). Use (df, δ) = (0.5, 0), (0.5, 0.25),
(1, −4), (1.5, 2), (2, −2), (5.5, 9), (16, −1),
(64, 5). Check zero, ±1, ±2, ±4, ±8, ±16, ±32
and ±128. All 120 checks passed for both. The maximum
absolute CDF errors were below 0.002200 for Kiln
and 0.002153 for Boost. For supplied inputs compare
the defining expression independently in Mojo. A
separate build at width three must fail.

## Boost.Charconv hexadecimal floats

Use [Boost.Charconv](https://github.com/boostorg/charconv/tree/cca644c37d2b1d39e347fbea0766d0e328d4a6f5)
from Boost `b814cc4b177ee46477139c5a2f4e9af5c80b4e43`
under BSL-1.0, with its headers and `src/to_chars.cpp`,
`src/to_chars_float_impl.hpp`, `src/from_chars.cpp` and
`src/from_chars_float_impl.hpp`. Compile the corresponding
implementation with the panel in the same pinned header
tree as the [integer checks](#boostcharconv-128-bit-integers).
For E341 use `boost::charconv::to_chars` with
`chars_format::hex`, unspecified precision and 128-byte
scratch. Compare every output byte. Repeat at Kiln
widths 1, 4 and 8, including uppercase against the
capitalized scalar result.

Let M be the fraction mask. For each finite exponent
field and both signs use fractions 0, 1, 2, 3, M,
M−1, M−2, ⌊M/2⌋, ⌊M/2⌋+1, 0x1400, 0xabc000 & M
and 0x51230. Then start unsigned 64-bit state at
20261230 and repeat 131,072 times, setting
s = 6364136223846793005s + 1442695040888963407
modulo 2⁶⁴. Use the high 32 bits for binary32.
Skip infinities and NaNs.

Of 136,658 binary32 strings, direct Boost output
differed at 290 negative subnormals. In
`src/to_chars_float_impl.hpp`, `extract_exp` shifts
the word including its sign. The subsequent zero
field check in `to_chars_hex` misses these subnormals.
For bits 0x80000001 Boost wrote `-1.000002p-127`.
The exact value is −2⁻¹⁴⁹, or `-0.000002p-126`.
Formatting the magnitude with the same unmodified
Boost code and supplying the sign separately matched
all 136,658 strings. The native oracle independently
rescales exact dyadics and extracts digits by repeated
multiplication by sixteen and standard library `hex`.

E342 repeats the same panel using all finite
binary64 exponent fields and the entire 64-bit state.
Of 180,126 strings, 44 direct Boost outputs differed,
all negative subnormals with the same exponent issue.
Every magnitude-plus-sign result agreed. Rerunning
all 136,658 E341 cases after sharing the compile-time
layout also passed.

E343 starts the same recurrence and interleaves
the binary32 and binary64 values from its first
65,539 updates, omitting nonfinite values. Format
the magnitude into large scratch with the explicit
sign as above. Treat its completed size as the
required capacity. This adapter enforces Kiln's
transactional contract independently of the size
Boost may request before trimming zeros. Compare
the size and exact text. Cycle destination offsets
1 through 16 and test exact capacity and one byte
short at widths 1, 4 and 8. All 130,776 records
agreed. Independently sweep capacities 0 through
24 for both letter cases in the native suite.

E344 compares three methods. Use
[Boost.Multiprecision](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp)
under BSL-1.0 to adjudicate exact binary exponents.
For a fixed target, express each positive encoding
as an integer number of minimum subnormals. A normal
with biased field E and fraction F contributes
(2^f+F) × 2^(E−1), where f is the fraction width.
Include the next power of two past the largest finite
value as a final sentinel. Convert the complete hex
coefficient to `cpp_int`, align both sides by powers
of two, binary search adjacent encodings and compare
twice the input with their sum. Break ties by parity.
Map a rounded zero from nonzero input or the sentinel
to a range error. Compare signed encodings or exact
error and end position to Kiln at all three widths.

Start the E341 recurrence again, interleaving both
formats. At i = 0,…,65535 use the canonical finite
text from the sign adapter and Kiln respectively.
At i = 65536,…,98303 use a minus for odd i, then
`0.` for multiples of three or `1.` otherwise.
Append the minimal lower-case hex digits of the
state and its 64-bit complement, then `p` followed
by (47i mod (2r+1))−r in decimal with r = 160 or
1100 for binary32 or binary64. Require identical
input bytes. All 196,306 records matched the exact
search, including 5,820 range errors.

Direct `from_chars(..., chars_format::hex)` differed
on every such record, including 66,611 end-position
differences. A separate compilation of `from_chars.cpp`
confirmed that `1p+1` yields 10 and `1.8p+0` yields
2.4. The upstream [scientific hex tests](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/test/from_chars_float.cpp)
also expect decimal scaling. Use a separate comparison
where the interpretations overlap. With the first
65,539 state updates use the low 23 bits of the
high word for binary32 and the low 51 bits of the
state for binary64. Format as hex integers with a
minus on odd i and uppercase on multiples of three.
All 131,078 values and end positions agreed with
Boost.Charconv and with exact integer conversion.
Separate compilation probes reject binary16 output,
integer parsing targets and width three.

## Boost.GIL image derivatives

Use [Boost.GIL](https://github.com/boostorg/gil/tree/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil)
from Boost `b814cc4b177ee46477139c5a2f4e9af5c80b4e43`
under BSL-1.0, with `detail/math.hpp` and
`image_processing/{kernel,convolve,numeric,hessian,harris}.hpp`.
Use the locked native and pinned C++ builds as for
the intensity maps. The pinned standard library
supplies arrays, spans and SIMD. Kiln's existing
`separable_convolution` also provides a direct check
of the signed gradient planes.

For E345 visit widths 1, 2, 3, 7, 9, 16, 17, 31, 34,
65 and 129, then heights 1, 2, 3, 7, 16, 33 and 64.
At each shape use six patterns in order. Use 127,
(5x+3y) mod 256, 255 on the bottom right quadrant
including x ≥ ⌊width/2⌋ and y ≥ ⌊height/2⌋ with zero
elsewhere, then 255((x+y) mod 2), then two random
images. Start unsigned state at 20261230 and apply the
E341 recurrence once for every pixel of all patterns
in row order. Use its top byte for random intensities.
Kiln uses seven padding bytes per row and offset three,
reversing physical storage on odd zero-based patterns.

Use a Boost `gray8_image_t` and convolve with
`generate_dx_sobel()` and `generate_dy_sobel()`
via `detail::convolve_2d` into signed 16-bit planes.
Match zero extension and the unnormalized coefficients.
All 474,768 signed fields matched at Kiln widths 1, 2,
4, 8 and 16. Test clamping and reflection separately
against direct integer weights and separable convolution.

For E346 feed those signed planes to
`compute_hessian_entries` in the order dx, dy,
dxx, dxy, dyy. Compare all three signed 16-bit
outputs at every pixel. All 712,152 entries agreed
exactly with all five widths. Repeat E345 after
sharing the signed and unsigned stencil code.

For E347 use those three planes with
`compute_hessian_responses`, a square
`detail::kernel_2d<float>` of ones centered
at radius r, and a double-channel gray destination
initialized to zero. Use r = 0, 1, 2 and 3. Skip
the call when the kernel is larger than the image.
Divide each result by (2r+1)^4 to obtain the
determinant of the box mean. Every product before
that division is an exactly representable integer
on this panel. All 949,536 binary64 encodings
agreed exactly at all five Kiln widths.

E348 uses E345 gradients and `compute_tensor_entries`.
Check each binary32 tensor entry against the exact
signed integer product first. Then call
`compute_harris_responses` on these planes with
the E347 kernels, a zeroed gray32f output and
k = 0.04 in each target precision. Normalize in
binary64 as for E347. Boost accumulates and scores
in binary32. Independently sum the trace in binary64
and divide by the window area to obtain T. Require
absolute error ≤ 2×10^−6 T² + 10^−4, exact zeros
at zero trace and matching native widths. All
949,536 records passed with a maximum error below
3.89×10^−8 T² at positive T. Native tests include
a 99×99 window with an entry sum exceeding 2^32.

## Boost.Interval hyperbolic functions and arctangent

Use the [Boost.Interval elementary comparison](#boostinterval-elementary-functions)
with the same [Boost.Interval revision](https://github.com/boostorg/interval/tree/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval)
and [Boost.Multiprecision](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_bin_float.hpp)
under BSL-1.0. Use the same `transc.hpp`,
`rounded_transc.hpp` and hardware rounding policy,
GCC flags and bracketing procedure. Compare
`cpp_bin_float_100` point bounds separately from
the system-dependent Boost.Interval results. The
pinned Mojo `std.math` has the four point operations,
with no outward interval guarantee. The native
tests include point comparisons and rational oracles.

Start with the same 33,790 inputs as E289. For
each center 2^−28, 0.5, 1, 20, 709.782712893384,
710.4758600739439 and 2^56 take both signs of the
513 encodings centered on its binary64 value.
Then at x = k/32 for k = −2048…2048 use [x,x+⅛]
and [x,x+64]. Bound the endpoint images individually
and include any interior extremum. This gives
49,166 records per function. Require containment
of each independent bracket and record any extra
width as well as policy misses.

For E349 compare `sinh` using odd symmetry, exact
zero, analytic brackets for |x| < 2^−28 or
|x| ≥ 1024 as in the [proof](interval-hyperbolic.md)
and high precision otherwise. All 49,166 pairs
matched exactly. The Boost.Interval policy missed
23,106 brackets on this machine, including reversed
endpoints for some negative arguments. The shared
series change also reproduced all 33,790 E289
point enclosures bit for bit.

For E350 apply the same procedure to `cosh`
with exact one at zero, even reflection, analytic
brackets at the same thresholds and minimum one
on intervals containing zero. All 49,166 pairs
matched exactly. The Boost.Interval policy missed
4,301 independent brackets.

For E351 apply the same procedure to `tanh` using
odd symmetry, exact zero, and the analytic small
and saturation brackets for |x| < 2^−28 and
|x| ≥ 20. All 49,166 pairs matched exactly.
The Boost.Interval policy missed 27,115 brackets.

For E352 compare `atan` using odd symmetry, exact
zero, analytic brackets for |x| < 2^−28 and
high precision otherwise. All 49,166 pairs matched.
The Boost.Interval policy missed 47,109 brackets.
Of the first 25,601 point records, only zero gave
the same two endpoints under that policy. Retain
mixed-endpoint intervals for the performance
comparison. Sharing the odd reciprocal tables
also preserved all 27,199 E290 log records.

## Boost.GIL affine image sampling

Use [Boost.GIL](https://github.com/boostorg/gil/tree/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/extension/numeric)
from the [same superproject](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under [BSL-1.0](https://github.com/boostorg/boost/blob/b814cc4b177ee46477139c5a2f4e9af5c80b4e43/LICENSE_1_0.txt).
Use `extension/numeric/affine.hpp`, `sampler.hpp`,
`resample.hpp`, `gil/utilities.hpp`, `point.hpp`
and `image_view_factory.hpp`. Follow the E345
compiler and dependency procedure. The pinned
Mojo stdlib offers arithmetic and SIMD operations.
C120 supplies a fixed resize convention. This
wave adds [arbitrary maps and samples](image-sampling.md).

For E353 start the E345 recurrence at 20261230.
For each of 8,192 trials use the top five bits
of each new word minus 16, divided by eight.
Draw six coefficients in a,b,c,d,e,f order for
`matrix3x2<double>` m, then sixteen x,y pairs.
Use n = (1,−½,¼,2,4,−3). Compare `transform`
for m, m·n and n·m in order. With these dyadic
inputs all intermediate products and additions
are exact. Compare Kiln lane widths 1, 2, 4, 8
and 16 with the scalar m. For each nonzero
determinant compare the images of (0,0), (1,0)
and (0,1) under `inverse(m)`. All numerators and
determinants are exact before the divisions.
Normalize signed zero in the bit comparison.
All 835,110 coordinates agreed and Kiln rejected
the 79 exact singular cases. Test extreme exponents
and near-singularity independently since the Boost
inverse uses rounded binary64 determinants.

For E354 use widths 1, 2, 7, 16, 19, 33 and
heights 1, 2, 5, 11, 17 in that nesting order.
Continue the E345 recurrence from an initial state
of 20261230 throughout, one top byte per pixel
in logical row order. Use a Boost subimage with
a two-pixel margin and a Kiln view with seven
padding bytes per row, offset three at the lowest
physical address and negative stride. Visit y
then x in steps of ⅛ from −1½ through the
corresponding extent plus 1½, inclusive.
Compare `nearest_neighbor_sampler` status and
byte. All 319,662 matched including 144,768 misses.

Separately use the row [0,1,2] at y = 0 and
each of the four half-integers −½ through 2½,
with its immediate predecessor and successor.
Two of twelve results differ. Boost `iround`
adds a signed half before truncating. At the
successor of −½ it rounds outside and at the
predecessor of ½ it rounds to index one. Both
points lie strictly inside the open footprint
of center zero. Kiln's independent half-step
tests require index zero at both.

E355 repeats the E354 grid using `bilinear_sampler`
and a double-channel gray subimage of the unscaled
byte values. The margin keeps temporary negative
locator offsets inside the parent. Select a double
destination to preserve all fractional bits. Check
that every present intensity times 64 is integral
on both paths, then compare that integer or a
negative sentinel for missing. All 319,662 matched,
including 99,246 missing. Native tests include
all supported fringes, exact integer tents and
dyadic comparisons with C120.

For E356 reuse the E355 source setup. For each
shape try the following destination-to-source
matrices in E353 coefficient order.

* Identity, horizontal reflection about (w−1)/2
  and coordinate exchange.
* Translations (½,−½) and (−1,0).
* (¾,⅛,−¼,5/4,3/2,−⅞).
* A constant map to (½,½).
* Translations (−3,4) and (3,−4).

For each map call `resample_pixels` into a
double-channel destination prefilled with 73.
Use output widths w, w+9 and 33 at height h+3,
first nearest then bilinear. Add ½ and truncate
each nonnegative result. The eighth-grid inputs
make all blends and final rounding exact. All
374,544 bytes agreed with Kiln at all five widths.

## Boost.Int128 wide products

Use [Boost.Int128](https://github.com/boostorg/int128/tree/7f968d325ad8e8143a15d46f79bed5d3ae0988bc)
`include/boost/int128/{int128,utilities}.hpp` and
[Boost.Multiprecision](https://github.com/boostorg/multiprecision/tree/a585504efa59a27ab9c1a2d4f1daca6b152f6588)
`include/boost/multiprecision/cpp_int.hpp` from
[Boost](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under BSL-1.0. Use the same frozen include root,
pinned compiler and flags as the other E-series panels.
The pinned standard library provides word arithmetic,
`mulhi` through 64-bit inputs and `mulwide` through
32-bit inputs. Compare each successful result's
low bits directly in native tests.

For E357 draw three unsigned 128-bit words a, b, c
per row, each high half first, with two successive
states of the 64-bit recurrence
`s = 6364136223846793005*s + 1442695040888963407`
starting at 20261230. Use 131,072 rows. Transform
the raw words according to the zero-based row
modulo eight with unsigned wrap throughout.

1. Shift a and b right by 64.
2. As above, then negate a.
3. Set b to (b mod 5) − 2.
4. As above, also set c to the complement of a.
5. Shift a, b and c right by 32, 96 and 31.
6. Shift b right by 127.
7. Shift a and b right by 63 and 65, set c to −ab.
8. Keep all three words.

Interpret each signed input in two's complement.
Compute the product and sum as `cpp_int` and check
the range only at the end. Verify `ckd_mul`'s
status for every row and `ckd_add`'s status and
representable value when the product itself fits.
These checks cover the overlapping part of
Boost.Int128. A separate multiply with overflow
checking would reject recoverable results. All
rows matched, with 98,035 products in range and
4,203 additional representable sums after cancellation.

For E358 use the same generator and comparisons,
interpreting all inputs and final ranges as
unsigned. All 131,072 rows matched, including
the additional checked addition on the 82,075
products in range.

For E359 generate the first 32,768 triples as in
E357. Replace the transformation by the following
sequence by zero-based row index i modulo 16.
Let M be the final positive limit. All shifts
operate on unsigned words before interpretation.

* 0 shifts all three right by 64, 1 shifts only b and c.
* 2 replaces c by 2^((i div 16) mod 128).
* 3 and 4 shift b right by 64 and use c equal to
  2^64 or 2^127 respectively plus (i div 16) mod
  9 minus four.
* 5 sets both low operand bits to one and c to two.
  6 copies a to c and 7 copies b to c.
* 8 uses M−1, M−1, M−2. 9 sets c to zero.
* 10 shifts a and b right by 64 and sets c to
  2^127. 11 shifts b and c right by 96.
* 12 through 15 retain unmodified triples.

Compute the `cpp_int` floor and ceiling from
the truncated product quotient and remainder.
Compare distances to the two multiples, choose
each of the eleven rules independently, check
the selected range, then form the residual by
subtraction. Check the division-by-zero tag
before the quotient. Compare Boost.Int128 `/`
and `%` directly where the intermediate product
and truncated quotient both fit. All 360,448
decisions and residuals matched, including 3,442
direct word divisions.

For E360 repeat E359 with unsigned inputs and
range. Form the residual in signed `cpp_int`
and compare its mathematical value including
sign. All 360,448 decisions and residuals agreed
with 4,096 direct word divisions.

## Boost.Math binomial inference

Use [Boost.Math binomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/binomial.hpp)
and [beta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/beta.hpp)
from [Boost](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under BSL-1.0, with the frozen headers and E-series
compiler flags. The pinned stdlib supplies elementary
operations for independent power checks. Kiln's
`BinomialDistribution` provides a separate mass
recurrence. Test small counts directly with the
finite sum and integral binomial coefficients.

For E361 use `binomial_distribution<long double>`
and `find_lower_bound_on_p` with the default
Clopper–Pearson convention. Use n = 0, 1, 2, 3,
7, 9, 16, 31, 64, 127, 255, 1,000, 4,096, 65,535
and 1,000,000. For n ≤ 64 use every valid k.
Otherwise take floor(in/64) for i = 0…64 then
1, 2, n−2, n−1. For each pair promote the
binary64 values 0, 1e−300, 1e−100, 1e−24,
1e−12, 1e−6, .001, .025, .05, .1, .25, .5,
.75, .95, the predecessor of one and one. Emit
21 significant digits. Require [0,1], error at
most 5e−12 times the rounded reference plus
2e−323, and exact endpoint results at area zero
or one. All 8,896 lower limits passed. The worst
relative error was 4.87e−14.

For E362 use the E361 grid, precision and
tolerances with `find_upper_bound_on_p`.
All 8,896 upper limits passed. The worst
relative error was 7.24e−15.

For E363 take each area in E361 as a confidence
level C instead. Compute (1−C)/2 in binary64
before promoting that tail area. Compare both
Boost limits and require ordered endpoints.
All 17,792 limits passed with the same tolerance,
worst relative error 7.24e−15. Separately enumerate
coverage for n from one through 16, levels .5, .8,
.95 and .99 and 65 evenly spaced probabilities
including zero and one. Allow 1e−14 at a boundary.

For E364 use the E361 grid as null probabilities.
With Boost.Math long-double binomial laws compare
`cdf(law,k)`, `cdf(complement(law,k-1))` and
the smaller of one and twice the smaller tail.
Supply one for the left tail at n and the right
tail at zero. Compare scalar results and the first
16 results for each of widths 1, 2, 4 and 8 with
the E361 tolerance. For batches skip a leading
0.5 and append .5, .0625 and .9375 to force tails.
All 133,440 values passed. The worst relative error
was 2.99e−13 after the single-integral optimization. Native tests independently check
each output, including the tail, against the
recurrence on unaligned slices of lengths 0…17.

For a second E364 panel reset the E357 recurrence
to 20261230 and use the top 40 bits per draw.
For i = 0…2047 draw n = 16 + draw mod 999985,
then k = draw mod (n+1). For i mod 4 equal to
0, 1 or 2 replace k with (i div 4) mod 8, n
minus that count or n div 2 respectively.
Use 0, 1, the minimum subnormal, the predecessor
of one, k/n, 1e−300, the next draw shifted right
by eight divided by 2^32, and k/n plus j/2048
for j = −4…4 clipped to the unit interval.
Use binary64 arithmetic and repeat the same
alternatives, widths and comparisons. All
491,520 fields passed, worst relative error
3.02e−13.

## Boost.uBLAS sparse triangular solves

Use [Boost.uBLAS](https://github.com/boostorg/ublas/tree/212d9b43ad02080bb5a5d8729fcbc2e281516708)
`include/boost/numeric/ublas/{matrix,matrix_sparse,triangular,vector}.hpp`
from [Boost](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under BSL-1.0. Use the E-series frozen include
root and optimized C++17 and Mojo builds. The
pinned stdlib supplies scalar and SIMD fused
multiply-add. For common shapes use Kiln's
separately packed `TriangularMatrix` as a native
check, plus planted answers for the sparse contract.

For E365 run `inplace_solve` on a row-major
`compressed_matrix<double>` and a dense vector,
first with `lower_tag`, then `unit_lower_tag`.
For s from 0 through 1023 use n = 1 + s mod 67.
For each i > j store the nonzero values
((3i+5j+s) mod 9 − 4)/16 where (97i+31j+13s)
mod 23 is less than 1 + s mod 7. Use diagonal
−2 when i+s is odd, 4 otherwise. In unit mode
omit even diagonal entries and store one at odd
indices. Complete the row offsets. Plant xᵢ =
(17i+s) mod 29 − 14 and accumulate the right side
from the mathematical entries. Require exact
equality to the planted integers on both sides
before comparing the dumps. These dyadic products,
subtractions and divisions are representable
with and without fusion. All 68,720 answers matched.

For E366 repeat E365 over i < j with
`upper_tag` and `unit_upper_tag`. Compare the
68,720 answers to the same planted solutions.
They all agreed. Repeat E365 after sharing
the orientation code and require unchanged
results.

For E367 repeat both orientations and diagonal
policies but use Aᵀx as the right-hand side.
Apply `inplace_solve(trans(a),b,tag)` with
the opposite orientation and the same diagonal
policy. All 137,440 answers matched. Native
tests also explicitly transpose the matrix
and compare solves with non-dyadic right sides.

For E368 take s = 0…511 and m = 1 + s mod 17.
Use the same systems as E365–E367 with row-major
`matrix<double>` right-hand sides. For column c,
replace the planted solution index i by im+c.
Generate the direct or transposed right-hand
sides as appropriate. For all eight combinations
of orientation, unit policy and transposition
require all four widths to agree with the planted
solution and with Boost.uBLAS. All 1,219,000 values
matched. Test zero extents, partial final groups,
invalid shapes and overflow separately in Mojo.

## Boost.Math circular transforms

Use the [E329 header, revision, Boost Software License 1.0,
build and lengths](#boostmath-fourier-transforms). Keep
all three seeds per length. Use the real and imaginary
sequences as separate real signals a and b. Run widths
1, 2, 4 and 8. The pinned standard library exposes complex
arithmetic, conjugation and squared norms. Use direct sums
for cyclic and finite-lag products.

For E369 take two independent length-n transforms with
`boost::math::tools::fft<std::complex<long double>>`.
Multiply pointwise, take the normalized inverse and retain
the real parts. This compares a frequency-domain product
at the original period against Kiln's packed square and
time-domain fold. Allow 10⁻¹¹ times the larger of one
and the product of the absolute input sums. All 442,392
outputs passed within 5.76×10⁻¹⁷ on that scale.

For E370 conjugate the first spectrum in the E369
procedure before multiplication. The positive lag
advances b. All 442,392 outputs passed at the same
tolerance within 3.47×10⁻¹⁷ on the same scale.

For E371 use E332's unequal lengths, values and zero
padding. Apply E370's conjugated spectral product to
the padded inputs. Read lag k at index k modulo the
padded size for k = 1−n,…,m−1 in that order. All
506,588 outputs passed the E369 bound within
6.08×10⁻¹⁷ on the same scale.

For E372 use a alone and its full complex transform
from E369. Sum `std::norm(X[j])/n` into slot
min(j,n−j) over all n bins, including the omitted
negative frequencies. Use `squared_norm()` on the
pinned Mojo complex type in a separate quadratic
model. Allow 10⁻¹¹ times the larger of one and
the sum of squares of a. All 222,516 bins passed
within 5.45×10⁻¹⁶ on that scale.

## Boost.Histogram mixed transforms

Use [E293's Boost.Histogram revision, Boost Software
License 1.0, headers, compiler settings, axes and input
stream](#boosthistogram-mixed-axes). Fill both counts and
weighted cells, using (i mod 19 − 9)/8 as in E295.
Compare every physical cell including flows, reporting
counts and 64 times the sum of weights and sum of
squared weights as integers. Require exact agreement.
Native tests also use the pinned Mojo `Counter` over
logical tuples.

For E373 call `algorithm::reduce` with
`algorithm::rebin(d,f)` on axes d = 1 and 2, taking
every positive divisor f of the number of bins.
Compare with `coarsen[d,8](f)`. All 39,150 fields
matched. Boost's integer and category constructors
reject factors above one. Check these axis kinds
by native coordinate models and chained fills.

For E374 repeat E373 for factors up to the number
of regular bins which leave a nonzero remainder.
Compare to `rebin[d,8](f, RebinRemainder.to_overflow)`
with default flows. All 28,650 fields matched. Test
short final groups, exact-only rejection, zero
result bins, disabled flows and discarded mass
separately in Mojo.

For E375 use all 24 full permutations from E296
with `coverage::all`. Compare the E373 field triples
with a consuming permutation of an independent
table. All 252,000 fields matched. Boost projection
creates a new table. Check storage reuse separately
on the native side by recording the numeric cell
address before the move and after the inverse.

For E376 split the E373 stream into observations
with odd and even indices. Use `histogram::operator+=`
on the first table with the second as its argument.
Compare to `merged[8]`, in both cases for counts
and weights. All 10,500 fields agreed. Native tests
add differing layouts of the same size, each width
and tail, overflow and a rightmost-nonempty policy.

## Boost.Units affine points

Use the [E305–E308 Boost.Units and Boost.Rational
revisions, license and builds](#boostunits-custom-dimensions).
Read `boost/units/absolute.hpp`, `detail/absolute_impl.hpp`,
`quantity.hpp` and `conversion.hpp`. The pinned standard
library supplies scalar integer arithmetic and type
reflection. Use native `Rational` and an independent
wide model for affine arithmetic. F112 separately
covers physical SI temperatures.

Use frame as coherent unit. Define base units A and B
with IDs 531 and 532, scaling to frames by 3/2 and
5/9 and adding −7/3 and 45967/180 respectively.
Register both conversion factors, offsets and default
conversions to frame. Use `boost::rational<int64_t>`
for shared small values. With seed 20261230 and the
E307 recurrence, draw pairs x,y for 16,385 iterations.
For each successive post-step word u take numerator
(u mod 2000001)−1000000 and denominator
((u shifted right by 32) mod 997)+1.

For E377 use `quantity<absolute<A>,R>::from_value`
where A denotes the unit type. Compare the reduced
components of x and the results of <, == and ≥ for
x and y in that coordinate. All 81,925 fields agreed.
Native compiler probes separately reject zero or
negative scale, zero offset denominator, addition of
two points and an implicit origin change.

For E378 convert x in A and y in B to frame using
Boost.Units. Convert each to the opposite coordinate
through frame and back to its original coordinate
from frame. This tests explicit offsets in both
directions. Compare the six reduced pairs with
Kiln including direct A↔B conversion. All 196,620
components matched. A separate probe required a
dimension mismatch to fail at compile time.

For E379 subtract absolute quantities using the E378
inputs. Compare A(x)−B(y) in A ticks, B(y)−A(x) in B
ticks, the coherent difference in frame units and
A(x)−A(y). Convert the right quantity to the correct
coordinate through frame before Boost subtraction.
All 131,080 components matched.

For E380 combine A(x) with a displacement of y
B ticks and B(y) with a displacement of x A ticks,
adding and subtracting in both cases. Also reverse
the first addition's arguments. Convert **relative**
quantities through frame on the Boost side. Compare
the resulting point readings. All 163,850 components
agreed. Confirm that the compiler still rejects point
addition and dimensionally incompatible displacements.

For E378–E380 additionally use the E308 full-width
8,193-pair generator, substitutions, Boost.Multiprecision
revision and `cpp_rational` model. Set M = 2⁶³−1 and
L = −2⁶³. For each of the following source and target
(scale, origin) pairs, form both coherent coordinates,
convert each into the other system, subtract in each
direction in the corresponding left unit and translate
the first point by ±y target ticks. Require the exact
reduced reading or overflow for each of the six results.

| Source | Target |
|---|---|
| 3/2, −7/3 | 5/9, 45967/180 |
| M, L | 1/M, M |
| M/(M−1), (M−2)/(M−3) | (M−2)/(M−3), L/(M−4) |
| 1, L | 1, M |
| 1, 2/7 | M, 2/7 |

All 245,790 outcomes agreed, including 210,492 overflows.

## Boost.Geometry spherical projections

Use [E321's Boost.Geometry revision, license and compiler
settings](#boostgeometry-spherical-paths). Include the
sphere kernels under `srs/projections/proj/merc.hpp` and
`stere.hpp`. Before those headers expose the long double
overloads of sin, cos, tan, asin, atan, atan2, fabs, log
and exp from `<cmath>`. Use unit radius, scale k0 = 1,
no false offsets and long double throughout. Compare scalar
and widths 1, 2, 4 and 8. Each row has 129 points.

For i = 0…255 set center longitude to
((167i mod 1440)−720)/4 degrees. For j = 0…128 use
k = 371i + 137j + 13, longitude ((1423k mod 2880)−1440)/8
and latitude ((751k mod 1439)−719)/8 degrees.
Wrap the relative longitude to [−180,180) before calling
`detail::merc::base_merc_spheroid::fwd` in radians.
E381 requires absolute error ≤2×10⁻¹³ times max(1,|ref|)
per coordinate. Test poles and their immediate neighbors
separately. Boost's forward kernel excludes a band of
10⁻¹⁰ radians around either pole.

For E382 use the same centers and indices with
x = ((349k mod 769)−384)/128 and
y = ((331k mod 2049)−1024)/128. Apply the Mercator
kernel's `inv` to x,y, convert to degrees and add the
central meridian. Bound latitude and wrapped longitude
errors by 5×10⁻¹² degrees. All 330,240 fields per panel
passed for E381 and E382.

For E383 use E381's point grid and center longitude
with center latitude ((67i mod 641)−320)/4 degrees.
Use `detail::stere::base_stere_spheroid` in oblique
mode with sinX1 and cosX1 of the center latitude,
akm1 = 2 and phi0 in radians. Call `fwd`. Bound the
Euclidean difference by 3×10⁻¹¹ times max(1, reference
radius). The 330,240 fields passed. Test polar frames
and nearly antipodal directions independently. The
oblique kernel rejects 1 + dot ≤10⁻¹⁰.

For E384 take E382's plane grid and E383's centers
and parameters. Apply the stereographic kernel's
`inv` and compare as for E382 with a 4×10⁻¹⁰ degree
budget including the less well conditioned longitudes.
All 330,240 fields passed. Native tests additionally
check both polar modes, the radial law and simultaneous
maximum finite x and y.

## Boost.Math Haar filters

Use [Boost.Math 4786dccb6968cc60996879e6eefd19bcc8ad0f10](https://github.com/boostorg/math/tree/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/filters)
at [Boost b814cc4b177ee46477139c5a2f4e9af5c80b4e43](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
Use the E381 compiler settings. From
`boost/math/filters/daubechies.hpp` take
`daubechies_scaling_filter<long double,1>()` and
`daubechies_wavelet_filter<long double,1>()` as the
two filter rows. No matching packed finite-signal
transform was identified. Compare compositions of
these filters and defer direct end-to-end library
comparison. The pinned Mojo standard library supplies
`SIMD.shuffle` with static masks and checked scalar
classification. Native tests compare independent
pair trees and energy identities.

For n = 0…257 and 4099 take x[i] =
((71i+13i²+23) mod 251 −125)/8. Compare all results
at widths 1, 2, 4, 8 and 16. Require equal widths
and absolute error ≤2×10⁻¹³ times 15.625 against
the filter model. E385 takes the two row dot products
with every consecutive pair in order. Append an odd
carry to the low band before the detail band.

For E386 treat x as packed bands and take the transpose
of the E385 matrix, restoring the odd endpoint. Native
tests include arbitrary coefficients and independent
impulse responses. Both panels compare 186,260 values
with the same width and error requirements.

For E387 apply E385 recursively to the leading
ceil(n/2) samples, stopping when fewer than two
remain. Compare the entire packed result against
`HaarPyramid[width](x).coefficients()`. All 186,260
values matched within budget. Separately test every
legal partial depth on selected lengths, band origins,
invalid depths and reconstruction.

For E388 start from E387. Set detail magnitudes at
or below the binary64 cutoff 1.123 to zero. Repeat
with larger magnitudes also reduced by that amount.
After each edit apply the transposed filters to the
nested prefixes in reverse order. All 372,520
reconstructed values matched. Exact ties are covered
separately using the value of a stored detail.

## Boost.Accumulators positive means

Use [the E325 Boost.Accumulators revision, license and
builds](#boostaccumulators-threshold-tails). See
`statistics/mean.hpp`, `statistics/weighted_mean.hpp`
and their sum dependencies. No direct positive-stream
geometric or harmonic mean was identified. Use a
long double `accumulator_set` on transformed samples
for shared arithmetic and defer a direct standalone
comparison. Native tests compare the pinned standard
library's power, square root and other scalar primitives
plus independent products, rational sums and replication.

For i = 0…4095 take j = 0…(i mod 65) and k =
113i + 71j + 17. Form x = (0.5 + (37k mod 997)/2048)
times 2 to the power ((991k mod 2001)−1000). Compare
one scalar stream and widths 1, 2, 4, 8, 16, allowing
relative error 5×10⁻¹³ plus three subnormal steps.
Require finite positive output. For E389 apply
`tag::mean` to log(x) and exponentiate the result.

For E390 use `tag::mean` on 1/x and invert the mean.
Native checks use exact rational reciprocals for
small integers and include the smallest positive
binary64 sample. Both E389 and E390 compare 24,576
values.

For E391 keep the same x and take weights
(0.5 + (53k mod 991)/2048) times 2 to the power
((701k mod 2001)−1000). Feed the log values into
`tag::weighted_mean` using the `weight` keyword and
exponentiate. The native count reflects positive
weights. Also test zero weights and integer replication.

For E392 use E391's weights on 1/x and invert the
result. Test extreme ratios with algebraic identities
outside the shared range. Both weighted panels
compare 24,576 values including all batch widths.

## Boost.GIL grayscale morphology

Use [Boost.GIL 9f4045a3cd8925cb66079cb38ef56584927ad1e2](https://github.com/boostorg/gil/tree/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_processing)
at [Boost b814cc4b177ee46477139c5a2f4e9af5c80b4e43](https://github.com/boostorg/boost/tree/b814cc4b177ee46477139c5a2f4e9af5c80b4e43)
under the [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt).
Follow the E381 build procedure. Include
`boost/gil.hpp`, then `image_processing/kernel.hpp`
and `image_processing/morphology.hpp`. Make a packed
gray8 image for each width 1, 2, 7, 17, 33 and 65 and
height 1, 3, 7 and 11. Pixel i is
(71i+13i²+23) mod 256 in row order. Use centered
all-ones square kernels of side 1, 3, 5 and 9,
passing the total coefficient count to the iterator
constructor of `detail::kernel_2d<int>`. All 11,000
bytes of `opening` agreed with E393.

Repeat with widths 7, 65 and 257, height equal to
one plus half the width rounded down, and square
windows of side 3, 7 and 15. Use the same pixel
formula with a 64-bit index and start one pixel
into a contiguous buffer. All 105,978 additional
output bytes agreed. The independent [level-set
comparison](gray-morphology.md#verification) also
covers even footprints, reversed rows and padded
spans. The pinned standard library supplies list
storage, borrowed spans and SIMD arithmetic.
