from datastructures import SequenceBuilder


def main() raises:
    var b = SequenceBuilder[Int](3)
    b.repeat(2, 5)
    b.repeat(1, 8)
    var a = b^.finish_array[3]()
    print(a[0], a[1], a[2])
