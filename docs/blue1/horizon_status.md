# Blue1 Horizon verification

[Preliminary B01–B32 audit](audit.md) · [Per-assignment results](horizon.md) · [Build and verification records](horizon_verification.tsv) · [Peak memory](horizon_memory.md)

## Coverage on 22 December 2026

The 128 local implementation commits add 128 default test runners
and runnable examples. The [preliminary audit](audit.md) also
strengthened existing runners. The compiler remains Mojo 1.3.0
(421b1046). The Pixi lockfile is unchanged from `2bd2f7b`.

| Evidence | AMD blue1 | Intel under the shared lock |
|---|---:|---:|
| Component checks including source and package consumers | 128 | 85 |
| Complete offline waves with builds and both maintained drivers | 32 | 19 |
| External panels with matched outputs on the stated domain | 101 | 69 |
| Independent native panels without an external counterpart | 27 | 16 |

Each completed full suite had zero failures and zero skips.
The three standalone checks count as tasks without a TestSuite
summary. Repeated passes in successive waves cover earlier code
again. Driver agreement compares the data fields excluding time.

The initial audited suite had 444 cases. The new runners added
492 cases at their first checkpoints. The compact snapshot tests
added three more and gap relabeling added one. The final suite
contains 940 cases across 220 runners.

The shared Intel lock limited verification time. The following
checks remain open. Component results on individual revisions
and full waves are recorded separately.

| Intel evidence still needed | Assignments |
|---|---|
| Component checks | D86–D128 |
| External traces and timings | D87, D89, D91, D93–D96, D101–D103, D105–D117, D119–D123, D125–D128 |
| Native panels including retained-input replays | D86, D88, D90, D92, D97–D100, D104, D118, D124 |
| Full suites and driver comparisons | Waves 20–32 |

The Boost panels cover named operations and configurations only.
No suitable external comparison was identified for
D65–D68, D70–D73, D75, D78–D84, D86, D88, D90, D92, D97–D100, D104, D118, D124. The native tests and panels cover those operations.
The AMD external runs matched 101,198,360 lines and
12,492 timing keys per engine. The Intel subset matched
86,501,210 lines and 8,928 keys per engine, with
identical non-timing outputs across hosts. A trace line can be
a header or one field. These counts exclude superseded timings
and supplemental studies. They measure replay coverage.

## Additional final-package check

Two temporary native consumers use the final D128 export with
`-O2 --fp-mode contract=off -I build`. The library source directory
is moved aside after packaging. One consumer calls the 155 test
functions from D86–D128 directly. The second runs the 128 example
bodies in ID order. The scratch modules use distinct entry points
because the compiler rejects importing multiple mains. Invoking
test discovery from those imports also triggered compiler recursion.
The direct check retains the original test bodies, helpers and
assertions. Each example's output is compared with the corresponding
package record. This check is supplementary. The table above
counts individual component revisions and full waves separately.

Both hosts executed all 155 cases and reproduced every example's
output. The first comparison used D41's earlier output and found
one extra line on both machines. Commit `b2a0b01` added a second
shipment value using gap relabeling. The revised D41 output was
already recorded during that change on both hosts. Using that
record gives exact agreement across all 128 examples.

On both hosts the final package also passed three fresh runs
each of the original D97 and D124 test programs built with
`-O3 -D ASSERT=all --sanitize address -I build`. These runs
used standard test discovery. All 21 case executions per host
passed. The sanitizer covers the exercised paths.

## Remaining risks

