"""Time path writing and extraction, reverse erasure and selected joins."""
from std.benchmark import keep
from datastructures import (
    write_quoted_path,
    read_quoted_path,
    erase_nth,
    join_bytes_if,
)
from value_timing import header, measure


def _case[w: Int](n: Int) raises:
    var x = String(capacity_bytes=n)
    for i in range(n):
        if i % 103 == 0:
            x += "\\"
        elif i % 53 == 0:
            x += '"'
        else:
            x += "a"
    var q = String()
    write_quoted_path[w](q, x)
    var fields = List[List[UInt8]]()
    for i in range(0, n, 5):
        var f = List[UInt8]()
        f.extend(x.as_bytes()[i : min(n, i + i % 6)])
        fields.append(f^)

    def quote() raises {x} -> UInt64:
        var v = String()
        write_quoted_path[w](v, x)
        keep(v)
        return UInt64(v.byte_length())

    def extract() raises {q} -> UInt64:
        var v = read_quoted_path(q)
        keep(v)
        return UInt64(v.text.byte_length())

    def erase() raises {x, n} -> UInt64:
        var v = erase_nth[w](
            x.as_bytes(), StringSpan("a\\a").as_bytes(), -1 - n // 211
        )
        keep(v)
        return UInt64(len(v))

    def combine() raises {fields} -> UInt64:
        var v = join_bytes_if(
            fields,
            StringSpan("::").as_bytes(),
            lambda (x: List[UInt8]) -> Bool: len(x) % 3 != 1,
        )
        keep(v)
        return UInt64(len(v))

    for j in range(-2, 7):
        measure(0, n, w, j, quote)
        measure(2, n, w, j, erase)
        comptime if w == 1:
            measure(1, n, w, j, extract)
            measure(3, n, w, j, combine)


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        comptime for w in [1, 8, 16, 32, 64]:
            _case[w](n)
