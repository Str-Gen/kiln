"""Drop comment lines and give the last record a newline."""
from std.collections import MutSpan
from datastructures import (
    LinePredicate,
    LineView,
    LineFilter,
    CopyLine,
    LineBreakPolicy,
)


@fieldwise_init
struct KeepData(LinePredicate):
    def accept(mut self, line: LineView[_]) -> Bool:
        return not len(line.data) or line.data[0] != 35


def main() raises:
    var stream = LineFilter[KeepData, CopyLine, LineBreakPolicy.terminate, 16](
        KeepData(), CopyLine()
    )
    var buffer = List[UInt8](length=3, fill=0)
    var result = List[UInt8]()
    for chunk in ["# header\nap", "ple\n# skip\npear"]:
        var data = chunk.as_bytes()
        var at = 0
        while at < len(data):
            var step = stream.feed(data[at:], MutSpan(buffer))
            result.extend(buffer[: step.written])
            at += step.read
    while not stream.closed():
        var n = stream.finish(MutSpan(buffer))
        result.extend(buffer[:n])
    print(String(from_utf8=result), end="")
