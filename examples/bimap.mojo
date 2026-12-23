"""Rename a user without changing their numeric ID."""

from datastructures import BiMap, BiMapInsert


def main() raises:
    var users = BiMap[String, Int]()
    _ = users.insert("Ada", 7)
    if users.insert("Ada", 8) == BiMapInsert.left_conflict:
        print("name already in use")
    print(users.right_for("Ada"))
    _ = users.replace_left("Ada", "Augusta")
    print(users.left_for(7))
    _ = users.remove_right(7)
    print(len(users))
