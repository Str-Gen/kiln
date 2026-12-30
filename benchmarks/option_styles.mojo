"""Time command-line spellings and a composed typed callback."""

from std.benchmark import keep
from datastructures import (
    IntegerField,
    OptionKind,
    OptionSchema,
    OptionSource,
    OptionStyle,
    on_option,
)
from value_timing import header, measure


def _case[mode: Int, width: Int](s: OptionSchema, n: Int) raises:
    comptime style = (
        OptionStyle.guess if mode
        == 1 else (OptionStyle.slash if mode == 2 else OptionStyle.exact)
    )
    var args = List[String]()
    for i in range(n):
        var prefix = String(
            "--lev=" if mode == 1 else ("/L" if mode == 2 else "--levels=")
        )
        args.append(prefix + String((i * 17 + 3) % 1009))

    def run() raises {s, args} -> UInt64:
        var parsed = s.command_line[style](args)
        var total = UInt64(len(parsed))
        comptime if mode == 3:
            var inputs = List[OptionSource]()
            inputs.append(parsed^)
            var values = s.resolve(inputs)

            def consume(items: List[Int32], defaulted: Bool) {mut total}:
                for x in items:
                    total = total * 257 + UInt64(x)

            _ = values.notify(
                on_option("levels", IntegerField[.int32, width](), consume)
            )
        else:
            for i in range(len(parsed)):
                total = total * 257 + UInt64(parsed[i].value.byte_length())
            keep(parsed)
        return total

    var reps = max(2, 1024 // n)
    for sample in range(-2, 7):
        measure(mode, n, width, sample, run, repetitions=reps)


def main() raises:
    header()
    var s = OptionSchema()
    s.add("levels", "L", kind=OptionKind.composing)
    s.add("other", "o")
    for n in [1, 17, 257, 2049]:
        comptime for mode in range(3):
            _case[mode, 1](s, n)
        comptime for w in [1, 16, 32]:
            _case[3, w](s, n)
