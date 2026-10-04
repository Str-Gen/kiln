from datastructures import (
    BinaryLiftingLCA,
    HeavyLightDecomposition,
    HeavyLightTree,
    IntSum,
    FenwickTree,
)


def main() raises:
    # 0 -> {1,2}; 1 -> {3,4}; 5 is an isolated second root.
    var parents: List[Int] = [-1, 0, 0, 1, 1, -1]
    var values: List[Int] = [10, 20, 30, 40, 50, 60]
    var lca = BinaryLiftingLCA(parents)
    var tree = HeavyLightTree[IntSum](parents, values)
    print("LCA(3,2):", lca.lca(3, 2).value())
    print("Path 3 -> 2 sum:", tree.query_path(3, 2))
    tree.set(1, 25)
    print("Subtree of 1 after assignment:", tree.query_subtree(1))

    # The same decomposition supplies indices to the existing Fenwick tree.
    var hld = HeavyLightDecomposition(parents)
    var ordered = List[Int64](length=len(values), fill=0)
    for v in range(len(values)):
        ordered[hld.position(v)] = Int64(values[v])
    var fenwick = FenwickTree(ordered)
    var start, end = hld.subtree_range(1)
    print("Original subtree of 1 via Fenwick:", fenwick.range_sum(start, end))
    var path_sum = Int64(0)
    var ranges = hld.path_ranges(3, 2)
    for part in ranges:
        path_sum += fenwick.range_sum(part.start, part.end)
    print("Original path 3 -> 2 via Fenwick:", path_sum)
