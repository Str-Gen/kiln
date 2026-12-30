"""Convert all selected values before delivering either typed callback."""

from datastructures import (
    OptionSchema,
    OptionKind,
    OptionSource,
    IntegerField,
    BooleanField,
    on_option,
)


def main() raises:
    var s = OptionSchema()
    s.add("jobs", "j", default_value=String("2"))
    s.add("quiet", "q", kind=OptionKind.flag)
    var args: List[String] = ["-j8"]
    var sources = List[OptionSource]()
    sources.append(s.command_line(args))
    var values = s.resolve(sources)

    def jobs(items: List[Int32], defaulted: Bool):
        print("jobs", items[0], defaulted)

    def quiet(items: List[Bool], defaulted: Bool):
        print("quiet", items[0], defaulted)

    var count = values.notify(
        on_option("jobs", IntegerField[.int32](), jobs),
        on_option("quiet", BooleanField(), quiet),
    )
    print(count)
