import sys
from PIL import Image, ImageDraw, ImageFont

out = sys.argv[1]
W = H = 512
BG = (16, 19, 24)
SURFACE = (25, 30, 38)
BORDER = (66, 76, 92)
ACCENT = (245, 166, 35)
TEXT = (226, 230, 236)
MUTED = (150, 160, 175)

F = 'C:/Windows/Fonts/'
def font(name, size):
    return ImageFont.truetype(F + name, size)

img = Image.new('RGB', (W, H), BG)
d = ImageDraw.Draw(img)

# faint grid
for x in range(0, W, 32):
    d.line([(x, 0), (x, H)], fill=(20, 24, 30))
for y in range(0, H, 32):
    d.line([(0, y), (W, y)], fill=(20, 24, 30))

# panel
d.rectangle([40, 96, W - 40, H - 96], fill=SURFACE, outline=BORDER, width=2)
d.rectangle([40, 96, 48, H - 96], fill=ACCENT)

# rising bars (difficulty)
bx, by = 80, 300
for i, h in enumerate([16, 26, 38, 50, 62]):
    x = bx + i * 30
    col = ACCENT if i == 4 else (90, 100, 118)
    d.rectangle([x, by - h, x + 20, by], fill=col)

d.text((80, 128), 'CONTROLLED DIFFICULTY', font=font('segoeuib.ttf', 22), fill=MUTED)
d.text((76, 150), 'CD', font=font('segoeuib.ttf', 64), fill=TEXT)
d.text((172, 150), 'EVOLVED', font=font('segoeuib.ttf', 64), fill=ACCENT)
d.text((250, 228), 'Practice HUD', font=font('segoeui.ttf', 22), fill=TEXT)
d.text((250, 256), 'Cycle Tier list', font=font('segoeui.ttf', 22), fill=TEXT)
d.text((250, 284), 'Stats & menus', font=font('segoeui.ttf', 22), fill=TEXT)
d.line([(80, 326), (W - 80, 326)], fill=BORDER, width=1)
d.text((80, 340), 'A server mod for Killing Floor 2', font=font('segoeui.ttf', 20), fill=MUTED)
d.text((80, 368), 'EN / JA / ZH / KO / RU / PT / TH', font=font('segoeuib.ttf', 18), fill=MUTED)

img.save(out, optimize=True)
print(out)
