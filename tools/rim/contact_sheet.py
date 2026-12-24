# Pictures side by side in /tmp/sheet.jpg: python3 tools/rim/contact_sheet.py a.jpg b.jpg ...
import sys
from PIL import Image
f=sys.argv[1:]; W=Image.new('RGB',(1600,450*((len(f)+1)//2)))
for i,p in enumerate(f): W.paste(Image.open(p).convert('RGB').resize((800,450)),((i%2)*800,(i//2)*450))
W.save('/tmp/sheet.jpg',quality=85)
