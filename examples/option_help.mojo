"""Render readable help without printing stored values."""

from datastructures import OptionKind, OptionSchema


def main() raises:
    var s = OptionSchema()
    s.add("verbose", "v", kind=OptionKind.flag, description="Show progress")
    s.add("output", "o", description="Write the selected records to a file")
    s.add("color", implicit_value=String("auto"), description="Color mode")
    print(s.help_text(width=44, column=23), end="")
