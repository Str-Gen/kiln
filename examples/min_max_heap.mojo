from datastructures import MinMaxHeap


def main() raises:
    var h = MinMaxHeap[Int]()
    for x in [9, 1, 7, 9, 3]:
        h.push(x)
    print(h.peek_min(), h.peek_max())
    print(h.pop_max(), h.pop_min())
