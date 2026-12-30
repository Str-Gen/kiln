"""An unsupported lane width must fail even for empty construction."""
from datastructures import URIEditor


def main():
    var editor = URIEditor[3]()
    print(editor.encoded())
