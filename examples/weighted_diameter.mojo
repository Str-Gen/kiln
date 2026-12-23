from datastructures import weighted_diameter


def main() raises:
    var path = (
        weighted_diameter([-1, 0, 1, 1, 0], [0, -30, 6, 7, 8]).value().copy()
    )
    print(path.first, path.second, Int(path.weight))
