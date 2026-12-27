"""Expedite one queued job by its live handle."""

from datastructures import AddressableFibonacciHeap


def earlier(a: Int, b: Int) -> Bool:
    return a < b


def main() raises:
    var deadlines = AddressableFibonacciHeap[Int, earlier]()
    var job = deadlines.push(24)
    _ = deadlines.push(16)
    deadlines.increase(job, 8)
    print(deadlines.pop(), deadlines.contains(job))
    print(deadlines.peek())
