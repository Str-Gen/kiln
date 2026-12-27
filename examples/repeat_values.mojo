from datastructures import SequenceBuilder


def main() raises:
    var names: List[String] = ["Ada"]
    var b = SequenceBuilder[String](4, names^)
    b.repeat(3, "guest")
    print(b^.finish())
