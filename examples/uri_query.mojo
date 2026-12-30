"""Keep a literal ampersand inside a parameter value."""
from datastructures import URIEditor, QueryEditor


def main() raises:
    var uri = URIEditor("https://search.example/?old#top".as_bytes())
    var params = QueryEditor()
    params.append("name".as_bytes(), "a&b".as_bytes())
    params.append("debug".as_bytes())
    uri.set_encoded_query(params.encoded().as_bytes())
    print(uri.encoded())
    uri.remove_query()
    print(uri.encoded())
