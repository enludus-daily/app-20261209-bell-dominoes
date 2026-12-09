"""鐘の塔ドミノの面を作る。道を左から右へ組み立て、解き手で解けることを確かめる。
python3 scripts/levels/gen.py --check   # 数字だけ見る
python3 scripts/levels/gen.py --swift App/Sources/LevelData.swift
"""
import random
import sys
from sim import Level, W, H, solve, simulate, bells, wins


def stage_features(n):
    """塔の階 n（1 始まり）で使える仕組み"""
    f = {"drop"}
    if n >= 4:
        f.add("jump")
    if n >= 9:
        f.add("up")
    if n >= 15:
        f.add("ball")
    if n >= 22:
        f.add("springspot")
    return f


def build(rng, features, min_bells, max_bells):
    g = [["."] * W for _ in range(H)]
    for x in range(W):
        g[H - 1][x] = "#"
    sol = []
    inv = {"n": 0, "h": 0, "j": 0}

    def setc(x, y, c):
        if not (0 <= x < W and 0 <= y < H):
            raise ValueError
        if g[y][x] not in (".",) and g[y][x] != c:
            raise ValueError
        g[y][x] = c

    def support(x, y):
        if y + 1 < H:
            if g[y + 1][x] not in (".", "#"):
                raise ValueError
            g[y + 1][x] = "#"

    def obj(x, y, allow_bell=True):
        r = rng.random()
        if allow_bell and r < 0.30:
            setc(x, y, "B")
            return "B"
        if r < 0.80:
            setc(x, y, "o")
            support(x, y)
            sol.append((x, y, "n"))
            inv["n"] += 1
            return "o"
        setc(x, y, "D")
        support(x, y)
        return "D"

    y = rng.choice([2, 3, 4, 5])
    x = 0
    setc(x, y, "S")
    support(x, y)
    cur = "S"
    nbells = 0
    forced = ["gap", "jump"] if "jump" in features and y + 2 <= H - 1 else []
    while True:
        room = W - 1 - x
        if room <= 0:
            break
        opts = [("gap", 6), ("fixed", 1), ("bell", 2)]
        if "drop" in features and y + 2 <= H - 1 and room >= 1:
            opts.append(("drop", 3))
        if "jump" in features and cur == "o" and y + 2 <= H - 1 and room >= 2:
            opts.append(("jump", 6))
        if "up" in features and y - 1 >= 1 and room >= 2:
            opts.append(("up", 3))
        if "ball" in features and room >= 3:
            opts.append(("ball", 6))
        if nbells >= max_bells:
            opts = [o for o in opts if o[0] != "bell"]
        tot = sum(w for _, w in opts)
        r = rng.uniform(0, tot)
        for kind, w in opts:
            r -= w
            if r <= 0:
                break
        if forced:
            kind = forced.pop(0)
        allow_bell = nbells < max_bells
        if kind == "gap":
            x += 1
            setc(x, y, "o")
            support(x, y)
            sol.append((x, y, "n"))
            inv["n"] += 1
            cur = "o"
        elif kind == "fixed":
            x += 1
            setc(x, y, "D")
            support(x, y)
            cur = "D"
        elif kind == "bell":
            x += 1
            setc(x, y, "B")
            nbells += 1
            cur = "B"
        elif kind == "drop":
            x += 1
            y += 1
            cur = obj(x, y, allow_bell)
        elif kind == "jump":
            # 今のドミノを重いドミノにする（ふつうのドミノだと下の花瓶に落ちる）
            px, py, _ = sol[-1]
            sol[-1] = (px, py, "h")
            inv["n"] -= 1
            inv["h"] += 1
            setc(x + 1, y + 1, "V")
            support(x + 1, y + 1)
            x += 2
            cur = obj(x, y, allow_bell)
        elif kind == "up":
            x += 1
            if "springspot" in features and rng.random() < 0.6:
                setc(x, y, "o")
                sol.append((x, y, "j"))
                inv["j"] += 1
            else:
                setc(x, y, "^")
            support(x, y)
            x += 1
            y -= 1
            support(x, y)
            cur = obj(x, y, allow_bell)
        elif kind == "ball":
            x += 1
            setc(x, y, "O")
            support(x, y)
            if rng.random() < 0.5 and y + 2 <= H - 1:
                # 玉が段を落ちる
                x += 1
                yb = rng.randint(y + 1, H - 2)
                y = yb
                cur = obj(x, y, allow_bell)
            else:
                k = rng.randint(1, 2)
                for _ in range(k):
                    x += 1
                    support(x, y)
                x += 1
                cur = obj(x, y, allow_bell)
        if cur == "B":
            nbells = sum(r.count("B") for r in g)
        nbells = sum(r.count("B") for r in g)
    if nbells < min_bells:
        raise ValueError
    # 終わりのわな：最後の物の先に置ける場所と花瓶
    if x + 2 <= W - 1 and rng.random() < 0.7:
        if g[y][x + 1] == "." and g[y][x + 2] == ".":
            g[y][x + 1] = "o"
            support(x + 1, y)
            g[y][x + 2] = "V"
            support(x + 2, y)
    return g, sol, inv


