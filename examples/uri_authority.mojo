"""Preserve escaped user information and bracketed address literals."""
from datastructures import URIEditor


def main() raises:
    var uri = URIEditor("https:docs/start?lang=en#intro".as_bytes())
    uri.set_encoded_authority("a%40b@[2001:db8::1]:080".as_bytes())
    print(uri.encoded())
    uri.remove_authority()
    print(uri.encoded())
