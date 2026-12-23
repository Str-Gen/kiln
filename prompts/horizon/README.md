# Kiln Horizon · 256 pure Mojo assignments

Each track has 128 assignments in 32 waves of four.
Waves 1–16 preserve the 128 assignments from `3ffc25b`. Waves 17–32 add
128 more. The earlier A/B expansion at `580f080` is separate. The
[blue1 queue](../blue1.md) activates D01–D128 on its branch.
No ID here implies implementation, external
equivalence or a delivery estimate.

Start with a short audit of the previous expansion, then pilot eight assignments
in wave 1. The first release candidate covers waves 1–4, with 32 proposals
for everyday collection, parsing and data movement tasks. Reassess the
remaining 224 against actual usage, defects and maintenance costs before
scheduling them. Wave numbers express priority inside each track. The
two sessions can progress independently.

## Pure Mojo contract

This applies to **every ID from C01 through C128 and D01 through D128**.
Implement the algorithm, data representation, invariants, allocation and
error handling in Mojo. Reuse Kiln modules and the pinned Mojo standard
library. Keep public examples, default tests, independent correctness
models and maintained benchmark drivers in Mojo as well.

1. **Review the implementation path.** Trace the public call through its
   helpers. Reject Boost wrappers, C or C++ shims, Python bridges, foreign
   kernel calls, linked third-party binaries and subprocess delegation.
   A missing primitive calls for a native implementation or an explicit
   dependency. For example, C106 needs native reflector construction and
   application, and D82 needs native transitions, failure links and outputs.
2. **Prove the package stands alone.** Use a clean checkout of the candidate
   revision with the pinned Pixi environment installed. Leave out ignored
   `sources/`, `experiments/`, `profiling/` and prior build products. Run
   `pixi run --locked test`, `pixi run --locked build`, the affected examples
   and maintained drivers offline. Compile a separate Mojo consumer with
   `-I build` and run it without Boost or comparison binaries. Record commands
   and results for each required host. Check the build inputs as well as the
   executable dependencies, since static linkage can hide a foreign kernel.
3. **Isolate comparisons.** Keep Boost C++ in an external reference executable
   under ignored `sources/`. Run it separately on matching fixtures and
   compare outputs outside the library and default suite. Never require
   Boost for installation, compilation, tests or normal execution. Never use
   an external result to implement a fallback. Document comparison gaps.

## Scope by wave

| Wave | [blue0 · algorithms and numerics](blue0.md) | [blue1 · structures and graphs](blue1.md) |
|---|---|---|
| 1 | C01–C04 Range operations | D01–D04 Cache policies |
| 2 | C05–C08 Sorted and grouped data | D05–D08 Ordered indexes |
| 3 | C09–C12 Text transformations | D09–D12 Collection updates |
| 4 | C13–C16 Number and record codecs | D13–D16 Packed bits |
| 5 | C17–C20 Structured data | D17–D20 Frequency tables |
| 6 | C21–C24 URL components | D21–D24 Multidimensional histograms |
| 7 | C25–C28 Calendar arithmetic | D25–D28 Graph storage and traversal |
| 8 | C29–C32 Descriptive statistics | D29–D32 Connectivity over time |
| 9 | C33–C36 Distribution functions | D33–D36 Graph decomposition |
| 10 | C37–C40 Interpolation | D37–D40 Shortest paths and traffic |
| 11 | C41–C44 Integration rules | D41–D44 Network optimization |
| 12 | C45–C48 Dense linear algebra | D45–D48 Structural graph algorithms |
| 13 | C49–C52 Sparse and structured storage | D49–D52 Planar measurements |
| 14 | C53–C56 Time stepping | D53–D56 Planar validation and clipping |
| 15 | C57–C60 Streaming algorithms | D57–D60 Spatial workloads |
| 16 | C61–C64 End-to-end workloads | D61–D64 Advanced graph workloads |
| 17 | C65–C68 Sequence dynamic programming | D65–D68 Range search |
| 18 | C69–C72 Scheduling and planning | D69–D72 Range indexes |
| 19 | C73–C76 Partitioning sequences | D73–D76 Two-dimensional queries |
| 20 | C77–C80 Streaming text | D77–D80 Editable sequences |
| 21 | C81–C84 Search and replace | D81–D84 Dictionary search |
| 22 | C85–C88 Record formats | D85–D88 Static text indexes |
| 23 | C89–C92 Ordering and selection | D89–D92 Storage and identity |
| 24 | C93–C96 Rolling analytics | D93–D96 Priority structures |
| 25 | C97–C100 Statistical resampling | D97–D100 Tree queries |
| 26 | C101–C104 Numerical stability | D101–D104 Tree optimization |
| 27 | C105–C108 Linear systems | D105–D108 Graph views and files |
| 28 | C109–C112 Iterative solvers | D109–D112 Graph distances |
| 29 | C113–C116 Signal processing | D113–D116 Graph statistics |
| 30 | C117–C120 Raster operations | D117–D120 Graph witnesses |
| 31 | C121–C124 Image analysis | D121–D124 Computational geometry |
| 32 | C125–C128 Batch processing | D125–D128 Spatial search |

