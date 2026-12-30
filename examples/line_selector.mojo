"""Skip comments and inspect the number of input records."""
from datastructures import LinePredicate, LineSelector, LineView


@fieldwise_init
struct DataLines(LinePredicate):
    var seen: Int

    def accept(mut self, line: LineView[_]) -> Bool:
        self.seen += 1
        return len(line.data) > 0 and line.data[0] != 35


def main() raises:
    var lines = LineSelector(DataLines(0))
    var text = StringSpan("# input\na\n\nb")
    var at = 0
    while not lines.closed():
        if at < len(text.as_bytes()):
            at += lines.feed(text.as_bytes()[at:])
        else:
            lines.finish()
        if lines.ready():
            var line = lines.current()
            print(line.start, String(from_utf8=line.data))
            lines.advance()
    print(lines^.take_predicate().seen, "lines examined")
