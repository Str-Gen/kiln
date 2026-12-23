"""Pack a row-major grid and query a narrow strip."""
from datastructures import Box, tiled_r_tree


def main() raises:
    var boxes = List[Box[2]]()
    var ids = List[Int]()
    for row in range(8):
        for col in range(8):
            var x = Float64(col)
            var y = Float64(row)
            boxes.append(Box[2]([x, y], [x, y]))
            ids.append(row * 8 + col)
    var tree = tiled_r_tree[4](boxes, ids)
    var selected = List[Int]()
    for hit in tree.query(Box[2]([1, 4], [5, 4])):
        selected.append(hit.id)
    sort(selected)
    print(selected)
