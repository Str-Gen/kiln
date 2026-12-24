"""Check independent flags or consume a stream only until a decision."""
from datastructures import LanePredicate, all_of, any_of, none_of, one_of


@fieldwise_init
struct Unread(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return (x & 1).ne(0)


def main():
    var flags: List[UInt8] = [2, 0, 4, 8, 3, 0, 2, 8, 0]
    print(one_of[8](flags, Unread()), none_of[8](flags[:4], Unread()))
    var ids: List[Int] = [0, 1, 0, 7]
    var source = iter(range(8))
    print(any_of(source, lambda i: i == 2))
    print(all_of(source, lambda i: i >= 3))
    print(none_of(ids, lambda i: i < 0))
