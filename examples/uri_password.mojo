"""A colon inside a password is part of the value."""
from datastructures import URIEditor


def main() raises:
    var uri = URIEditor("//name@host:006/r".as_bytes())
    uri.set_encoded_password(":".as_bytes())
    print(uri.encoded())
    uri.set_encoded_password("".as_bytes())
    print(uri.encoded())
    uri.remove_password()
    print(uri.encoded())
