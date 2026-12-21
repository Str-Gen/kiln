# Extend the dynamic R-tree with nearest-box queries

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue1. Add nearest and k-nearest point-to-box queries to
the existing RTree. Reuse Box, SpatialRecord and deletion semantics.
Show locating nearby rectangles after insertion and removal. Keep BallTree's
point-only use case intact.

- Use minimum Euclidean distance to a closed box. A contained point has
  distance zero. Define results for an empty tree, k=0, k larger than the
  population, negative k, invalid coordinates and equal distances. Return
  owned results ordered by distance then stable record ID.
- Implement best-first branch and bound. Prove that the node distance is
  a conservative lower bound. Keep equal-distance branches eligible when
  a smaller ID may win. Handle finite extremes, overflow, subnormal gaps and
  rounding explicitly. Do not square large deltas blindly or prune on a
  rounded-up bound. State the numerical contract before optimizing.
- Account for D dimensions, examined entries, frontier size and output.
  Bound heap operations and memory in the fully overlapping worst case.
  Avoid claiming logarithmic worst-case query time. Count visited entries
  on clustered, uniform and overlapping workloads.
- Build a native oracle by enumerating live records, computing distance
  independently and using stdlib sort on distance and ID. Check Boost.Geometry
  rtree nearest queries on well-conditioned fixtures. Compare the cutoff
  distance and eligibility when Boost breaks ties differently. Validate
  exact Kiln tie order against the native oracle.
- Stress degenerate boxes, identical boxes, splits, reinsertion, removal,
  clear and random update/query traces. Preserve all intersection tests.
  Evaluate SIMD across dimensions only with conservative pruning intact.