def add_decoys(rng, g, count, vases):
    cells = [(x, y) for y in range(H - 1) for x in range(W)
             if g[y][x] == "." and g[y + 1][x] == "#"]
    rng.shuffle(cells)
    for (x, y) in cells[:count]:
        g[y][x] = "o"
    # 置ける場所のとなりに花瓶
    spots = [(x, y) for y in range(H) for x in range(W) if g[y][x] == "o"]
    rng.shuffle(spots)
    placed = 0
    for (x, y) in spots:
        if placed >= vases:
            break
        for dx in (1, -1):
            nx = x + dx
            if 0 <= nx < W and g[y][nx] == "." and g[y + 1][nx] == "#":
                g[y][nx] = "V"
                placed += 1
                break


def random_trials(level, rng, n=200):
    win = vase = 0
    pieces = [p for p, c in level.inv.items() for _ in range(c)]
    for _ in range(n):
        spots = list(level.spots)
        rng.shuffle(spots)
        placed = {s: p for s, p in zip(spots, pieces)}
        rung, broken, _ = simulate(level, placed)
        if broken:
            vase += 1
        elif len(rung) == len(bells(level)):
            win += 1
    return win / n, vase / n


def shift_fail_rate(level, sol):
    """正解の駒を 1 つ、となりの置き場へずらしたとき、失敗する割合"""
    variants = fails = 0
    for (pos, p) in sol.items():
        for dx in (1, -1):
            np_ = (pos[0] + dx, pos[1])
            if np_ in level.spots and np_ not in sol:
                s2 = dict(sol)
                del s2[pos]
                s2[np_] = p
                variants += 1
                if not wins(level, s2):
                    fails += 1
    return (fails / variants) if variants else 1.0


def make_level(seed, n):
    rng = random.Random(seed)
    feats = stage_features(n)
    min_b = 2 if n < 10 else 3
    max_b = 3 if n < 20 else 4
    for _ in range(30000):
        try:
            g, sol, inv = build(rng, feats, min_b, max_b)
        except ValueError:
            continue
        pieces = sum(inv.values())
        if pieces < (4 if n >= 40 else 3) or pieces > 8:
            continue
        add_decoys(rng, g, rng.randint(3, 5) if n > 3 else 3, rng.randint(1, 2))
        rows = ["".join(r) for r in g]
        lv = Level(rows, inv)
        if len(lv.spots) > 13 or len(lv.spots) < pieces + 3:
            continue
        sols = solve(lv, limit=6)
        if not sols:
            continue
        if len(sols) > 2:
            continue
        total = sum(inv.values())
        if any(len(x) < total for x in sols):
            continue
        lv.solution = sols[0]
        if n >= 4:
            w, v = random_trials(lv, random.Random(seed), 120)
            if not (0.25 <= v <= 0.65) or w > 0.05:
                continue
        return lv
    raise RuntimeError(f"no level for seed {seed}")


def all_levels():
    tower = [make_level(1000 + i, i + 1) for i in range(100)]
    daily = [make_level(5000 + i, 6 + (i * 7) % 40) for i in range(60)]
    return tower, daily


def to_swift(tower, daily):
    def lit(lv):
        rows = ", ".join('"%s"' % r for r in lv.rows)
        sol = ", ".join('.init(x: %d, y: %d, piece: .%s)' % (x, y, {"n": "domino", "h": "heavy", "j": "spring"}[p])
                        for (x, y), p in sorted(lv.solution.items()))
        return ('        Level(rows: [%s],\n              domino: %d, heavy: %d, spring: %d,\n'
                '              solution: [%s]),') % (rows, lv.inv["n"], lv.inv["h"], lv.inv["j"], sol)
    out = ["// scripts/levels/gen.py で作った面（手で書き換えない）。解き手で全部解けることを確かめてある。",
           "// 面の地図の文字は Level.swift の Cell を見る。", "",
           "enum LevelData {", "    static let tower: [Level] = ["]
    out += [lit(l) for l in tower]
    out += ["    ]", "", "    static let daily: [Level] = ["]
    out += [lit(l) for l in daily]
    out += ["    ]", "}", ""]
    return "\n".join(out)


if __name__ == "__main__":
    tower, daily = all_levels()
    rng = random.Random(7)
    ws, vs, shifts = [], [], []
    for lv in tower + daily:
        w, v = random_trials(lv, rng)
        ws.append(w)
        vs.append(v)
        shifts.append(shift_fail_rate(lv, lv.solution))
    n = len(ws)
    print("levels", n)
    print("random win avg %.3f  max %.3f" % (sum(ws) / n, max(ws)))
    print("random vase avg %.3f  min %.3f max %.3f" % (sum(vs) / n, min(vs), max(vs)))
    print("shift>=0.5 levels %.2f" % (sum(1 for s in shifts if s >= 0.5) / n))
    print("pieces", [sum(l.inv.values()) for l in tower[:40]])
    for lv in tower[:3] + tower[30:31]:
        print("\n".join(lv.rows), lv.inv, lv.solution)
        print()
    if "--swift" in sys.argv:
        path = sys.argv[sys.argv.index("--swift") + 1]
        open(path, "w").write(to_swift(tower, daily))
        print("wrote", path)
