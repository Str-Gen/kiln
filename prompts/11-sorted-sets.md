# Build linear sorted-range set algorithms

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Implement sorted union, intersection, difference
and symmetric difference on two borrowed sorted spans. Show intersecting
posting lists and reconciling duplicate event IDs. Use legal, familiar Mojo
names and a common comparator convention with binary search.

- Define equivalence by the supplied strict weak order. For run counts a and b
  emit max(a,b), min(a,b), max(a-b,0) and abs(a-b) respectively. Specify
  which source records survive a tie and in what order. Preserve inputs,
  support aliased read-only spans, and return independently owned results.
  Document sortedness as a precondition and avoid hidden input sorting.
- Share a two-cursor merge with compile-time operation selection where useful.
  Prove O(n+m+1) worst-case work and O(1) scratch beyond output for the
  scalar kernel. Report capacity as well as result length. Avoid allocating
  n+m elements for a tiny intersection. Account for copies and comparisons.
- Check unique inputs directly against Mojo Set operations after sorting
  their outputs. Use Counter or Dict frequencies for multiset cases and
  independently labeled records for tie order. Compare complete sequences
  with Boost.Range set_algorithm.hpp under the same ordering.
- Exhaust short sorted pairs. Test empty, identical, disjoint, interleaved,
  extreme size ratios, descending order, long duplicate runs and sliced
  inputs. Measure comparisons, output allocation and skew. Explore galloping
  or SIMD intersection only for a proven compatible key domain. Preserve
  duplicate runs across lane boundaries and retain the linear fallback.
