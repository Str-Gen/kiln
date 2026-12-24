"""Check a run of priorities before binary lookup."""
from datastructures import partition_point, partitioned_until, LanePredicate


@fieldwise_init
struct Urgent(LanePredicate):
    comptime dtype = DType.int32
    var limit: Int32

    def matches[w: Int](self, x: SIMD[.int32, w]) -> SIMD[.bool, w]:
        return x.ge(self.limit)


def main():
    var values: List[Int32] = [9, 8, 9, 3, 5, 1, 8]
    var stop = partitioned_until[4](values, Urgent(8))
    print(stop, partition_point[4](values[:stop], Urgent(8)))
    print(partition_point(values[:stop], lambda x: x >= 8))
