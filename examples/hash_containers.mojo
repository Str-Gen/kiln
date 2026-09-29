"""Count words and collect unique keys using owning scalar hash containers."""
from datastructures import HashMap, HashSet


def main() raises:
    var counts = HashMap[String, Int]()
    var unique = HashSet[String]()
    counts.reserve(16)
    var words: List[String] = ["red", "blue", "red", "green", "blue", "red"]
    for word in words:
        var previous = counts.get(word)
        var count = 0
        if previous:
            count = previous.value()
        _ = counts.insert(word.copy(), count + 1)
        _ = unique.insert(word.copy())
    print("unique:", len(unique))
    print("red:", counts.get("red").value())
    var saved = counts.copy()
    _ = counts.remove("red")
    print("snapshot red:", saved.get("red").value())
    for entry in saved.entries():
        print(entry.key, entry.value)
