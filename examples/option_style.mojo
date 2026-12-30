"""Choose exact long names, unambiguous prefixes or slash aliases."""

from datastructures import OptionSchema, OptionKind, OptionStyle


def main() raises:
    var s = OptionSchema()
    s.add("verbose", "v", kind=OptionKind.flag)
    s.add("jobs", "j")
    var unix: List[String] = ["--verb", "--jo=4"]
    var slash: List[String] = ["/v", "/j4"]
    var left = s.command_line[OptionStyle.guess](unix)
    var right = s.command_line[OptionStyle.slash](slash)
    for i in range(len(left)):
        print(left[i].name, left[i].value, right[i].value)
