from datastructures import OptionSchema, OptionKind


def main() raises:
    var schema = OptionSchema()
    schema.add("quiet", "q", kind=OptionKind.flag)
    schema.add("depth", "d")
    var args: List[String] = ["-qd3", "--", "-guide"]
    var source = schema.command_line(args)
    for i in range(len(source)):
        ref item = source[i]
        print(item.position, item.name, item.value)
