# Kiln prompts for GPT-6.3 Astra

[Boost expansion](expansion/README.md) adds two opt-in queues of 32 assignments each.

## Launch two independent sessions from nuccore

Run once from the parent directory. Leave the main clone for integration.

```bash
git clone git@github.com:Str-Gen/kiln.git
git -C kiln worktree add -b astra/blue0 ../kiln-blue0 main
git -C kiln worktree add -b astra/blue1 ../kiln-blue1 main
```

Select GPT-6.3 Astra in persistent mode twice. Start each session at its
own worktree root. Use the same opening message in both.

> Read AGENTS.md and start the persistent Kiln queue for this branch.
> Continue independently through all assigned components.

Use the branch-specific queue in [blue0](blue0.md) or [blue1](blue1.md).
The active blue1 queue is [Horizon D01–D128](horizon/blue1.md).
Resume in the same worktree after a restart. No coordinator is needed.
The launch machine needs access to ~/slices and the existing lease.
Set SLICES_PROJECT_ID and SLICES_EXPERIMENT in the launch environment if
automatic discovery is ambiguous. Keep credentials outside the repository.

## Testing on both CPUs

Each queue has one AMD host. Both use the Intel launch machine for local
validation. Follow the [shared testing protocol](shared.md#cross-vendor-verification)
to avoid overlapping local timings. Build separately on each CPU and compare
each variant to its own host's baseline. The [bitset example](../docs/cross-cpu.md)
illustrates why one SIMD width can have different effects across machines.

## Individual assignments

For a single assignment, use its prompt with [shared.md](shared.md).
For a standalone copy concatenate the two files, for example
`cat prompts/03-sort.md prompts/shared.md`.

Run `bash prompts/bundle.sh` from the project root to build all 15 standalone
prompts and `build/astra/kiln-astra-prompts.zip` with zip and unzip installed.
The archive contains prompts only. Run each session from the Kiln checkout.

## Original independent queues

| Position | blue0 | blue1 |
|---|---|---|
| 1 | [Harden scans](01-scans.md) | [Regular histogram](02-histogram.md) |
| 2 | [Integer sort](03-sort.md) | [StaticVector](04-static-vector.md) |
| 3 | [Streaming statistics](05-accumulators.md) | [MultiIndex](06-multi-index.md) |
| 4 | [Binary search bounds](07-bounds.md) | [Circular buffer](08-circular-buffer.md) |
| 5 | [Selection and top-k](09-selection.md) | [Bidirectional map](10-bimap.md) |
| 6 | [Sorted set operations](11-sorted-sets.md) | [A* shortest paths](12-astar.md) |
| 7 | [Horspool byte search](13-horspool.md) | [R-tree nearest neighbors](14-rtree-nearest.md) |
| 8 | [Endian readers and writers](15-endian.md) | Queue complete |

Read down each column independently. Rows impose no synchronization.
For blue1 the table records the original assignments preceding Horizon.
Both sessions start from the existing public API. If a useful change from
the other queue is absent, use the local API and record an integration note.

After both sessions finish, integrate their local branches on a fresh branch
from main. Reconcile package exports, Pixi tasks, shared trait names and
reference notes. Run formatting, tests, build and examples on the combined
tree before publishing. Retain the single package while shared traits settle.

## Review checklist

| Component | Native comparison in the default suite | Separate Boost comparison |
|---|---|---|
| Scans | Sort fresh prefixes for extrema, independent sums and ordered string tests | Algorithm inclusive and exclusive scans |
| Histogram | Counter on independently derived labels, explicit edge walk | Histogram regular-axis classification and storage |
| Sort | Direct stable sort on keys and row IDs, unstable sort on keys | Spreadsort ordering and permutation |
| StaticVector | List operation trace and Array indexing | Container static_vector within capacity |
| Statistics | Matching reductions if present, independent two-pass moments | Accumulators with matched denominators |
| MultiIndex | Dict point queries and sorted List range model | MultiIndex dual-index traces |
| Bounds | Span.binary_search_by membership and linear boundary model | Range lower_bound, upper_bound and equal_range |
| Circular buffer | Deque plus explicit eviction model | CircularBuffer mixed end operations |
| Selection | Full stdlib sort, rank and permutation checks | Range nth_element and partial_sort |
| BiMap | Two Dict views and a separate pair list | Bimap unique unordered sides |
| Sorted sets | Set on unique inputs, Counter for multiplicity | Range set algorithms |
| A* | Tiny exhaustive List model and Kiln Dijkstra | Graph astar_search |
| Horspool | StringSpan.find for text, independent byte search and Kiln KMP | Algorithm boyer_moore_horspool |
| R-tree nearest | Independent distances on live records and stdlib sort | Geometry nearest with tie-aware comparison |
| Endian | SIMD.from_bytes, byte_swap and literal wire fixtures | Endian load and store |

Require an example a new user can run, operation bounds with justification,
and a candid list of tested architectures. A passing model comparison cannot
establish speed or the usability of the API. For human review, ask a reader
to adapt the example to their own record or input and note where they need
to consult the implementation.
