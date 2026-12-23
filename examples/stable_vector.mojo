from datastructures import StableVector


def main() raises:
    var tasks = StableVector[String]()
    var deploy = tasks.insert(0, "deploy")
    _ = tasks.insert(0, "test")
    print(tasks[tasks.index(deploy)])
    tasks.erase(1)
    print(tasks.contains(deploy))
