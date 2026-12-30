"""Insert before a child and append to the new snapshot."""
from datastructures import JSONDocument, json_insert_element, json_pointer


def main() raises:
    var doc = JSONDocument(StringSpan('{"q":[2]}').as_bytes())
    var one = JSONDocument(StringSpan("1").as_bytes())
    var three = JSONDocument(StringSpan("3").as_bytes())
    var middle = json_insert_element(doc, "/q/0", one)
    var final_doc = json_insert_element(middle, "/q/-", three)
    for i in range(3):
        print(
            final_doc.text(json_pointer(final_doc, String("/q/") + String(i)))
        )
