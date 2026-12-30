"""INFO parse and write costs on duplicate siblings and escaped text."""
from std.benchmark import keep
from datastructures import read_property_info, write_property_info
from value_timing import header, measure


def _document(n: Int, profile: Int) -> String:
    var word = String()
    if profile == 2:
        word.write('"')
    for j in range(257):
        if profile == 1 and j % 101 == 3:
            word.write("\\n")
        elif profile == 2 and j % 5 == 1:
            word.write('\\"')
        else:
            word.write("x")
    if profile == 2:
        word.write('"')
    var result = String("group header\n{\n")
    for i in range(n):
        result.write("    k", i % 37, " ")
        if profile:
            result.write(word)
        else:
            result.write(i)
        result.write("\n")
    result.write("}\n")
    return result^


def _consume(text: String) -> UInt64:
    keep(text)
    var data = text.as_bytes()
    var total = UInt64(len(data))
    for k in range(1, 8):
        total += UInt64(data[len(data) * k // 8]) * UInt64(17 * k + 1)
    return total


def _run[width: Int](n: Int, profile: Int, doc: String) raises:
    var tree = read_property_info[width](doc, max_bytes=doc.byte_length())
    if write_property_info[width](tree) != doc:
        raise Error("INFO round trip failed")

    def read() raises {doc} -> UInt64:
        var seen = read_property_info[width](doc, max_bytes=doc.byte_length())
        keep(seen)
        var group = seen.child(seen.root(), 0)
        var size = seen.child_count(group)
        var last = seen.value(seen.child(group, size - 1))
        return UInt64(size * 257) + _consume(last)

    def write() raises {tree} -> UInt64:
        return _consume(write_property_info[width](tree))

    var reps = max(1, 256 // n)
    for sample in range(-2, 7):
        measure(2 * profile, n, width, sample, read, repetitions=reps)
        measure(2 * profile + 1, n, width, sample, write, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099]:
        for profile in range(3):
            var doc = _document(n, profile)
            comptime for width in [1, 16, 32, 64]:
                _run[width](n, profile, doc)
