"""Compare independent sources, quoted arguments and formatted help."""

from std.benchmark import keep
from datastructures import (
    CommandQuoting,
    OptionKind,
    OptionSchema,
    OptionSource,
    split_command_line,
)
from value_timing import header, measure


def _item(h: UInt64, text: String) -> UInt64:
    var s = h * 65599 + UInt64(text.byte_length())
    for b in text.as_bytes():
        s = 65599 * s + UInt64(b)
    return s


def _source(entries: OptionSource) raises -> UInt64:
    var h = UInt64(len(entries))
    for i in range(len(entries)):
        h = _item(_item(h, entries[i].name), entries[i].value)
    return h


def _split[width: Int](line: String, n: Int, mode: Int, reps: Int) raises:
    def parse() raises {line} -> UInt64:
        var words = split_command_line[width, CommandQuoting.toggle](line)
        var h = UInt64(len(words))
        for word in words:
            h = _item(h, word)
        return h

    for sample in range(-2, 7):
        measure(mode, n, width, sample, parse, repetitions=reps)


def _case(n: Int) raises:
    var s = OptionSchema()
    s.add("host", kind=OptionKind.composing)
    s.add("tag", kind=OptionKind.composing)
    var entries = List[Tuple[String, String]]()
    var names: List[String] = ["APP_HOST", "APP_TAG", "OTHER", "APP_TAG"]
    var line = String()
    var long_line = String()
    var schema = OptionSchema()
    for i in range(n):
        entries.append((names[i % 4].copy(), String(i, "=abc")))
        line.write("x' y'\\ t ")
        long_line.write(
            "'abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ' "
        )
        schema.add(String("opt", i), description="Select a value")
    var reps = max(1, 4096 // n)

    def prefix() raises {s, entries} -> UInt64:
        return _source(s.environment(entries, "APP_"))

    def lookup(name: String) -> Optional[String]:
        if name == "APP_HOST":
            return String("host")
        if name == "APP_TAG":
            return String("tag")
        return None

    def mapped() raises {s, entries} -> UInt64:
        return _source(s.environment(entries, map_name=lookup))

    def render() raises {schema} -> UInt64:
        var text = schema.help_text()
        keep(text)
        return _item(0, text)

    for sample in range(-2, 7):
        measure(0, n, 1, sample, prefix, repetitions=reps)
        measure(1, n, 1, sample, mapped, repetitions=reps)
        measure(4, n, 1, sample, render, repetitions=reps)

    comptime for p in range(7):
        _split[1 << p](line, n, 2, reps)
        _split[1 << p](long_line, n, 3, reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099]:
        _case(n)
