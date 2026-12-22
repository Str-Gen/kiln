from datastructures import HandleHeap


def main() raises:
    var deadlines = HandleHeap[Int, 4]()
    var review = deadlines.push(15)
    _ = deadlines.push(11)
    deadlines.update(review, 7)
    print(deadlines.pop(), deadlines.contains(review))
