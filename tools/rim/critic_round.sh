#!/bin/bash
# The critic's fixed set for the round world: never change a view between rounds, or scores can't be compared.
#   bash tools/rim/critic_round.sh OUTDIR [air|foot]     (about 5 min; two sheets: OUTDIR/air.jpg, OUTDIR/foot.jpg)
cd "$(dirname "$0")/../.."
O=$1; mkdir -p "$O"
sheet() { python3 - "$@" <<'P'
import sys
from PIL import Image
o, *f = sys.argv[1:]
w, h = 960, 540
s = Image.new("RGB", (2 * w, -(-len(f) // 2) * h))
for i, p in enumerate(f):
    s.paste(Image.open(p).convert("RGB").resize((w, h)), (i % 2 * w, i // 2 * h))
s.save(o, quality=90)
P
}
air() {
	SIZE=1600x900 XDG_DATA_HOME=/tmp/critair bash tools/rim/air.sh "$O/air" fallW,-5150,-1400,560,-75,-6,17.5 rimE,5250,-3000,560,75,-14,9 \
		south,-2650,1500,160,60,-2,12 lake,3000,-3300,40,-120,-4,16 lakeW,-4300,-1500,25,-75,-7,9 crater,3400,350,120,49,-38,18
	sheet "$O/air.jpg" "$O"/air/{fallW,rimE,south,lake,lakeW,crater}.jpg
}
foot() {
	XDG_DATA_HOME=/tmp/critgl bash tools/rim/look.sh "$O/look" --view=dunes:2800,-4450,16,120,-5 --view=horn:1950,900,30,-70,3 \
		--view=tundra:-3250,-330,1.8,-60,2 --view=headland:-2900,-4080,1.8,60,0 --view=eastcape:3950,-1500,1.8,90,-3 \
		--view=dunes_foot:2900,-4300,1.8,-20,0 --view=horn_foot:2600,500,1.8,-80,8 --view=shore:-4320,-1552,1.8,-75,-8 --view=lip:-4830,-1330,5,100,-15
	sheet "$O/foot.jpg" "$O"/look/{dunes,dunes_foot,horn,horn_foot,tundra,headland,eastcape,shore,lip}_12h.jpg
}
case $2 in air) air;; foot) foot;; *) air & foot & wait;; esac
