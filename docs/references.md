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
