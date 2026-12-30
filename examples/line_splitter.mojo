"""Resume a chunk at the first unread byte."""
from datastructures import LineSplitter


def main() raises:
    var lines = LineSplitter[16]()
    for chunk in ["red\ngre", "en\nblue"]:
        var bytes = chunk.as_bytes()
        var i = 0
        while i < len(bytes):
            i += lines.feed(bytes[i:])
            if lines.ready():
                var line = lines.current()
                print(line.start, String(from_utf8=line.data))
                lines.advance()
    lines.finish()
    if lines.ready():
        var last = lines.current()
        print(last.start, String(from_utf8=last.data))
        lines.advance()
