"""A URI port is text. Preserve zeros and distinguish an empty port."""
from datastructures import URIEditor


def main() raises:
    var uri = URIEditor[16]("https://[::1]/docs".as_bytes())
    uri.set_port("0080".as_bytes())
    print(uri.encoded())
    uri.set_port("".as_bytes())
    print(uri.encoded())
    uri.remove_port()
    print(uri.encoded())
