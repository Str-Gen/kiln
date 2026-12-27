from datastructures import StreamCounter


def main() raises:
    var c = StreamCounter()
    c.feed(StringSpan("abc\r").as_bytes())
    c.feed(StringSpan("\nx\n").as_bytes())
    var counts = c.finish()
    print(counts.characters, counts.lines, counts.crlf, counts.mixed())