* [D53](horizon.md#reference-discrepancy) retains a reduced
  disagreement with the Boost closed-linestring simplicity check.
  The measured ring validation covers only the documented domain.
* [D97](euler_lca.md) replaced a fused constructor that hung or
  failed bounds checking. In the diagnostic run with parents
  `[4, 3, -1, 4, 2, 0, -1, 6, 7, 2]`, an index of 10 exceeded
  the valid range 0–9. The original cause remains unresolved.
  The replacement passed the parent-walk model and repeated AMD
  builds with assertions and AddressSanitizer.
* [D124](enclosing_disk.md) uses exact support decisions and
  rounded output. Its fixed shuffle leaves cubic worst-case time.
  The scaled stress test and [peak memory study](horizon_memory.md)
  have AMD results only. ARM64 Linux and Apple Silicon are unverified.
* The final default suite emits one warning in
  [D91](../../tests/test_linked_deque.mojo) about the unused loop
  index in the churn test. The loop executes 2,048 operations.

## Reading the records

The tab-separated file gives the implementation commit, task suffix,
build digest and individual verification state for each ID. Prefix
the suffix with `test-` or `example-` to run a task. A dash in a
wave column means that the fourth assignment carries the group's
result. Each panel row reports counts per host and per engine,
using the latest validated input lifetime. A native panel has no
Boost timing. A Boost panel covers only the operations specified
in its section. Follow the [comparison
protocol](horizon.md#external-replay) for flags and the
[offline procedure](audit.md#native-verification) for clean builds.

The digest covers the exact tracked build inputs for each revision.
From a clean export, reproduce it with

```sh
find src tests examples benchmarks pixi.toml pixi.lock -type f \
  | LC_ALL=C sort | xargs sha256sum | sha256sum
```

The records are historical. The follow-ups `5a8caf3` (compact
snapshots), `b2a0b01` (optional gap relabeling), `d9ac57c`
(test warnings) and `4be1542` (rope owner checks) had separate
component checks on both hosts. Later waves include those changes.

## Integration and resumption

Keep the Horizon task groups in `pixi.toml` when combining task lists.
Both the default test and example tasks reference them. Preserve
the public exports in `src/datastructures/__init__.mojo`, the shared
module changes and the existing compiler pin. Repeat verification
on the combined tree because neither branch's results cover it.

The branch ledger is `profiling/blue1/horizon.md`. Resume with the
first pending verification in the build records. A receiver with
only the tracked files can export the recorded commit, run the
offline commands and check the digest before comparing outputs.
Use the shared Intel lock for the entire build, test or timing run.
The external adapters, raw logs and machine paths stay local.

## Wave checkpoints

| Wave | IDs | Tasks | Runners | Cases | Intel |
|---:|---|---:|---:|---:|---|
| [1](horizon.md#wave-1-verification) | D01–D04 | 99 | 96 | 460 | Passed |
| [2](horizon.md#wave-2-verification) | D05–D08 | 103 | 100 | 473 | Passed |
| [3](horizon.md#wave-3-verification) | D09–D12 | 107 | 104 | 486 | Passed |
| [4](horizon.md#wave-4-verification) | D13–D16 | 111 | 108 | 498 | Passed |
| [5](horizon.md#wave-5-verification) | D17–D20 | 115 | 112 | 511 | Passed |
| [6](horizon.md#wave-6-verification) | D21–D24 | 119 | 116 | 523 | Passed |
| [7](horizon.md#wave-7-verification) | D25–D28 | 123 | 120 | 538 | Passed |
| [8](horizon.md#wave-8-verification) | D29–D32 | 127 | 124 | 552 | Passed |
| [9](horizon.md#wave-9-verification) | D33–D36 | 131 | 128 | 564 | Passed |
| [10](horizon.md#wave-10-verification) | D37–D40 | 135 | 132 | 579 | Passed |
| [11](horizon.md#wave-11-verification) | D41–D44 | 139 | 136 | 596 | Passed |
| [12](horizon.md#wave-12-verification) | D45–D48 | 143 | 140 | 614 | Passed |
| [13](horizon.md#wave-13-verification) | D49–D52 | 147 | 144 | 631 | Passed |
| [14](horizon.md#wave-14-verification) | D53–D56 | 151 | 148 | 645 | Passed |
| [15](horizon.md#wave-15-verification) | D57–D60 | 155 | 152 | 658 | Passed |
| [16](horizon.md#wave-16-verification) | D61–D64 | 159 | 156 | 679 | Passed |
| [17](horizon.md#wave-17-verification) | D65–D68 | 163 | 160 | 698 | Passed |
| [18](horizon.md#wave-18-verification) | D69–D72 | 167 | 164 | 715 | Passed |
| [19](horizon.md#wave-19-verification) | D73–D76 | 171 | 168 | 736 | Passed |
| [20](horizon.md#wave-20-verification) | D77–D80 | 175 | 172 | 758 | Pending |
| [21](horizon.md#wave-21-verification) | D81–D84 | 179 | 176 | 780 | Pending |
| [22](horizon.md#wave-22-verification) | D85–D88 | 183 | 180 | 796 | Pending |
| [23](horizon.md#wave-23-verification) | D89–D92 | 187 | 184 | 813 | Pending |
| [24](horizon.md#wave-24-verification) | D93–D96 | 191 | 188 | 830 | Pending |
| [25](horizon.md#wave-25-verification) | D97–D100 | 195 | 192 | 843 | Pending |
| [26](horizon.md#wave-26-verification) | D101–D104 | 199 | 196 | 856 | Pending |
| [27](horizon.md#wave-27-verification) | D105–D108 | 203 | 200 | 869 | Pending |
| [28](horizon.md#wave-28-verification) | D109–D112 | 207 | 204 | 884 | Pending |
| [29](horizon.md#wave-29-verification) | D113–D116 | 211 | 208 | 896 | Pending |
| [30](horizon.md#wave-30-verification) | D117–D120 | 215 | 212 | 910 | Pending |
| [31](horizon.md#wave-31-verification) | D121–D124 | 219 | 216 | 927 | Pending |
| [32](horizon.md#wave-32-verification) | D125–D128 | 223 | 220 | 940 | Pending |
