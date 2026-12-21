# Add point-to-point A* shortest paths

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue1. Implement A* for a single source and goal on
nonnegative weighted graphs. Reuse Kiln's WeightedEdge validation and
indexed priority queue where appropriate. Demonstrate a grid search with
a captured Manhattan heuristic and reconstruct the path.

- Return an explicit unreachable outcome or an owned distance and path.
  Preserve edge identity for parallel edges. Require a consistent,
  nonnegative heuristic in cost units with h(goal)=0. Explain why popping
  the goal is sufficient under this contract. Document how invalid inputs
  are handled. Include zero heuristic as a simple default.
- Keep g and g+h overflow-safe. Follow Kiln's checked Int64 conventions,
  distinguishing a representable optimal route from overflowing detours.
  Test a reachable goal whose optimal cost exceeds the public type.
  Avoid cycles in predecessor chains on zero-weight ties.
- With indexed binary heap and consistency target O((V+E) log(V+1))
  worst-case time on valid nonempty graphs and O(V) search state beyond
  adjacency storage. Account separately for graph preparation, heuristic
  evaluations and path materialization. Count settled vertices and relaxations.
- Inspect stdlib BinaryHeap for equivalent priority behavior. Use a simple
  List-based exhaustive path model on tiny graphs, Kiln Dijkstra on larger
  graphs and Boost.Graph astar_search for matched inputs. Compare optimal
  cost and path validity, allowing different optimal paths. Keep the model
  independent of Kiln's relaxation code.
- Include start equal to goal, unreachable goals, parallel arcs, self-loops,
  equal priorities and generated consistent heuristics. Measure zero versus
  informative heuristics on the same graphs. Keep search serial and avoid
  claiming universal speedups from pruning.
