from datastructures import ObjectPool


def main() raises:
    var tasks = ObjectPool[String, 8]()
    var name = tasks.insert("parse")
    tasks[name] += " input"
    var owned = tasks.remove(name)
    print(owned)
    print("still live", tasks.contains(name))
