from datastructures import RadixHeap


def main() raises:
    var h = RadixHeap[String]()
    h.push(32, "B")
    h.push(7, "A")
    var first = h.pop()
    print(first.priority, first.value)
    h.push(7, "same distance")
    print(h.pop().value, h.pop().value)
