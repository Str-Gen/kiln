"""Apply a stable UTF-8 byte order to two columns."""
from datastructures import byte_string_order, Permutation


def main() raises:
    var names: List[String] = ["tag", "", "tag\x00", "ta", "tag"]
    var ids: List[Int] = [42, 18, 5, 10, 7]
    var order = byte_string_order[16](names)
    var plan = Permutation(order)
    plan.apply(Span(names))
    plan.apply(Span(ids))
    print(names)
    print(ids)
