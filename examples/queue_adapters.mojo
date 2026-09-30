from datastructures import PriorityQueue, BoundedQueue


def smaller(left: Int, right: Int) -> Bool:
    return left < right


def main() raises:
    # A custom ordering over the stdlib BinaryHeap engine.
    var pending = PriorityQueue[Int, smaller]()
    for deadline in [30, 10, 20]:
        pending.push(deadline)
    print("Next deadline:", pending.pop())

    # Fixed storage, FIFO order, explicit failure instead of eviction.
    var messages = BoundedQueue[String](2)
    messages.push("first")
    messages.push("second")
    print("Full:", messages.is_full())
    print(messages.pop())
    messages.push("third")
    while len(messages):
        print(messages.pop())
