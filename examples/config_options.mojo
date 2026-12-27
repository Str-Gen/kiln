from datastructures import OptionSchema, OptionKind


def main() raises:
    var schema = OptionSchema()
    schema.add("build.output")
    schema.add("build.include", kind=OptionKind.composing)
    var cfg = schema.config("[build]\noutput=src\ninclude=a\ninclude=b\n")
    for i in range(len(cfg)):
        print(cfg[i].position, cfg[i].name, cfg[i].value)
