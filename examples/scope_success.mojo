from datastructures import on_scope_success


def main():
    var committed = False

    def commit() {mut committed}:
        committed = True

    with on_scope_success(commit):
        print("prepared")
    print(committed)
