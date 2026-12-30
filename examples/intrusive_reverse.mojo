"""Reverse one ordering while retaining a separate work list."""
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var rows = List[ListNode[String, 2]]()
    for name in ["draft", "check", "publish"]:
        rows.append(ListNode[String, 2](String(name)))
    var view = IntrusiveLists(Span(rows))
    for i in range(3):
        view.push_back(0, i)
        view.push_back[1](0, i)
    view.reverse(0)
    print(view.value(view.first(0).value()))
    print(view.value(view.first[1](0).value()))
