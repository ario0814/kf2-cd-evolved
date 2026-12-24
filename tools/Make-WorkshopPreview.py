"""Draws the Workshop preview picture: python tools/Make-WorkshopPreview.py config/workshop/preview.jpg

Steam shows it in a 16:9 frame, so it is 1280x720 (a square one gets black bars).
The background is the welcome screen picture config/web/images/cdevolved/welcome-1.png.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 1280, 720
ACCENT = (245, 166, 35)
TEXT = (236, 239, 243)
MUTED = (178, 187, 200)
DARK = (12, 15, 20)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def font(name, size):
    return ImageFont.truetype('C:/Windows/Fonts/' + name, size)


# the right 910x512 of the 1024x512 picture is 16:9
img = Image.open(os.path.join(ROOT, 'config/web/images/cdevolved/welcome-1.png')).convert('RGB')
img = img.crop((114, 0, 1024, 512)).resize((W, H), Image.LANCZOS)

# darken the left side behind the title
mask = Image.new('L', (W, 1))
mask.putdata([int(215 * max(0, 1 - x / 820) ** 0.8) for x in range(W)])
img = Image.composite(Image.new('RGB', (W, H), DARK), img, mask.resize((W, H)))

d = ImageDraw.Draw(img)
d.rectangle([0, 0, 11, H], fill=ACCENT)
d.text((76, 150), 'CONTROLLED DIFFICULTY', font=font('segoeuib.ttf', 38), fill=MUTED)
d.text((66, 176), 'CD', font=font('segoeuib.ttf', 150), fill=TEXT)
d.text((64, 316), 'EVOLVED', font=font('segoeuib.ttf', 150), fill=ACCENT)
d.text((76, 512), 'Killing Floor 2 server mod', font=font('segoeui.ttf', 38), fill=TEXT)

img.save(sys.argv[1], quality=90, optimize=True)
print(sys.argv[1])
