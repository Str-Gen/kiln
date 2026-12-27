"""Shared URI byte workloads and ordered edit sequences."""
from datastructures import PathEditor, QueryEditor


def query_text(n: Int) -> String:
    var s = String()
    for i in range(n):
        if i:
            s.write("&")
        if i % 7 == 3:
            s.write("flag")
        elif i % 7 == 4:
            s.write("empty=")
        else:
            s.write("tag", i % 5, "=a%2fb+", i)
    return s^


def path_text(n: Int) -> String:
    var s = String()
    for i in range(n):
        if i:
            s.write("/")
        s.write("abc%2F", i)
    return s^


def address(n: Int, escapes: Bool) -> String:
    var s = String("HtTPS://User:Pass@%45XAMPLE.ORG:8443/pages")
    for i in range(n):
        if escapes:
            s.write("/a%2fb/%7E", i, "/old/..")
        else:
            s.write("/abcdeqrstuvwxyz", i)
    s.write("?state=")
    for _ in range(n):
        s.write("abcdefghijklmnop")
    s.write("#Anchor")
    return s^


def edit_query[w: Int = 1](raw: StringSpan) raises -> String:
    var q = QueryEditor[w](raw.as_bytes())
    q.append("tag".as_bytes(), "a +&=/%?#".as_bytes())
    q.append("flag".as_bytes())
    q.append_encoded("item=%2f".as_bytes())
    q.replace(len(q) // 2, "&=".as_bytes(), "x#z".as_bytes())
    q.erase(0)
    return q.encoded()


def edit_path[w: Int = 1](raw: StringSpan) raises -> String:
    var path = PathEditor[w](raw.as_bytes())
    path.append("next/page ?#".as_bytes())
    path.append_encoded("keep%2f".as_bytes())
    path.replace(0, "name:part".as_bytes())
    path.erase(1)
    return path.encoded()
