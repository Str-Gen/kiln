# Kiln · next 128 assignments

**Draft for review.** This doubles the 64 assignments proposed at
`580f080:prompts/expansion/README.md`. It leaves both persistent queues
unchanged. No ID here implies implementation, external equivalence or a
delivery estimate.

Start with a short audit of the previous expansion, then pilot eight assignments
in wave 1. The first release candidate covers waves 1–4, with 32 proposals
for everyday collection, parsing and data movement tasks. Reassess the
remaining 96 against actual usage, defects and maintenance costs before
scheduling them. Wave numbers express priority inside each track. The
two sessions can progress independently.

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

- **Waves 1–4** should support a bounded record reader and a cache serving
  indexed lookups. Measure caller allocations, bytes moved and failure recovery.
- **Waves 5–8** should support extracting fields from structured records
  and replaying changes in a network. Test chunk boundaries and repeated edits.
- **Waves 9–12** introduce the highest proof and numerical risks. Review
  conditioning, resource limits and counterexamples before optimizing.
  D47 can proceed in stages. A Boolean answer alone leaves its witness work open.
- **Waves 13–16** bring the pieces together. Compare repeated queries and solves
  with rebuilding from scratch. Report memory peaks and workloads where reuse loses.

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
   prerequisite calls for a small adapter or a recorded dependency. Preserve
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

Each row links to a file in a module pinned by the
[Boost planning revision](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/0a88d6c4156283adb7e9333321bae8c9824a443c/LICENSE_1_0.txt).
Paths were checked against local module checkouts. These are starting points
for inspection. Before implementation resolve HEAD and its gitlinks again
or document the permitted 1.93.0 fallback. Confirm the symbol, license,
build flags and matched domain in the tracked reference appendix. Keep C++
in ignored sources and all shipped code native Mojo.

Some proposals deliberately combine primitives. For C05 compare sortedness
of the repaired sequence. For C32 compare Pearson correlation on average
ranks. For C57 compare each segment separately. For D01–04 validate eviction
against native traces while checking index behavior against Boost. For D13–14
use enumerated bit positions. For D30 compare graph snapshots, and for D42
compare transformed flows. D57–60 can compare query results even when tree
layouts differ. When no direct counterpart exists record the gap and defer
that external comparison. Keep native correctness checks independent.
