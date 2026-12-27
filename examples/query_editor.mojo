"""Keep duplicate keys, a flag and a present empty value separate."""
from datastructures import QueryEditor


def main() raises:
    var query = QueryEditor("tag=one&flag&tag=two".as_bytes())
    query.append("name".as_bytes(), "a+b & c".as_bytes())
    query.replace(1, "flag".as_bytes(), "".as_bytes())
    query.erase(0)
    print(query.encoded())
