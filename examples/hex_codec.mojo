"""Convert arbitrary bytes to ASCII and back."""
from datastructures import hex_encode, hex_decode


def main() raises:
    var payload: List[UInt8] = [0, 15, 128, 254, 255]
    print(hex_encode[16](payload))
    print(hex_encode[16, True](payload))
    print(hex_decode[16](StringSpan("000F80fEFf").as_bytes()))
