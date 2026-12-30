"""Change only the encoded user, then remove the complete userinfo."""
from datastructures import URIEditor


def main() raises:
    var uri = URIEditor("x://abc:tag@host:080/r?q#f".as_bytes())
    uri.set_encoded_user("north%40east".as_bytes())
    print(uri.encoded())
    uri.remove_userinfo()
    print(uri.encoded())
