from datastructures import parse_hex_float, hex_float_string


def main() raises:
    var field = String("1.0000010000000000001p0,rest")
    var single, used = parse_hex_float[.float32, 8](field.as_bytes())
    var wide, _ = parse_hex_float[.float64, 4](field.as_bytes())
    print("consumed bytes", used)
    print("binary32", hex_float_string(single))
    print("binary64", hex_float_string(wide))
