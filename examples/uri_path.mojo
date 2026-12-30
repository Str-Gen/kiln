"""A literal question mark belongs to the path, not the existing query."""
from datastructures import URIEditor


def main() raises:
    var uri = URIEditor[16]("https://docs.example?lang=en#api".as_bytes())
    uri.set_path("a b/where?".as_bytes())
    print(uri.encoded())
    uri.set_encoded_path("/archive/a%2Fb".as_bytes())
    print(uri.encoded())
