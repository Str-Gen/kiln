from std.collections import MutSpan
from datastructures import NewlineFilter, LineEnding


def main() raises:
    var f = NewlineFilter(LineEnding.lf)
    var output = List[UInt8](length=8, fill=0)
    var a = f.feed(StringSpan("A\r").as_bytes(), MutSpan(output))
    var b = f.feed(StringSpan("\nB\r").as_bytes(), MutSpan(output)[a.written :])
    var used = a.written + b.written
    used += f.finish(MutSpan(output)[used:])
    print(used, output[:used])
