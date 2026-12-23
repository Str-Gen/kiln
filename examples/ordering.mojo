"""Order signed integer keys and reuse auxiliary storage."""

from datastructures import (
    merge_sorted_streams,
    select_rank_indices,
    count_inversions,
    SignedRadixScratch,
)


def main() raises:
    var scratch = SignedRadixScratch()
    scratch.reserve(32)
    var values: List[Int] = [3, Int.min, -2, 3, 7, Int.max]
    scratch.sort(Span(values))
    print(values)
    print(scratch.capacity())

    var data: List[Int] = [3, 1, 1, 2]
    var inversions = count_inversions(data)
    print(inversions.count, inversions.order)

    var ranks: List[Int] = [3, 0, 1, 0]
    print(select_rank_indices(data, ranks))  # [0, 1, 2, 1]

    var streams: List[List[Int]] = [[1, 4], [], [1, 3, 7]]
    var positions: List[Int] = [0, 0, 0]

    def emit(value: Int, source: Int, index: Int) -> Bool:
        print(value, source, index)
        return True

    _ = merge_sorted_streams(streams, Span(positions), emit)
