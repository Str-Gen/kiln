# Kiln · 14 hours of parallel development

## Launch blue0 in ~/kiln-blue0

> Run persistent Astra on astra/blue0 for the 14-hour window. Follow
> prompts/persistent.md, including the verification and renewal rules.
> Own blue0 exclusively. Start F205, continue through F300 and replenish
> before exhaustion. Use $mojo-syntax and the Mojo cheat sheets. Start
> now, implement and verify continuously, and leave a resumable handoff.

## Launch blue1 in ~/kiln-blue1

> Run persistent Astra on astra/blue1 for the 14-hour window. Follow
> prompts/persistent.md, including the verification and renewal rules.
> Own blue1 exclusively. Start E233, continue through E328 and replenish
> before exhaustion. Use $mojo-syntax and the Mojo cheat sheets. Start
> now, implement and verify continuously, and leave a resumable handoff.

## Operating agreement

This is a distinct run mode. It replaces the two-batch stop, historical
host assignments and Intel cadence in older prompts. Read AGENTS.md,
[shared](shared.md), [Mojo and acceptance](nuccore.md#mojo-and-acceptance)
and only your worker section there. One editor per branch on nuccore.
No subagents, cross-worker access, pushes, lease changes or main edits.
Nuccore owns coordination through checkpoints and verification. Workers
never wait for each other. Do not start a second editor on your branch.

1. Check branch, status, recent commits, previous logs and live jobs.
   Record UTC start and deadline once in the existing worker checkpoint.
   Use the user's shared cutoff if supplied, otherwise launch plus 14 hours.
   Resume against the original deadline after interruption or compaction.
   Stop remote work before lease expiry and save results in time.
2. On nuccore source ~/kiln-records/dec29/slices-env.sh before using
   ~/slices/s. Check whoami, ls and status for your worker. Confirm SSH
   identity, lease, load, disk and Mojo pin. Read the matching baseline
   log and baseline.sh in ~/kiln-records/dec29 for the verified setup.
   Recheck routing each lease. Never copy credentials. If auth expires,
   notify the user and continue independent local work.
3. Keep a private warm AMD workspace and separate frozen validation
   directories. Sync only project inputs. Never touch another job's
   files or update a running snapshot. Use both CPU and memory headroom
   to size concurrency. Start with four independent test processes,
   measure elapsed time and peak memory, then tune. Avoid nested build
   oversubscription. Time benchmarks alone on an idle host. Overlap
   AMD builds with the next contract, reference inspection or test design.
4. Write failing native tests and examples before implementation. Apply
   the linked Mojo rules and pin. For reusable families use associated
   types, constrained policies and compile-time dispatch where useful.
   Generate dtype, mode and width test combinations at compile time.
   Keep scalar oracles, verify unaligned tails and width one, measure
   speed, allocations, code size and compile cost. Preserve ordered effects,
   reduction semantics and origins. Keep libraries and drivers pure Mojo.
5. Every four IDs freeze the reviewed tree and run the complete locked
   AMD wave checks from shared.md, including package consumers. Keep
   outstanding runs attached to their exact commit. Fix failures before
   building on affected code. Continue unrelated work while checks run.
   Update profiling/blue0/horizon.md or profiling/blue1/E.md with UTC,
   commit, tree, tasks, counts, logs, pending checks and next action.
6. On major components (new public family, layout, ownership model,
   numerical kernel or SIMD dispatch) submit focused Intel checks from
   nuccore. Include relevant example and build tasks. Example invocation
   from the worker worktree, replacing the test with the affected tasks

       rev=$(git rev-parse HEAD)
       bash prompts/intel-check.sh "$rev" test-sparse-matrix build &

   Record PID and printed run directory. The helper waits under the
   shared lock in the background and tests a clean archive. Read log
   and status before claiming coverage. A missing status is pending.
   Keep at most one outstanding Intel job per worker. Record later
   candidates in order and drain as capacity returns. Never benchmark
   against other running workloads. Keep AMD work moving.
7. Every two hours publish a local checkpoint with the latest passing
   tip and pending IDs. A separate nuccore reviewer can combine verified
   tips in a disposable worktree without editing either branch. At major
   integration milestones and final handoff, check exports, task reachability,
   package consumers and the combined full locked suite under the same
   Intel lock. Leave integration explicitly pending if no reviewer runs.
8. Reserve the last 60 minutes for validation, regressions, missing
   comparisons, docs and handoff. Start slow suites earlier based on
   observed duration. End with verified IDs, pending work, reproducible
   commands and exact next action. Do not claim queued work as passed.

## Queue selection

These are candidate contracts, four per row in ID order. Start with
the detailed linked waves. Then work top down within your domain.
Before each wave check exports, docs/boost.md, the pinned stdlib and
actual Boost headers. Record revision, license, matching semantics,
complexity and independent checks. Replace overlap with the next useful
missing contract in the same family. Log substitutions before coding.
Prefer completing durable components over maximizing ID count.

When four rows remain, add eight more four-operation waves in a
worker-specific roadmap file. Repeat throughout the window. Rank by
repeated use, current gaps, dependencies and independent testability.
Blue0 owns containers, graphs, ranges, text and system utilities.
Blue1 owns math, numbers, arrays, statistics, geometry and imaging.
If blocked, preserve a reproducer and move to an independent row.
Do not recycle IDs, lower the acceptance bar or stop at the table end.

## blue0 · 24 waves

| IDs | Four operations | Independent check |
|---|---|---|
| F205–208 | [Graph augmentation and clustering](f-adapters.md#wave-52--graph-augmentation-and-clustering) | Cut and tree witnesses |
| F209–212 | [Stable copies and borrowed adapters](nuccore.md#wave-53) | Tagged lists and callback traces |
| F213–216 | Intrusive AVL hooks, insert, equal range, unlink | Sorted records, balance and destruction after every edit |
| F217–220 | Intrusive hash hooks, unique insert, bucket lookup, rehash | Forced collisions, address stability and dual membership |
| F221–224 | Edge maps, keyed maps, transformed reads, composed maps | Explicit tables with permuted identities |
| F225–228 | Padded zip, three-way zip, shared-owner traversal, indexed projection | Unequal lengths and owner drop counts |
| F229–232 | Capture numbering, group spans, optional groups, replacement references | Exhaustive short strings and unmatched groups |
| F233–236 | JSON pointer replace, object insert, array insert, erase | Reparse independent expected documents and failed edits |
| F237–240 | URI scheme setter, authority setter, path setter, query setter | Round trips with delimiters and escaped bytes |
| F241–244 | Incremental line splitting, predicate filtering, line rewrite, final flush | Every input chunk boundary and short sink |
| F245–248 | Owned circular storage, eviction transfer, rotation, cloning | Destruction traces and deque model |
| F249–252 | Associative bulk insert, duplicate policy, merge transfer, bounded output | Sorted pairs and collision-heavy keys |
| F253–256 | Interval endpoint policies, membership, intersection, subtraction | Enumerated points and gaps between endpoints |
| F257–260 | Heap meld handles, post-meld update, erase, stale rejection | Duplicate priorities and ownership generations |
| F261–264 | Multi-index composite keys, prefix bounds, transactional modify, rollback | Rebuild independent sorted indices after edits |
| F265–268 | Graphviz node output, edge output, escaping, property writers | Small golden graphs and quoting cases |
| F269–272 | GraphML keys, vertex records, edge records, document writer | Independent structural fixtures and ID consistency |
| F273–276 | INFO tokenization, nested read, escape handling, serialization | Ordered tree fixtures and invalid input offsets |
| F277–280 | Parser attributes, tuple sequencing, optional values, repeated captures | Explicit parse trees and failed-branch rollback |
| F281–284 | Deep state history, restoration, history reset, nested entry actions | Independent transition traces |
| F285–288 | Signal priorities, one-shot links, nested emission, deferred removal | Callback ordering and mutation traces |
| F289–292 | Typed alignment, checked layout sizing, aligned scratch, reuse policy | Address divisibility and destructor counts |
| F293–296 | Tuple unpack, argument reorder, partial application, fused invocation | Direct calls with move-only fields |
| F297–300 | Sample splitters, bucket counts, stable scatter, parallel sample sort | Tagged scalar sorting, skew, ties and worker-count parity |

## blue1 · 24 waves

Use all eight [E233–E264 waves](e-numerics.md) first, in order.
They cover sparse vectors, floating steps, conditioning, exact counting,
splines, sampling, quadrature and elliptic complements. Then continue below.

| IDs | Four operations | Independent check |
|---|---|---|
| E265–268 | Weighted tail cut, tail mean, variate mean, coherent tail interpolation | Sorted weighted samples and exact ties |
| E269–272 | Integer to float, float narrowing, exactness policy, SIMD conversion masks | Bit boundaries, half ties, saturation and nonfinites |
| E273–276 | Nonzero array bases, reversed axes, signed strides, nested slicing | Enumerate logical coordinates and validate offsets |
| E277–280 | Fixed matrix minors, cofactors, adjugate, checked inverse | Exact tiny determinants and residual bounds |
| E281–284 | Histogram matching, per-channel matching, clipped equalization, tiled blending | Explicit cumulative tables and constant images |
| E285–288 | Mixed partial seeds, product rule, composition, Hessian extraction | Analytic polynomials and symmetry |
| E289–292 | Interval exp, log, sine, cosine | Certified enclosure checks, extrema and domain cuts |
| E293–296 | Histogram mixed axes, multidimensional flow bins, slicing, projection | Tuple-key frequency table and mass conservation |
| E297–300 | Signed 128-bit base formatting, unsigned formatting, base parsing, bounded output | BigInt round trips and capacity sweeps |
| E301–304 | Decimal special values, classification, total ordering, propagation | Explicit signed zero, infinity and NaN tables |
| E305–308 | Typed dimension bases, derived systems, scale conversion, mixed quantities | Exact ratios and negative compilation probes |
| E309–312 | Sparse diagonal extraction, row scaling, column scaling, transposed products | Dense models and empty supports |
| E313–316 | Rosenbrock stage solve, embedded error, adaptive controller, dense output | Stiff analytic systems, rejection and convergence |
| E317–320 | Orthogonal polygon union, intersection, difference, symmetric difference | Unit-cell occupancy, holes and area identities |
| E321–324 | Spherical distance, bearing, interpolation, cross-track distance | Great circles, dateline crossings and antipodes |
| E325–328 | Threshold exceedances, empirical excess mean, tail fit, return levels | Known synthetic quantiles and degenerate samples |
