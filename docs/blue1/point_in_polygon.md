# B26 · point in polygon

point_in_polygon(point, rings) reads an outer simple ring followed by disjoint strictly interior simple holes. Caller guarantees topology. Winding is free and repeated closure optional. Empty polygon is outside. Rings with fewer than three entries or coordinates outside the IntPoint hull range raise. Returns PointLocation.inside, outside or boundary including hole edges. No allocation or mutation.

Zero turn plus closed bounds detects a boundary. Half-open y intervals count a vertex once on a crossing. Signed rightward crossings give winding ±1 inside a simple ring and zero outside. Toggling for each nonzero winding removes the holes. Exact B25 turns, O(vertices+1) time and constant scratch. Short branching rings favor scalar predicates. The independent vertical ray test uses small exact integer intersections.

[Boost replay and timings](references.md#b26)
