"""Shared generated command lines and settings with two priorities."""
from datastructures import OptionSchema, OptionKind


def option_rules() raises -> OptionSchema:
    var s = OptionSchema()
    s.add("quiet", "q", kind=OptionKind.flag)
    s.add("verbose", "v", kind=OptionKind.flag)
    s.add("count", "c", default_value=String("13"))
    s.add("input", "I", kind=OptionKind.composing)
    s.add("ui.dark", kind=OptionKind.flag)
    s.add("ui.font", kind=OptionKind.composing)
    return s^


struct OptionInputs(Movable):
    var names: List[String]
    var args: List[String]
    var config: String

    def __init__(out self, n: Int, g: Int):
        self.names = List[String]()
        self.args = List[String]()
        self.config = String()
        if g & 1:
            self.args.append("-vq")
        if g & 2:
            self.args.append("--count=-7" if g & 4 else "-c-7")
        if g & 8:
            self.config += "count=5 # from config\n"
        for j in range(n):
            var name = String(t"file-{j}")
            self.names.append(name.copy())
            if (j + g) % 3 == 0:
                self.args.append(String("--input=") + name)
            elif (j + g) % 3 == 1:
                self.args.append("-I")
                self.args.append(name.copy())
            else:
                self.args.append(String("-I") + name)
            if j % 5 == 1:
                self.args.append(String(t"pos-{j}"))
            if (j + g) % 3:
                self.config += String(t"  input = cfg-{j}\n")
        if g & 16:
            self.args.append("--")
            self.args.append("-q")
        self.config += "[ui]\n"
        if g & 32:
            self.config += "dark=yes\n"
        for j in range(n):
            self.config += String(t" font = font-{j}\n")