- **Waves 1–4** should support a bounded record reader and a cache serving
  indexed lookups. Measure caller allocations, bytes moved and failure recovery.
- **Waves 5–8** should support extracting fields from structured records
  and replaying changes in a network. Test chunk boundaries and repeated edits.
- **Waves 9–12** introduce the highest proof and numerical risks. Review
  conditioning, resource limits and counterexamples before optimizing.
  D47 can proceed in stages. A Boolean answer alone leaves its witness work open.
- **Waves 13–16** bring the pieces together. Compare repeated queries and solves
  with rebuilding from scratch. Report memory peaks and workloads where reuse loses.
- **Waves 17–20** focus on programming challenges, text and mutable storage.
  Verify reconstructed solutions, arbitrary chunk boundaries, persistent
  snapshots and position changes after edits.
- **Waves 21–24** combine search, record parsing and ordering with indexes
  and storage. Measure retained bytes, comparator calls and handle validity.
- **Waves 25–28** cover statistics, solvers, trees and graph representations.
  Include repeatable draw streams, convergence failures, disconnected inputs
  and complete witnesses. Treat numerical breakdown as a distinct outcome.
- **Waves 29–32** cover signals, images, large batches and spatial search.
  Sweep row strides and batch sizes, compare results with direct models,
  and record peak working memory and worst-case candidate counts.

## Before wave 1

Use the [existing roadmap](../../docs/roadmap.md), [reference policy](../../docs/references.md)
and [shared protocol](../shared.md). Inspect the actual branch and pinned
stdlib first. The prior A/B list is a planning input. For example, check
whether A30 already canonicalizes sparse triples before accepting C49.
If it does, verify the existing operation and record only the missing behavior.
Reusing a working operation can close a gap without adding another public API.

The blue1 expansion at `6d989f0` added 39 TestSuite cases across 32 runners.
A case can enumerate thousands of inputs. Record both case counts and the
actual domain tested. Use these four probes to decide which parts to revisit.

| Prior work | Proposed independent audit | Evidence to keep |
|---|---|---|
| A-series codecs and numerics, where present | Try truncation at every byte, adjacent representable values and failures after partial output | Exact rejected offsets, maximum observed errors and rollback checks |
| B21, B24, B29–31 graph results | Relabel and shuffle inputs, validate complete witnesses and compare small exhaustive models | Seed, minimized failing graph, partition or path and comparison rule |
| B25–28 and B32 spatial results | Exercise maximum coordinate differences, duplicate boxes, exact fractional hits and mixed insert/delete after packing | Arithmetic bound, scan results, occupancy and covering audit |
| All benchmark drivers | Recheck setup boundaries, vary inputs outside the timed loop and compare full outputs before timing | Raw outputs and evidence the work ran, especially for B27’s constant disjoint case |

Start each session with one small vertical slice. For C01, rotate a borrowed
window without disturbing guard elements. For D01, replay a capacity-two cache
through insert A, insert B, read A, insert C. B must be evicted. Check a failed
lookup leaves recency untouched. Include capacity zero and payload destruction.
Use the pilots to establish the evidence format before multiplying the work.

## How to read an assignment

