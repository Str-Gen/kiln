"""A colon in a relative first segment must remain path data."""
from datastructures import URIEditor


def main() raises:
    var uri = URIEditor(
        StringSpan("urn:group:item/with:colon?#part").as_bytes()
    )
    uri.remove_scheme()
    print(uri.encoded())
    uri.set_scheme("app+v2".as_bytes())
    print(uri.encoded())
