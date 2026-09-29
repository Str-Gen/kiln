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
