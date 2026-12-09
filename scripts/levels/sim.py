"""鐘の塔ドミノの決まり（Python 版）。App/Sources/Chain.swift と同じ計算をする。

面の地図の文字:
  .  空き          #  石（上に物を置ける）     o  置ける場所（空き・下が石）
  S  最初のドミノ（右へ倒れる）  s  最初のドミノ（左へ倒れる）
  D  据え付けのドミノ  B  鐘  V  花瓶  O  玉  ^  ばね
置く駒: n ドミノ / h 重いドミノ / j ばね
"""
import heapq

W, H = 9, 7


class Branch(Exception):
    def __init__(self, pos):
        self.pos = pos


class Level:
    def __init__(self, rows, inv, solution=None, name=""):
        self.rows = rows
        self.inv = dict(inv)
        self.solution = solution or []
        self.name = name
        self.spots = [(x, y) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "o"]

    def at(self, x, y):
        return self.rows[y][x]


def inside(x, y):
    return 0 <= x < W and 0 <= y < H


def simulate(level, placed, unknown=None):
    """placed: {(x,y): 'n'|'h'|'j'}。unknown: まだ決めていない置き場（調べたら Branch を投げる）。
    返り値: (鳴った鐘の [(x,y,t)], 割れた花瓶の [(x,y,t)], できごと)"""
    unknown = unknown or set()
    triggered = set()
    moved_ball = set()
    rung, broken, events = [], [], []
    queue = []
    seq = [0]

    def kind(x, y):
        if not inside(x, y):
            return "out"
        if (x, y) in unknown:
            raise Branch((x, y))
        if (x, y) in placed:
            return {"n": "domino", "h": "heavy", "j": "spring"}[placed[(x, y)]]
        if (x, y) in moved_ball:
            return "empty"
        c = level.at(x, y)
        return {".": "empty", "o": "empty", "#": "stone", "S": "start", "s": "start",
                "D": "domino", "B": "bell", "V": "vase", "O": "ball", "^": "spring"}[c]

    def is_object(k):
        return k not in ("out", "empty", "stone")

    def supported(x, y):
        return y + 1 >= H or level.at(x, y + 1) == "#"

    def push(t, x, y, d):
        seq[0] += 1
        heapq.heappush(queue, (t, seq[0], x, y, d))

    def domino_fall(x, y, d, t, heavy):
        events.append(("fall", x, y, d, t))
        fx = x + d
        k = kind(fx, y)
        if is_object(k):
            push(t + 1, fx, y, d)
        elif k == "empty":
            if heavy and is_object(kind(fx + d, y)):
                push(t + 1, fx + d, y, d)
            elif not supported(fx, y) and is_object(kind(fx, y + 1)):
                push(t + 1, fx, y + 1, d)

    def roll(x, y, d, t):
        moved_ball.add((x, y))
        cx, cy, tt = x, y, t
        path = [(cx, cy, tt)]
        for _ in range(40):
            below = kind(cx, cy + 1) if cy + 1 < H else "stone"
            if below == "empty":
                cy += 1
                tt += 1
                path.append((cx, cy, tt))
                continue
            if is_object(below):
                push(tt + 1, cx, cy + 1, d)
                break
            k = kind(cx + d, cy)
            if k in ("out", "stone"):
                break
            if is_object(k):
                push(tt + 1, cx + d, cy, d)
                break
            cx += d
            tt += 1
            path.append((cx, cy, tt))
        events.append(("roll", path))

    # 最初のドミノ
    for y, r in enumerate(level.rows):
        for x, c in enumerate(r):
            if c in "Ss":
                push(0, x, y, 1 if c == "S" else -1)

    while queue:
        t, _, x, y, d = heapq.heappop(queue)
        if (x, y) in triggered:
            continue
        k = kind(x, y)
        if not is_object(k):
            continue
        triggered.add((x, y))
        if k == "start":
            sd = 1 if level.at(x, y) == "S" else -1
            domino_fall(x, y, sd, t, False)
        elif k in ("domino", "heavy"):
            domino_fall(x, y, d, t, k == "heavy")
        elif k == "bell":
            rung.append((x, y, t))
            events.append(("ring", x, y, t))
            fx = x + d
            if is_object(kind(fx, y)):
                push(t + 1, fx, y, d)
        elif k == "vase":
            broken.append((x, y, t))
            events.append(("break", x, y, t))
        elif k == "spring":
            events.append(("spring", x, y, d, t))
            if is_object(kind(x + d, y - 1)):
                push(t + 1, x + d, y - 1, d)
        elif k == "ball":
            roll(x, y, d, t)
    return rung, broken, events


def bells(level):
    return [(x, y) for y, r in enumerate(level.rows) for x, c in enumerate(r) if c == "B"]


def wins(level, placed):
    rung, broken, _ = simulate(level, placed)
    return len(rung) == len(bells(level)) and not broken


def solve(level, limit=50):
    """置き場のうち、連鎖が実際に調べた所だけを分けて探す。解（置き方の dict）の一覧を返す。"""
    sols = []
    nb = len(bells(level))

    def rec(placed, unknown, inv):
        if len(sols) >= limit:
            return
        try:
            rung, broken, _ = simulate(level, placed, unknown)
        except Branch as b:
            u2 = unknown - {b.pos}
            rec(placed, u2, inv)  # 置かない
            for p in ("n", "h", "j"):
                if inv.get(p, 0) > 0:
                    inv2 = dict(inv)
                    inv2[p] -= 1
                    rec({**placed, b.pos: p}, u2, inv2)
            return
        if len(rung) == nb and not broken:
            sols.append(dict(placed))

    rec({}, set(level.spots), level.inv)
    return sols
