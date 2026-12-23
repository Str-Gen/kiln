from datastructures import SparseSet


def main() raises:
    var s = SparseSet(100)
    _ = s.add(91)
    _ = s.add(8)
    _ = s.remove(91)
    print(s.contains(8), len(s))
    s.clear()
    print(s.contains(8), len(s))
