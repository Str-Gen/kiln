from datastructures import format_hex_float


def main() raises:
    var buffer = Array[UInt8, 32](fill=0)
    var used = format_hex_float[8](Float64(-0.1), Span(buffer)[1:])
    # The writer initializes exactly this prefix with ASCII.
    print(String(unsafe_from_utf8=Span(buffer)[1 : 1 + used]))
