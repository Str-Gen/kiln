from datastructures import spsc_queue


def main() raises:
    var tx, rx = spsc_queue[Int](3)
    var input = [12, 13, 14, 15]
    var output = [0, 0, 0, 0]
    var sent = tx.push_many(input)
    var received = rx.pop_many(output)
    print(sent, received, output)
