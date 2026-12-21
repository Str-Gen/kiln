# Build a regular-axis histogram

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue1. Deliver a one-dimensional regular histogram with
integer counts, explicit underflow and overflow and a bulk fill operation.
Show counting values and turning bin counts into grouped offsets with
exclusive_scan. Keep conversion between counter and offset types checked.

- Design a small constructor for bin count and bounds. Provide familiar
  fill, indexing, reset and merge operations. Define [low, high), treatment
  of exact edges, NaN and infinities, finite range validation, count overflow,
  incompatible axes and whether bulk failure can leave partial changes.
  Reject unrepresentable layouts. Avoid exposing negative sentinel indexing
  that conflicts with Mojo conventions.
- Target O(B) storage, initialization, reset and merge for B bins, O(1)
  classification and update, O(n) batch fill. Explain rounding near edges.
  Keep the axis policy reusable without building a multidimensional framework.
- In native tests use std.collections.Counter on independently classified
  integer labels. Use an explicit slow edge walk on exact dyadic grids.
  Counter checks frequencies only. Compare the axis itself against
  Boost.Histogram regular axes with matching flow bins and storage. Probe
  exact edges, neighboring representable floats, degenerate ranges, empty
  batches, hot bins, alternating extremes and partitioned merges.
- Vectorize classification or merging. Repeated destination bins within
  one SIMD block must retain every increment. Test all lanes in one bin.
  Only consider opt-in parallel batches with bounded worker-local bins,
  explicit O(workers × B) memory and a measured merge cost.
