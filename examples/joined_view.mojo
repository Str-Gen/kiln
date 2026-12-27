from std.collections import MutSpan
from datastructures import JoinedView


def main() raises:
    var a: List[Int] = [2, 3]
    var b: List[Int] = [5, 7, 11]
    var both = JoinedView(MutSpan(a), MutSpan(b))
    both[2] += 1
    print(len(both), b[0])
