"""Autocomplete and longest stored prefix over UTF-8 bytes."""

from datastructures import ByteTrie


def main() raises:
    var commands = ByteTrie[String]()
    _ = commands.insert(StringSpan("git").as_bytes(), "version control")
    _ = commands.insert(
        StringSpan("git status").as_bytes(), "show working tree"
    )
    _ = commands.insert(
        StringSpan("git stash").as_bytes(), "save local changes"
    )
    var matches = commands.keys_with_prefix(StringSpan("git st").as_bytes())
    for key in matches:
        print(commands.borrow_value(key))
    var query = StringSpan("git status --short").as_bytes()
    print(
        "Longest command prefix (bytes):",
        commands.longest_prefix_length(query).value(),
    )
    _ = commands.erase(StringSpan("git stash").as_bytes())
    print("Remaining commands:", len(commands))
