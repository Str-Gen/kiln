"""Normalize display spelling without decoding reserved delimiters."""
from datastructures import normalize_uri


def main() raises:
    var uri = String("HTTPS://Ex%41mple.COM/a/../%7eowner/a%2fb?flag#")
    print(normalize_uri[16](uri.as_bytes()))
