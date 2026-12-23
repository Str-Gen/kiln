from datastructures import CircularBuffer


def main() raises:
    var log = CircularBuffer[String](2)
    log.linearize()
    _ = log.append("discard")
    _ = log.append("read")
    _ = log.append("write")
    log.linearize()
    var first, second = log.chunks()
    print(len(second))
    for event in first:
        print(event)
