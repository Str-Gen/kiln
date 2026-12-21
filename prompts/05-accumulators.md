# Add mergeable streaming statistics

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Implement a small running statistics type for count,
mean, population variance and sample variance, supporting single-value
update, bulk update, merge and reset. Show a solver consuming a stream
without storing its history. Choose obvious names and a useful Float64 default.

- Use a numerically stable online centered-moment recurrence and a pairwise
  merge with an explicit identity. Derive the correction for different means.
  Define results for empty and singleton streams, nonfinite values, count
  overflow, precision limits and incompatible state. Avoid silent clamping
  of material negative variance. Document any rounding bound.
- Target O(1) state, O(1) per update, query and merge, and O(n) bulk work.
  Avoid per-sample allocation. Extract an accumulator trait only when another
  actual implementation needs the same operations. Floating merge order
  affects rounding. Avoid promising exact monoid laws for floating point.
- Check for equivalent stdlib reductions. Compare matching results directly
  and use an independent two-pass Mojo List model for other moments.
  Include exactly solvable bounded integer fixtures. Compare against
  Boost.Accumulators count, mean and a documented matching variance policy.
  Keep population and sample denominators distinct. Record errors against
  the independent model even if Boost suffers cancellation.
- Test constants, empty partitions, singletons, mixed signs, large offsets
  with small spread, repeated merges, uneven partitions, widely different
  counts and permutations. Justify absolute and relative tolerances with
  near-zero cases. No blanket epsilon that hides cancellation failures.
- Try independent SIMD lane states with a deterministic merge tree for bulk
  ingestion. Compare accuracy and throughput against the ordered scalar path.
  Keep a reproducible serial mode. Any parallel batch API needs an explicit
  budget and documented reduction order.
