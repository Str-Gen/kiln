# Generalize binary search over sorted spans

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Turn the private search in flat_set.mojo into a
reusable ordered-search primitive. Deliver lower_bound, upper_bound and
equal_range on borrowed spans. Show finding the contiguous block of events
with one timestamp without constructing a dummy event.

- Return offsets relative to the supplied span, including len for the end.
  Equal range is half-open. An absent key gives two identical insertion
  positions. Support ordinary values, projected records and a captured
  ordering. Require a consistent strict weak ordering. Use equivalence under
  that order, including for descending input. Avoid key copies in the loop.
- State the partition invariant and prove O(log(n+1)) comparisons for
  nonempty input with O(1) scratch. Compute midpoints without overflow.
  Instrument comparator calls on doubled sizes. Keep scalar search for
  dependent probes unless a measured alternative wins.
- Preserve FlatSet and FlatMap public return types and their specializations.
  Share the internal boundary logic where practical. Run both regression
  suites and a consumer that imports through the compiled package.
- Compare membership to Mojo Span.binary_search_by using its signed
  comparator. A successful index must fall inside the returned range.
  Use an independent linear walk for both boundaries. Compare exact offsets
  with Boost.Range lower_bound, upper_bound and equal_range.
- Exhaust short nondecreasing arrays over a tiny alphabet. Test empty,
  all-equal, gaps, extreme keys, reverse order, nonzero subspan offsets and
  payloads without equality. Benchmark successful and missing probes
  separately on cache-sized and larger tables.
