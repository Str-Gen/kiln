"""Sample a tree and replay the exact choices from borrowed words."""

from datastructures import SplitMix64, UndirectedEdge, random_spanning_tree

comptime E = UndirectedEdge


def main() raises:
    var triangle: List[E] = [E(0, 1), E(1, 2), E(2, 0)]
    var source = SplitMix64(42)
    var tree = random_spanning_tree(3, triangle, 0, source, max_words=64)
    print(tree.parent, tree.parent_edge, tree.words_used)

    var replay = SplitMix64(42)
    var words = List[UInt64](length=tree.words_used, fill=0)
    replay.fill(Span(words))
    var same = random_spanning_tree(3, triangle, 0, Span(words))
    print(same.parent_edge == tree.parent_edge)
