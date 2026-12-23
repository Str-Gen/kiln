from datastructures import NiederreiterSequence


def main() raises:
    var e = NiederreiterSequence[3, 16]()
    for _ in range(4):
        var p = e.next_point()
        print(p[0], p[1], p[2])
