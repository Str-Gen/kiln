from datastructures import DOTLexer, DOTTokenKind


def main() raises:
    var lexer = DOTLexer('"node:a":out:ne')
    while True:
        var token = lexer.next()
        if token.kind == DOTTokenKind.end:
            break
        if token.kind == DOTTokenKind.colon:
            print("separator", token.start)
        else:
            print(token.value)
