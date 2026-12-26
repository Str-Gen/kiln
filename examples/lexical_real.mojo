from datastructures import RealField, format_scientific


def main() raises:
    var scale = RealField().convert(StringSpan("+2.5e-6").as_bytes())
    print(format_scientific(scale))
    print(Bool(RealField().try_convert(StringSpan("2.5ms").as_bytes())))
