"""A parameter tuple and shifted observations for one law."""


struct LawInputs(Movable):
    var family: Int
    var group: Int
    var a: Float64
    var b: Float64
    var c: Float64
    var x: List[Float64]
    var p: List[Float64]

    def __init__(
        out self,
        family: Int,
        group: Int,
        n: Int,
        a: Float64,
        b: Float64 = 1,
        c: Float64 = 0,
    ):
        self.family = family
        self.group = group
        self.a = a
        self.b = b
        self.c = c
        self.x = List[Float64](length=n + 1, fill=0)
        self.p = List[Float64](length=n + 1, fill=0)
