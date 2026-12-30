"""A named option, its bare spelling and its absence can mean different things."""

from datastructures import OptionSchema, OptionKind, OptionSource


def main() raises:
    var s = OptionSchema()
    s.add(
        "color",
        "c",
        implicit_value=String("auto"),
        default_value=String("never"),
    )
    s.add("quiet", "q", kind=OptionKind.flag)
    var args: List[String] = ["-c", "--quiet"]
    var sources = List[OptionSource]()
    sources.append(s.command_line(args))
    var values = s.resolve(sources)
    print(values.value("color"), values.defaulted("color"))
    print(s.resolve(List[OptionSource]()).value("color"))
