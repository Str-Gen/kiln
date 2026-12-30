"""Switch heap algorithms without changing the owning priority queue API."""
from datastructures import (
    PriorityHeap,
    DAryHeap,
    BinomialHeap,
    FibonacciHeap,
    PairingHeap,
    SkewHeap,
)


def drain[H: PriorityHeap](mut queue: H, mut donor: H) raises:
    queue.merge(donor)
    queue.validate()
    while len(queue) > 0:
        _ = queue.pop()


def main() raises:
    var heap = DAryHeap[Int, 4]([8, 3, 5])
    heap.push(1)
    print("4-ary minimum:", heap.pop())
    var jobs = PairingHeap[String]()
    var incoming = PairingHeap[String]()
    jobs.push("write report")
    incoming.push("review results")
    jobs.merge(incoming)
    print("next job:", jobs.peek())
    print("donor size after merge:", len(incoming))
    drain(jobs, incoming)
    var binomial = BinomialHeap[Int]()
    var fibonacci = FibonacciHeap[Int]()
    var skew = SkewHeap[Int]()
    binomial.push(3)
    fibonacci.push(2)
    skew.push(1)
    print("other minima:", binomial.pop(), fibonacci.pop(), skew.pop())

    # Textbook names, with a handle that outlives the union.
    var tonight = FibonacciHeap[Int]()
    var tomorrow = FibonacciHeap[Int]()
    _ = tonight.insert(20)
    var job = tomorrow.insert(48)
    tonight.union(tomorrow)
    tonight.decrease_key(job, 6)
    print("expedited:", tonight.extract_min())
