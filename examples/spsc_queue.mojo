from datastructures import spsc_queue


def main() raises:
    var tx, rx = spsc_queue[String](2)
    _ = tx.push("first")
    _ = tx.push("second")
    var retry = tx.push("third")
    print(rx.pop().value())
    if retry:
        _ = tx.push(retry.take())
    print(rx.readable())
