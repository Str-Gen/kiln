"""Bind a command and all input paths, including literal option spellings."""

from datastructures import OptionSchema, OptionKind, OptionSource


def main() raises:
    var schema = OptionSchema()
    schema.add("command", required=True)
    schema.add("input", "I", kind=OptionKind.composing)
    schema.positional("command")
    schema.positional("input", -1)
    var args: List[String] = ["build", "a", "-Ib", "--", "--literal"]
    var sources = List[OptionSource]()
    sources.append(schema.command_line(args))
    var values = schema.resolve(sources)
    print(values.value("command"))
    for i in range(values.count("input")):
        print(values.value("input", i))
