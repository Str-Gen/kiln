from std.collections import MutSpan
from datastructures import PermutationView


def main() raises:
    var samples: List[Int] = [8, 3, 7, 9]
    var indices: List[Int] = [2, 0, 2]
    var view = PermutationView(MutSpan(samples), indices^)
    view[0] += 1
    print(view[2])
    for value in view:
        print(value)
