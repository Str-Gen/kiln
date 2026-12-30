"""A literal host includes brackets. A port belongs to a separate field."""
from datastructures import URIEditor


def main() raises:
    var uri = URIEditor("x://user@old:0090/page".as_bytes())
    uri.set_encoded_host("[2001:db8::1]".as_bytes())
    print(uri.encoded())
    uri.remove_host()
    print(uri.encoded())
