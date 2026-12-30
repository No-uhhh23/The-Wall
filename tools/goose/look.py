"""python3 look.py <view,view> [night|day] [size]: quick Cycles pictures of the model as it stands (/tmp/gg_*.jpg)."""
import os, sys
sys.path += [os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lily_house')]
VIEWS = {'door': ((0, 1.75, 4.1), (0, 2.0, -2.0), 80), 'range': ((.1, 1.7, -1.4), (0, 1.9, -5.0), 80), 'bows': ((.4, 1.75, 1.2), (4.2, 1.6, -.6), 76), 'counter': ((-.9, 1.7, .6), (2.4, .8, -.1), 66), 'hearth': ((-.9, 1.7, 1.5), (-4.0, 1.1, .2), 74), 'bench': ((-1.6, 1.75, -1.4), (-4.1, 1.3, -2.7), 74),
         'goose': ((-1.7, 1.1, 1.1), (-2.75, .25, .7), 48), 'over': ((.9, 1.6, 3.4), (0, 4.3, 0), 62), 'front': ((.2, 1.7, -2.6), (0, 2.3, 4.2), 84), 'corner': ((.6, 1.7, 1.2), (3.9, 1.5, 3.6), 74), 'crossbow': ((2.2, 1.7, 1.9), (4.0, 1.8, 3.2), 70), 'side': ((2.6, 1.7, 3.0), (-3.6, 1.6, 0), 80)}
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'emberforge', 'look.py')).read().split('a = sys.argv[1:]', 1)[1].join(['import time\nfrom bowyer import *\nfrom kit import Kit\nimport blend, room\na = sys.argv[1:]', '']).replace('/tmp/ef_', '/tmp/gg_').replace('(.50, .36, 1.)', '(.62, 1., .74)'), 'look', 'exec'))
