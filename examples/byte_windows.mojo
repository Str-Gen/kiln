from std.collections import MutSpan
from datastructures import ByteSource, ByteSink, SeekOrigin


def main() raises:
    var input = ByteSource(StringSpan("header:value").as_bytes())
    input.seek(-5, SeekOrigin.end)
    var scratch = List[UInt8](length=3, fill=0)
    print(input.read(MutSpan(scratch)), scratch)
    var bytes = List[UInt8](length=2, fill=0)
    var output = ByteSink(MutSpan(bytes))
    print(output.write(scratch), output.remaining())
    print(bytes)
