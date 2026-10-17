"""Autocomplete and longest stored prefix over UTF-8 bytes."""

from datastructures import ByteTrie


def bytes_of(text: String) -> List[UInt8]:
    var result = List[UInt8]()
    for byte in text.as_bytes():
        result.append(byte)
    return result^


def main():
    var commands = ByteTrie[String]()
    _ = commands.insert(bytes_of("git"), "version control")
    _ = commands.insert(bytes_of("git status"), "show working tree")
    _ = commands.insert(bytes_of("git stash"), "save local changes")
    var matches = commands.keys_with_prefix(bytes_of("git st"))
    for key in matches:
        print(commands.get(key).value())
    var query = bytes_of("git status --short")
    print(
        "Longest command prefix (bytes):",
        commands.longest_prefix_length(query).value(),
    )
    _ = commands.erase(bytes_of("git stash"))
    print("Remaining commands:", len(commands))
