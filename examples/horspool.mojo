"""Locate delimiters relative to a borrowed frame or UTF-8 bytes."""
from datastructures import HorspoolPattern


def main():
    var packet: List[UInt8] = [99, 2, 0, 255, 0, 255, 88]
    var delimiter: List[UInt8] = [0, 255]
    var search = HorspoolPattern(delimiter)
    var frame = Span(packet)[1:6]
    print(search.find_first(frame).value(), search.find_first(frame, 2).value())
    var marker = HorspoolPattern("→")
    print(marker.find_first("café→東京").value())