1. C belongs to `astra/blue0`, D to `astra/blue1`. Reuse entries refer to
   earlier IDs on the same track, or the original numbered prompt. A missing
   prerequisite calls for a small native Mojo helper or a recorded dependency. Preserve
   branch isolation and never require a cross-branch merge to advance.
2. Start from CLRS fourth edition where applicable. Write an example and
   failing native test first. State bounds for time, memory, element copies
   and numeric range. Define invalidation, empty input, failure atomicity and
   worst-case behavior. For searches with a budget, distinguish incomplete
   results from a proof that no solution exists.
3. Compare overlapping operations directly with pinned Mojo stdlib types and
   functions. Prefer List, Span, Deque, Dict, Set, Counter, BinaryHeap, BitSet
   and builtin sorting where appropriate. Include independent models for
   missing operations. On numerical tasks state absolute and relative tolerances,
   conditioning limits, nonfinite behavior and a reason for each threshold.
4. Implement a scalar baseline. Evaluate SIMD for contiguous hot loops such
   as C05, C46, C57–60 and D15. Test scalar equivalence, misalignment and
   tails. Retain optimized paths only with evidence for a named workload.
5. Keep one reviewable local increment per assignment. Separate examples,
   tests, documentation and scratch drivers. For large algorithms split the
   work into verified increments under the same ID. Preserve both sets of
   exports and task registrations during later integration.

## Evidence required for each decision

| Question | What the record should contain |
|---|---|
| Does it run independently? | Native source path, build input review, clean offline suite and package consumer results without Boost |
| Does the API meet its contract? | Example, model, input domain, seed, adversarial cases, failing test before the change and remaining exclusions |
| Was it reviewed? | A second pass over the staged changes, invariant or error analysis, attempts to break the design and findings resolved or outstanding |
| Which platforms passed? | Commit, source digest, exact compiler and lockfile, component tests, example, build and independent package consumer for Intel and assigned AMD |
| What does Boost verify? | Matched operations, unsupported cases, exact revision and adapter, full small-output comparisons and validated certificates for nonunique answers |
| What was measured? | Construction, steady state and validation separately, representative and adversarial sizes, consumption strategy, repeated timings with spread and memory or operation counts |

At each wave run the locked full suite on both hosts. Recheck all earlier
affected components after any shared change. Keep the Intel lock and assigned
AMD alias from the shared protocol. Keep raw logs under
`profiling/<ID>/{intel,amd}/` and a branch ledger under
`profiling/<alias>/horizon.md` if the draft is activated. Record task counts,
case counts, workload counts and timing repetitions separately. Mark each
dimension as pending, passed, partial, blocked or inapplicable with a reason.
A timing checksum cannot establish full output equality. A measured slowdown
is a valid outcome. Carry unresolved risks forward in the release notes.

## Boost inspection map

Header links point to modules pinned by the
[Boost planning revision](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/0a88d6c4156283adb7e9333321bae8c9824a443c/LICENSE_1_0.txt).
Paths were checked against local module checkouts. These are starting points
for inspection. Before implementation resolve HEAD and its gitlinks again
or document the permitted 1.93.0 fallback. Confirm the symbol, license,
build flags and matched domain in the tracked reference appendix. Keep C++
in ignored sources and all shipped code native Mojo.

For waves 17–32, 23 entries identify a candidate for the operation,
60 identify a partial comparison and 45 defer external comparison.
For example, C65 can compare insertion positions with lower_bound, but
still needs a native subsequence witness check. D125 can compare returned
IDs with an R-tree, while native tests must inspect the kd-tree splits.
For C66 and D82 no suitable Boost comparison has been identified. Record
the gap and run the native model regardless. All links in waves 1–16
retain their original candidate status and the limits below.

Some proposals deliberately combine primitives. For C05 compare sortedness
of the repaired sequence. For C32 compare Pearson correlation on average
ranks. For C57 compare each segment separately. For D01–04 validate eviction
against native traces while checking index behavior against Boost. For D13–14
use enumerated bit positions. For D30 compare graph snapshots, and for D42
compare transformed flows. D57–60 can compare query results even when tree
layouts differ. When no direct counterpart exists record the gap and defer
that external comparison. Keep native correctness checks independent.
