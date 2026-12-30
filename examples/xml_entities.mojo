"""Decode references without resolving a DTD."""
from datastructures import unescape_xml


def main() raises:
    print(unescape_xml("A &amp; B &#x2192; &#9733;"))
    print(unescape_xml[16, True]("one\r\ntwo&#10;three"))
