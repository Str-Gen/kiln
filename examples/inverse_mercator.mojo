"""Convert map displacements to geographic points."""

from datastructures import Mercator, ProjectedPoint


def main() raises:
    var grid: List[ProjectedPoint] = [
        ProjectedPoint(0, 0),
        ProjectedPoint(0.1, 1),
    ]
    var positions = Mercator(-75).inverse_many(grid)
    for p in positions:
        print(p.longitude(), p.latitude())
