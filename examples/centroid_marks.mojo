from datastructures import CentroidMarks


def main() raises:
    var marked = CentroidMarks([-1, 0, 1, 1, 0, -1])
    print(Bool(marked.nearest(2)))
    _ = marked.toggle(4)
    _ = marked.toggle(3)
    var answer = marked.nearest(0)
    print(answer.value().vertex, answer.value().distance)
    print(Bool(marked.nearest(5)))
