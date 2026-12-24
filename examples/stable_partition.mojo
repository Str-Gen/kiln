"""Preserve arrival order on each side of a threshold."""
from datastructures import LanePredicate, stable_partition


@fieldwise_init
struct Before(LanePredicate):
    comptime dtype = DType.int32
    var limit: Int32

    def matches[width: Int](self, x: SIMD[.int32, width]) -> SIMD[.bool, width]:
        return x.lt(self.limit)


def main():
    var ranks: List[Int32] = [9, 3, 5, 1, 5, 2, 8]
    var cut = stable_partition[4](ranks, Before(5))
    print(cut, ranks)
    var words: List[String] = ["slow", "go", "end", "up"]
    print(stable_partition(words, lambda s: s.byte_length() == 2))
    print(words)
