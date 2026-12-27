"""Schema construction, parsing and typed multi-source option resolution."""

from std.benchmark import keep
from datastructures import OptionSchema, OptionSource, IntegerField
from option_inputs import OptionInputs, option_rules
from value_timing import header, measure


def _bytes(source: OptionSource) raises -> UInt64:
    var n = UInt64(len(source))
    for j in range(len(source)):
        n += UInt64(source[j].value.byte_length())
    return n


def _run(n: Int) raises:
    var data = OptionInputs(n, 63)
    var s = option_rules()
    var sources = List[OptionSource]()
    sources.append(s.command_line(data.args))
    sources.append(s.config(data.config))

    def declare() raises {data} -> UInt64:
        var schema = OptionSchema()
        for name in data.names:
            schema.add(name)
        keep(schema)
        return UInt64(len(schema))

    def cli() raises {data, s} -> UInt64:
        var result = s.command_line(data.args)
        keep(result)
        return _bytes(result)

    def config() raises {data, s} -> UInt64:
        var result = s.config(data.config)
        keep(result)
        return _bytes(result)

    def combine() raises {s, sources} -> UInt64:
        var v = s.resolve(sources)
        keep(v)
        return UInt64(
            100
            + Int(v.read("count", IntegerField[.int32]()))
            + v.count("input")
            + v.count("ui.font")
            + len(v.positionals)
        )

    for j in range(-2, 7):
        measure(0, n, 1, j, declare)
        measure(1, n, 1, j, cli)
        measure(2, n, 1, j, config)
        measure(3, n, 1, j, combine)


def main() raises:
    header()
    for n in [7, 37, 193]:
        _run(n)
