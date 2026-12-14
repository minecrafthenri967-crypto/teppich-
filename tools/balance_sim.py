"""Pacing simulation for Map1: a greedy solo player, how long until 1,000,000 carpets?

Usage: py tools/balance_sim.py [hand_slowness]
Reads the numbers from src/shared/Config/Map1.luau and Global.luau and mirrors
src/shared/Economy.luau. hand_slowness (default 1.4) stretches the ideal wipe time
for a real player (missed spots, walking to the shop). Target from the spec: 60-90 min.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAP = (ROOT / "src/shared/Config/Map1.luau").read_text()
GLOBAL = (ROOT / "src/shared/Config/Global.luau").read_text()


def num(text, key):
    return float(re.search(rf"{key}\s*=\s*([\d_.]+)", text).group(1).replace("_", ""))


def table(line):
    return {k: (v.strip('"') if '"' in v else float(v.replace("_", ""))) for k, v in re.findall(r"(\w+)\s*=\s*(\"[^\"]*\"|[\d_.]+)", line)}


TOOLS = [table(l) for l in MAP.splitlines() if 'brushRadius' in l and '{ id' in l]
HELPER = [table(l) for l in MAP.splitlines() if 'cycleSeconds' in l][0]
TOOL_UP = {k: table(re.search(rf"toolUpgrades = {{.*?{k} = ({{[^}}]*}})", MAP, re.S).group(1)) for k in ("width", "payout", "amount")}
HELP_UP = {k: table(re.search(rf"helperUpgrades = {{.*?{k} = ({{[^}}]*}})", MAP, re.S).group(1)) for k in ("speed", "payout", "amount")}
GOAL = num(MAP, "goal")
GRID, HAND, RITUAL = num(GLOBAL, "gridSize"), num(GLOBAL, "handCellsPerSecond"), num(GLOBAL, "ritualSeconds")
STEPS = [table(l) for l in re.search(r"steps = {(.*?)\n\t}", GLOBAL, re.S).group(1).splitlines() if "doneAt" in l]
STAR_MULT = [float(x) for x in re.search(r"starMoneyMult = {([^}]*)}", GLOBAL).group(1).split(",")]


def carpet_seconds(scrub_radius):
    """mirrors Economy.expectedCarpetSeconds (a step without radius uses the tool's brush)"""
    return RITUAL + sum(st["doneAt"] * GRID ** 2 / (2 * st.get("radius", scrub_radius) * HAND) for st in STEPS)


def up_price(d, lvl):
    return int(d["basePrice"] * d["growth"] ** lvl)


def rates(s, slow):
    tool = TOOLS[s["tool"]]
    radius = tool["brushRadius"] * (1 + TOOL_UP["width"]["step"] * s["tw"])
    wipe = carpet_seconds(radius) * slow
    carpets = max(1, int(tool["amount"] * (1 + TOOL_UP["amount"]["step"] * s["ta"])))
    hand_c = carpets / wipe
    # assumption: 2 stars on average
    hand_m = hand_c * tool["payout"] * (1 + TOOL_UP["payout"]["step"] * s["tp"]) * STAR_MULT[1]
    cycle = HELPER["cycleSeconds"] / (1 + HELP_UP["speed"]["step"] * s["hs"])
    bot_c = s["bots"] * HELPER["amount"] * (1 + HELP_UP["amount"]["step"] * s["ha"]) / cycle
    bot_m = bot_c * HELPER["payout"] * (1 + HELP_UP["payout"]["step"] * s["hp"])
    return hand_m + bot_m, hand_c + bot_c


def options(s):
    o = []
    if s["tool"] + 1 < len(TOOLS):
        o.append(("tool", TOOLS[s["tool"] + 1]["price"]))
    for k, key in (("width", "tw"), ("payout", "tp"), ("amount", "ta")):
        if s[key] < TOOL_UP[k]["maxLevel"]:
            o.append((key, up_price(TOOL_UP[k], s[key])))
    if s["bots"] < HELPER["maxCount"]:
        o.append(("bots", int(HELPER["price"] * HELPER["priceGrowth"] ** s["bots"])))
    if s["bots"] > 0:
        for k, key in (("speed", "hs"), ("payout", "hp"), ("amount", "ha")):
            if s[key] < HELP_UP[k]["maxLevel"]:
                o.append((key, up_price(HELP_UP[k], s[key])))
    return o


KID = "--kid" in sys.argv


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = float(args[0]) if args else 1.4
    s = dict(tool=0, tw=0, tp=0, ta=0, bots=0, hs=0, hp=0, ha=0)
    money = carpets = t = 0.0
    log = []
    first_buy = None
    early = [0.0]  # times of tool/robot buys in the first 15 min (spec: one at least every 3 min)
    while carpets < GOAL and t < 6 * 3600:
        m_rate, c_rate = rates(s, slow)
        # greedy: buy the affordable option with the best money-rate gain per coin
        best = None
        # kid mode: the shiny next tool is always bought first when affordable
        if KID and s["tool"] + 1 < len(TOOLS) and TOOLS[s["tool"] + 1]["price"] <= money:
            best = (1e9, "tool", TOOLS[s["tool"] + 1]["price"])
        # kid mode also saves up: other buys only if cheap next to the next tool's price
        saving = TOOLS[s["tool"] + 1]["price"] * 0.15 if KID and s["tool"] + 1 < len(TOOLS) else float("inf")
        for key, price in ([] if best else [o for o in options(s) if o[1] <= saving]):
            if price <= money:
                trial = dict(s)
                trial["tool" if key == "tool" else key] += 1
                gain = (rates(trial, slow)[0] - m_rate) / max(price, 1)
                if best is None or gain > best[0]:
                    best = (gain, key, price)
        if best:
            _, key, price = best
            money -= price
            s["tool" if key == "tool" else key] += 1
            first_buy = t if first_buy is None else first_buy
            if key in ("tool", "bots") and t <= 900:
                early.append(t)
            if key in ("tool", "bots") and (key == "tool" or t <= 900 or s["bots"] in (1, 5, 10, 20)):
                log.append(f"{t/60:6.1f} min  {key} -> {TOOLS[s['tool']]['id'] if key == 'tool' else s['bots']}")
            continue
        money += m_rate
        carpets += c_rate
        t += 1
    print("\n".join(log))
    gap = max(b - a for a, b in zip(early, early[1:] + [900.0]))
    print(f"first buy after {first_buy:.0f} s, longest gap without tool/robot buy in the first 15 min: {gap/60:.1f} min")
    print(f"=> {GOAL:,.0f} carpets after {t/60:.1f} min (hand slowness {slow})")


if __name__ == "__main__":
    main()
