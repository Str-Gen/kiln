# Scheduling and planning

[Implementation](../src/datastructures/planning.mojo) ·
[native tests](../tests/test_planning.mojo) ·
[example](../examples/planning.mojo) ·
[driver](../benchmarks/planning.mojo)

Run `pixi run test-planning` and `pixi run example-planning`.
Inputs are read-only borrowed spans. Returned plans own zero-based
indices into the original order, valid as coordinates for that
snapshot. A copy duplicates the lists in linear time and space.
Moving a plan takes constant time. Failure exposes no partial
result. All times, rewards, dimensions and costs use signed Int.
The pinned stdlib supplies sorting, lists and heaps, with no
corresponding complete planner identified.

Use [the CPU 3 protocol](horizon.md#verification-method).
Report median ns per call (MAD) over seven batches following two
warmups. Alternate two fixtures made before timing. Include sorting,
allocation, reconstruction and result destruction in planner times.
Consume the optimum and keep the result through a compiler barrier.
Separately measure witness checks. Validate optimality outside timing.

## C69 · Weighted interval scheduling

Pass `WeightedJob(start,finish,reward)` values to
`weighted_schedule`. Check start≤finish in input order before
planning, reporting `invalid_interval(i)`. A job may follow
another if the first finishes no later than the second starts.
Instantaneous jobs can chain at the same time and can sit at
either endpoint of a longer job. An instant strictly inside a
longer job cannot be scheduled before or after it. Zero and
negative rewards need never be selected. An empty schedule
has reward zero and is returned for empty input.

Use the weighted activity-selection recurrence from CLRS,
fourth edition, §15.1. Stable-sort the original positions by
(finish,start). At equal finish this places nonempty jobs before
instants and preserves input order among identical intervals.
Every compatible set can run in this order. A solution on the
first i+1 jobs either skips job i or appends it to a solution
on the prefix ending at or before its start. Binary search for
that prefix length p among the first i finishes. Take the better
of the two rewards, preferring to skip on equality. Save p only
on selection. Walking backwards through the decisions decreases
the remaining prefix strictly. Reverse the chosen IDs once.

A best prefix is nonnegative, so signed addition cannot underflow.
If reward > Int.max−best[p], that feasible schedule proves the
optimum overflows. Return `cost_overflow()` before adding.
The pinned stable merge sort and n bound queries require
O(1+n log(n+1)) worst-case work. Order, prefix scores, links
and sort scratch take O(n) indices, plus one index per selected job.

Tests enumerate all subsets of 768 deterministic inputs of sizes
0…11 from seed 20261222. Pairwise conflicts supply a model independent
of sorting and predecessor search. Check selected IDs, exact sums,
input order, ties and integer limits. [Boost.Range](references.md#c69--predecessor-search)
checks the search step only. On the timed random fixtures use a
separate calendar DP over ticks 0…262. At each tick take the best
positive-duration completion or prior reward, then append all
profitable instant jobs at that tick. For the other families sum
positive rewards or take the best single job. Timed checks reject
repeated IDs, incompatible neighbors and incorrect totals.

AMD agreed with all 139,848 job IDs and predecessor boundaries.
The 16 groups below and in the driver compare the cost of making
a plan and the cost of validating a supplied witness for feasibility
and score. Only the independent reference checks optimality.

| Fixture | AMD plan | AMD check |
|---|---:|---:|
| Random, 7 | 175 (30) | 19.9 (0.0073) |
| Random, 16,385 | 2.13e+06 (1.5e+05) | 7.06e+03 (66) |
| Touching, 16,385 | 1.14e+06 (8.3e+04) | 1.37e+04 (16) |
| Conflicting, 16,385 | 1.07e+06 (6.2e+04) | 3.66e+03 (10) |
| Instant, 16,385 | 1.54e+06 (4.2e+03) | 1.56e+04 (30) |
