# F165–F168 · Weighted communities

[API](../community.md) · [Comparison](../references.md#boostgraph-community-detection) · [Driver](../../benchmarks/community.mojo)

## Incremental score

Let T be twice the total edge weight. Use T² as the denominator.
Let a vertex of strength k leave a group of strength A and enter
one of strength B. Let u and v denote its non-loop links to
those groups. The internal edge weight changes by v−u. Replacing
A²+B² with (A−k)²+(B+k)² gives the exact numerator change

    Δ = 2 [ T(v−u) + k(A−k−B) ].

Loops follow the vertex and remain internal. Strengths include
both incidences of every loop. We have T < 2⁶³, |v−u| ≤ T/2
and |A−k−B| ≤ T−k. Hence |Δ| ≤ 3T²/2 fits in signed 128 bits.
Each full numerator lies between −T² and T². Comparisons before
conversion retain gains below a binary64 unit in the last place.
A move updates only two strengths, the label and the numerator.

An optimizer sweep accumulates all neighboring group weights for
one vertex at a time. Only positive edges reach this loop, so
the first nonzero addition identifies each touched group exactly
once. Clearing the touched entries costs at most the incident
edge count. Each accepted move raises the integer objective.
Global sweep and level budgets give explicit work limits.

Contracting a group preserves its total strength and stores its
internal mass on a loop. The score therefore agrees with that
of any lifted assignment. Numbering groups by first appearance
preserves the original ordering through repeated contractions.
Bucket each edge by the smaller resulting endpoint. For a fixed
bucket, an output index older than the current start belongs
to another bucket. This removes per-pair hashing and avoids
resetting the table for each bucket. The optimizer reuses its
computed mapping for contraction and expansion.

## Checks

A native ordered-pair model covers 544 weighted multigraphs.
Every move from 243 assignments on a five-vertex graph agrees
with a full score before and after the change. An independent
first-sweep oracle rescores each candidate on all 1,024 simple
graphs of order five. Further tests include edge-order reversal,
a multilevel path, projective consistency through two contractions,
zero mass, a sub-ulp gain and both budget exits. Address and
leak checks passed. Four negative builds reject a stale label
borrow and mutations of edge, label and mapping views.

Across 2,048 Boost.Graph inputs require absolute differences at
most 2 × 10⁻¹². All 133,120 score and move fields differed by
at most 1.67 × 10⁻¹⁶. All 184,267 contraction counts, mapping
entries and aggregate weight entries matched exactly. Independent
rescoring agreed with both optimizers to within 1.12 × 10⁻¹⁶.
There were 1,688 identical assignments and 1,689 equal scores.
Boost scored higher on 180 graphs and Kiln on 179. Visitation
order and tie policy affect the local optimum.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) on 8,
64, 256, 1,024 and 4,096 vertices. Build disjoint cliques of
eight with two parallel edges of weights two and three on every
pair. Start with consecutive groups of four for scoring, moves
and contraction. Test each vertex against the other half without
committing. Compare with the difference of the two Boost gains
after removal. Cluster from singletons with a persistent
`std::mt19937` seeded with 2026 per size. Exclude input generation
and graph construction. Include allocation of each result.
All 1,260 checksums matched at the driver's resolution.

Median ± median absolute deviation in ns at 4,096 vertices follows.
The initial build used a dictionary for endpoint pairs and
recomputed the renumbering inside the optimizer.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Full score | 11,850 ± 45 | 11,920 ± 62 | 568,883 ± 1,280 |
| Trial moves | 32,424 ± 140 | 34,162 ± 316 | 36,716 ± 273 |
| Contract | 158,822 ± 228 | 66,788 ± 591 | 410,970 ± 2,702 |
| Cluster | 331,978 ± 7,218 | 242,025 ± 6,500 | 991,726 ± 1,527 |

The dense ID contract, compact incidence lists and aggregation
layout differ from Boost's generic graph and maps. Clustering
work also depends on the number of sweeps. These measurements
apply to the specified workload.

## Integration

Eight focused tasks took 4.6 seconds and eight package clients
took 4.5 seconds. Formatting preserved 1,522 files and the
package measured 5,532,273 bytes. With the same lock all 926
tasks passed in 344.9 seconds on seven workers. The 464 runners
covered 2,130 cases and three standalone checks beside 462
examples. Generic x86-64 ran all 15 focused cases. The eight
clients and driver compiled for generic Linux AArch64. Intel
and Arm execution are pending.
Documentation checks followed 716 relative links.
