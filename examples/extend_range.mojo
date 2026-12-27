from datastructures import SequenceBuilder


def main() raises:
    var data = iter(range(2, 13, 2))
    var b = SequenceBuilder[Int](3)
    print(b.extend(data))
    print(b^.finish(), next(data))
