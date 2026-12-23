from datastructures import UndirectedEdge, planarity, planar_faces


def main() raises:
    comptime E = UndirectedEdge
    var edges: List[E] = [E(0, 1), E(1, 2), E(2, 0), E(2, 3)]
    var drawing = planarity(4, edges)
    if drawing.is_planar:
        for face in planar_faces(4, edges, drawing.rotation):
            print(face)
