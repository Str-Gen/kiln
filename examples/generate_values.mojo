from datastructures import SequenceBuilder


def main() raises:
    var i = 0

    def square() {mut i} -> Int:
        i += 1
        return i * i

    var b = SequenceBuilder[Int](5)
    b.generate(5, square)
    print(b^.finish())
