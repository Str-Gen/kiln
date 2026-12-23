from datastructures import LinkedDeque


def main() raises:
    var q = LinkedDeque[String]()
    var a = q.append("last")
    var b = q.append("first")
    q.move_before(b, a)
    print(q.popleft(), q.remove(a))
