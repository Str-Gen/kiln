from datastructures import AlignedBuffer


def main() raises:
    def square(i: Int) -> Int:
        return i * i

    var buffer = AlignedBuffer[Int, 64](7, init_with=square)
    var row = buffer.span()
    row[1] += row[6]
    print(row[1], len(buffer))
