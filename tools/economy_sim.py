"""Progression model for The Wall: how fast a player levels and what they can
afford, hour by hour. Used to tune scripts/economy/economy_balance.gd.

1. Dump the game's real numbers (kill gold, part values, XP curve):
     godot --headless --path . --script res://tests/economy_test.gd -- --dump
2. Run:  python3 tools/economy_sim.py [path/to/economy_dump.json]

Assumptions (edit ASSUME): a run beyond the Wall is ~20 minutes and ~18 kills,
then ~8 minutes in the outpost; ~14 % of runs end in death (pack and half the
carried XP lost, sometimes won back by duel); a boss every 5th run from level
10; the main quest pays out every 3rd run. Gear drops and chests (loot thread)
are not modelled, so real income runs a little higher late on.
"""
import json, os, random, sys

ASSUME = dict(
    kills_per_run=18, run_min=20, town_min=8, death=0.14, win_back=0.35,
    night_cost=10, game_day_min=40, homecoming=1.25,
    tonics=lambda lvl: 24 if lvl < 12 else 60,
    rival_chance=0.6, rival_gold=lambda lvl: 12 + 3 * lvl,
    boss_every=5, boss_from=10, boss_hp=2300, boss_xp=0.13, boss_gold=0.02,
    relic_first=0.5, relic_repeat=0.06, relic_value=1100, bosses=9,
    hp_per_level=0.08,
    quests=[(120, 0), (260, 40), (340, 60), (480, 90), (520, 70), (650, 0), (800, 110), (1200, 160), (900, 120), (0, 400)],
)
SHOPPING = [('tier 2 kit', 400, 5), ('cheapest plot', 900, 1), ('first two manor rooms', 1250, 1),
            ('tier 3 kit', 1770, 12), ('ground floor whole', 2300, 1), ('second storey', 3000, 1)]


def load(path):
    d = json.load(open(path))
    kill = {int(k): v for k, v in d['kill'].items()}
    return d['xp'], kill


def per_kill(kill, lvl):
    keys = sorted(kill)
    lo = max(k for k in keys if k <= lvl)
    hi = min((k for k in keys if k >= lvl), default=lo)
    t = 0 if hi == lo else (lvl - lo) / (hi - lo)
    return {f: kill[lo][f] + (kill[hi][f] - kill[lo][f]) * t for f in ('gold', 'parts', 'xp')}


def simulate(xpn, kill, hours=60, seed=1, A=ASSUME):
    rng = random.Random(seed)
    lvl, xp, gold, t, runs = 1, 0, 0, 0.0, 0
    slain, quests, log, marks = set(), list(A['quests']), [], {}
    while t < hours * 60:
        k = per_kill(kill, lvl)
        n = A['kills_per_run'] * rng.uniform(0.75, 1.25)
        rx, rg = n * k['xp'], n * (k['gold'] + k['parts'])
        if rng.random() < A['rival_chance']:
            rg += A['rival_gold'](lvl)
        runs += 1
        if lvl >= A['boss_from'] and runs % A['boss_every'] == 0:
            b = rng.randrange(A['bosses'])
            hp = A['boss_hp'] * (1 + A['hp_per_level'] * (lvl + 1))
            first = b not in slain
            slain.add(b)
            rx += hp * A['boss_xp'] * (2 if first else 1)
            rg += hp * A['boss_gold']
            if rng.random() < (A['relic_first'] if first else A['relic_repeat']):
                rg += A['relic_value']
        if quests and runs % 3 == 0:
            qx, qg = quests.pop(0)
            rx += qx
            rg += qg
        if rng.random() < A['death']:
            rx *= 0.5
            rg = rg * 0.5 if rng.random() < A['win_back'] else 0
        else:
            rx *= A['homecoming']
        minutes = A['run_min'] + A['town_min']
        xp += rx
        gold += rg - A['night_cost'] * minutes / A['game_day_min'] - A['tonics'](lvl)
        t += minutes
        while lvl < 40 and xp >= xpn[lvl - 1]:
            xp -= xpn[lvl - 1]
            lvl += 1
            if lvl % 5 == 0:
                marks[lvl] = t / 60
        log.append((t / 60, lvl, gold))
    return marks, log


def shopping(log, queue=SHOPPING):
    spent, out, q = 0, [], list(queue)
    for t, lvl, gold in log:
        while q and lvl >= q[0][2] and gold - spent - q[0][1] >= 40:
            spent += q[0][1]
            out.append(f'{q[0][0]} at {t:.1f}h (lv {lvl})')
            q.pop(0)
    return out


def main():
    default = os.path.expanduser('~/.local/share/godot/app_userdata/The Wall/economy_dump.json')
    xpn, kill = load(sys.argv[1] if len(sys.argv) > 1 else default)
    for lvl in (1, 10, 20, 30, 40):
        k = per_kill(kill, lvl)
        print(f'level {lvl:2d}: a kill pays {k["gold"] + k["parts"]:5.1f} gold of value, {k["xp"]:5.1f} XP')
    for seed in (1, 2, 3):
        marks, log = simulate(xpn, kill, seed=seed)
        print(f'\nseed {seed}: hours to level', {k: round(v, 1) for k, v in sorted(marks.items())})
        print('  buys:', '; '.join(shopping(log)))


if __name__ == '__main__':
    main()
