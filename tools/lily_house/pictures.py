"""Hangs the game's own painted landscapes in Lily's house: art/loading/*.jpg on
one sheet, art/lily/pictures.webp, 3 across and 4 down (props.picture picks one)."""
import glob, os
from PIL import Image
here = os.path.dirname(os.path.abspath(__file__))
if __name__ == '__main__':
    W, H = 768, 432; sheet = Image.new('RGB', (W * 3, H * 4))
    for i, f in enumerate(sorted(glob.glob(here + '/../../art/loading/*.jpg'))[:12]):
        print(i, os.path.basename(f)); sheet.paste(Image.open(f).convert('RGB').resize((W, H), Image.LANCZOS), (i % 3 * W, i // 3 * H))
    sheet.save(here + '/../../art/lily/pictures.webp', quality=88); sheet.save('/tmp/lily_tex/pictures.png')
