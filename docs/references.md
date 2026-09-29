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

## Iterative segment tree

No suitable Boost segment-tree counterpart has been identified; external
comparison remains deferred. The [implemented contract](iterative-segment-tree.md)
records the CLRS fourth-edition foundation, inspected Mojo 1.1.0 stdlib revision
and files, ownership/monoid assumptions, native model procedure, and native
validation commands. It makes no external comparison or performance claim.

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
