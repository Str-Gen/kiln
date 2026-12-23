"""Walk a connected sphere embedding. See docs/blue1/planar_faces.md."""

from .planarity import _face_successors
from .undirected_components import UndirectedEdge


def planar_faces(
    n: Int, edges: List[UndirectedEdge], rotation: List[List[Int]]
) raises -> List[List[Int]]:
    """Own dart walks in least-dart order. Borrow graph and rotation.

    Dart 2i leaves the supplied u endpoint and 2i+1 leaves v. Follow
    the successor of the twin at each arrival. Reject empty, invalid,
    disconnected or positive-genus embeddings. A singleton with no
    edges has one empty walk. O(1+V+E) time and storage.
    """
    var checked = _face_successors(n, edges, rotation)
    if checked[0] != 1:
        raise Error("expected a connected planar embedding")
    if not len(edges):
        return [[]]
    # The validated permutation can double as the visited array.
    var faces = List[List[Int]](capacity=len(edges) + 2 - n)
    for start in range(2 * len(edges)):
        if checked[1][start] < 0:
            continue
        var face = List[Int]()
        var d = start
        while checked[1][d] >= 0:
            face.append(d)
            var following = checked[1][d]
            checked[1][d] = -1
            d = following
        faces.append(face^)
    return faces^
