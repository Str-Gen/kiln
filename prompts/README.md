# Kiln prompts for GPT-6.3 Astra

For two independent 14-hour sessions, use [persistent mode](persistent.md).

For the coordinated two-batch run through F212 and E240, use the
[nuccore and worker prompts](nuccore.md).

## One persistent session, two machines

Use the [paired opening prompt and recovery guide](paired.md) when one
session owns both worktrees. On blue0 follow C128 with
[F001–F040](f-series.md), [F041–F080](f-continuation.md),
[F081–F120](f-next.md), [F121–F168](f-extensions.md) and
[F169–F208](f-adapters.md).
On blue1 follow D128 with [E001–E144](e-series.md),
[E145–E192](e-next.md), [E193–E232](e-extensions.md) and
[E233–E264](e-numerics.md).
The [earlier expansion](expansion/README.md) is a source of ideas. Check
current exports before picking up an older assignment.

### Setup

Start in the existing Kiln checkout. Keep it available for integration.

```bash
git branch --show-current
git status --short
git worktree list
git branch -vv
```

Reuse existing trees and branches. For a missing worktree with an existing
branch, use `git worktree add ../kiln-blue0 astra/blue0`, substituting
blue1 as needed. Only for a fresh pair, choose a reviewed common commit
that includes both previous queues and create the missing branches.

```bash
base=$(git rev-parse HEAD)
git worktree add -b astra/blue0 ../kiln-blue0 "$base"
git worktree add -b astra/blue1 ../kiln-blue1 "$base"
```

Uncommitted files stay in the original checkout. Reconcile any unfinished
work explicitly. Check branch and short status inside each worktree before
editing. The launch machine needs access to ~/slices and existing leases.
Scope SLICES_PROJECT_ID and SLICES_EXPERIMENT to the shell when necessary.
Keep credentials outside the repository.

## Separate sessions

For one session per worktree, use the [blue0](blue0.md) or
[blue1](blue1.md) prompt in the matching tree. Each session owns only its
assigned host. Use the [shared testing protocol](shared.md#cross-vendor-verification)
and each queue's host instructions. The [bitset example](../docs/cross-cpu.md)
illustrates why the same SIMD width can perform differently across CPUs.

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
Both columns record historical assignments preceding Horizon.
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
