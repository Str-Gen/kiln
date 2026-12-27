from datastructures import OptionSchema, OptionKind


def main() raises:
    var schema = OptionSchema()
    schema.add("verbose", "v", kind=OptionKind.flag)
    schema.add("jobs", "j", default_value=String("2"))
    schema.add("include", "I", kind=OptionKind.composing)
    print(len(schema), schema.contains("jobs"))
