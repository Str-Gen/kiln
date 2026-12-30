"""Invalid compile-time repetition widths must fail even at zero maximum."""
from datastructures import ByteLiteral, byte_capture, attribute_repeat


def main() raises:
    _ = attribute_repeat[3](byte_capture(ByteLiteral("")), maximum=0)
