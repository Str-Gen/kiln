"""Split a quoted string into arguments before resolving options."""

from datastructures import OptionSchema, split_command_line


def main() raises:
    var s = OptionSchema()
    s.add("title")
    var args = split_command_line[16]("--title='two words' empty\\ file \"\"")
    var parsed = s.command_line(args)
    for i in range(len(parsed)):
        print(i, parsed[i].name, parsed[i].value)
