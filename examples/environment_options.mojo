"""Resolve a supplied environment after command-line values."""

from datastructures import OptionKind, OptionSchema, OptionSource


def main() raises:
    var schema = OptionSchema()
    schema.add("host")
    schema.add("verbose", kind=OptionKind.flag)
    var entries: List[Tuple[String, String]] = [
        ("OTHER_HOST", "ignored"),
        ("APP_HOST", "local"),
        ("APP_VERBOSE", "on"),
    ]
    var args: List[String] = ["--host=primary"]
    var sources = List[OptionSource]()
    sources.append(schema.command_line(args))
    sources.append(schema.environment(entries, "APP_"))
    var result = schema.resolve(sources)
    print(result.value("host"), result.value("verbose"))
