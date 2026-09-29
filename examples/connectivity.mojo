from datastructures import DisjointSet


def main() raises:
    var components = DisjointSet(5)
    _ = components.merge(0, 1)
    _ = components.merge(1, 4)
    print("0 and 4 connected:", components.same(0, 4))
    print("component size:", components.size(0))
    print("remaining components:", components.component_count())
