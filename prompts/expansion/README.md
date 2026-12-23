# Kiln · Boost expansion

**64 proposed features across 30 Boost repositories.** Each session owns
32 assignments in eight independent waves. Every assignment names a bounded
deliverable, acceptance cases and a source header at a specific revision.
Track coverage by verified operation. For example, A32 covers JSON
strings only. No expansion item is marked implemented by this plan.

Start with broadly reusable operations on existing Kiln storage. Then
take on stateful APIs and larger algorithms once the testing patterns
are established. The last waves include substantially harder work.
The split balances ownership and task count. Completion times may differ.

| Wave | [blue0 · algorithms and numerics](blue0.md) | [blue1 · containers and graphs](blue1.md) |
|---|---|---|
| 1 | A01–04 Stable merge, run compaction, permutations, stable partition | B01–04 Bit navigation, bounded strings, devector, stable sequence |
| 2 | A05–08 Trim, split, escaped records, replacement | B05–08 Flat multimap, hash multiset, sequenced index, one-to-many relations |
| 3 | A09–12 Integer parsing and formatting, hex, UUID text | B09–12 Ring views, mutable heap handles, interning, Bloom membership |
| 4 | A13–16 Windowed, weighted and paired moments, streaming quantile | B13–16 Components, bipartiteness, DAG paths, Prim forests |
| 5 | A17–20 String and float sorting, partial sorted copy, Boyer–Moore | B17–20 Split intervals and maps, variable and category histograms |
| 6 | A21–24 Checked integers, common factors, rationals, polynomials | B21–24 Blocks, transitive closure and reduction, Johnson paths |
| 7 | A25–28 Linear fit, bisection, interpolation, quadrature | B25–28 Hulls, polygon containment, segment intersections, rectangle union |
| 8 | A29–32 Dense arrays, sparse products, RK4, JSON strings | B29–32 Global cut, general matching, betweenness, packed R-tree construction |

## Launch in the existing sessions

Send the corresponding message in each worktree. The expansion is opt-in.
The [original queue](../README.md) keeps its existing launch instructions.
These worktrees share a Git object database, so blue1 can read the committed
plan without touching blue0's working files. The plan revision can also be
pinned by substituting its commit ID for `astra/blue0` in the two commands.

### In kiln-blue0

> Run the new Kiln Boost expansion only on astra/blue0. Read AGENTS.md,
> prompts/shared.md, prompts/expansion/run.md and prompts/expansion/blue0.md.
> Replace the old assignment list with A01–A32. Start or resume the first
> unfinished ID and continue independently through all eight waves.
> Use only this worktree, the shared locked Intel machine and AMD blue0.
> Commit verified increments locally. No coordinator, subagents, push or merge.

### In kiln-blue1

> Run the new Kiln Boost expansion only on astra/blue1. Read local AGENTS.md
> and prompts/shared.md. Read the new instructions from the shared Git
> database with `git show astra/blue0:prompts/expansion/run.md` and
> `git show astra/blue0:prompts/expansion/blue1.md`. Replace the old assignment
> list with B01–B32. Start or resume the first unfinished ID and continue
> independently through all eight waves. Use only this worktree, the shared
> locked Intel machine and AMD blue1. Commit verified increments locally.
> No coordinator, subagents, push or merge.

For a separate clone without those objects, run
`bash prompts/expansion/bundle.sh` here and provide the matching file from
`build/expansion/` to that session as its task. Each generated file includes
the [agreement](run.md), original [verification protocol](../shared.md)
and only its own assignments. The checkout still supplies AGENTS.md and
the project documentation.

## Ownership and acceptance

- Blue0 owns new range, text, codec, statistical and numerical modules.
  Blue1 owns storage, indexes, bitsets, histograms, graph and spatial modules.
  In particular, A13 owns rolling statistics and B09 owns ring storage.
  A13 can use stdlib Deque. B03 and B04 need no blue0 permutation helper.
  B19 and B20 can merge counts without any new numerical code.
- Blue1 may build on its original MultiIndex, BiMap, circular buffer and
  histogram work when present. Inspect those APIs first. B21–24 can use
  existing graph representations directly. B32 requires only range queries
  for verification. A20 always has the original Kiln KMP baseline.
- Avoid new names that shadow stdlib imports. Before wave 1 inspect List,
  Array, Span, Deque, BitSet, Dict, Set, Counter and BinaryHeap plus the
  sorting and iteration primitives of the pinned release. Prefer a local
  extension over duplicating a complete container for a single operation.
- Keep a ledger per branch as specified in the agreement. At each wave
  record shipped, partial and blocked IDs separately, with evidence per ID.
  A numerical estimate needs an accuracy study. An optimized path needs
  measured benefit on its stated workloads. A partial semantic match must
  identify the exact shared domain. An unavailable comparison stays open.
- During later integration reconcile exports and task lists by union,
  preserve both reference appendices and rerun all examples and suites on
  the combined package. Review duplicate traits and ownership rules before
  moving shared helpers. Neither session performs integration.

The scope remains CPU-first and pure Mojo. This plan defers network
services, OS wrappers, language bindings, distributed runtimes and broad
framework ports. Boost supplies comparison targets only. The planning
baseline, licensing and refresh procedure are in the [agreement](run.md).
