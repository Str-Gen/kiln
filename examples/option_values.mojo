from datastructures import OptionSchema, OptionSource, IntegerField


def main() raises:
    var schema = OptionSchema()
    schema.add("jobs", "j", default_value=String("2"))
    var args: List[String] = ["-j8"]
    var sources = List[OptionSource]()
    sources.append(schema.command_line(args))
    sources.append(schema.config("jobs=4"))
    var options = schema.resolve(sources)
    print(options.read("jobs", IntegerField[.uint16]()))
