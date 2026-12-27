from std.collections import MutSpan
from datastructures import ByteSource, ByteSink, tee_bytes


def main() raises:
    var input = ByteSource(StringSpan("both").as_bytes())
    var a = List[UInt8](length=4, fill=0)
    var b = List[UInt8](length=4, fill=0)
    var one = ByteSink(MutSpan(a))
    var two = ByteSink(MutSpan(b))
    var progress = tee_bytes(input, one, two, block=3)
    print(progress.written, a == b)
