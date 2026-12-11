"""Builds the Google Play images from real app captures.

    python store/make_graphics.py <folder with the captures>

Needs Pillow. The captures are s_home, s_calm, s_books and s_gallery (full
1080x2400 screens), w_dark and w_light (the widget alone) and lock_card (the
lock screen notification alone).
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'store' / 'graphics'
SHOTS = Path(sys.argv[1])

W, H = 1080, 1920
NAVY = (11, 20, 35)
SLATE = (20, 34, 54)
TEAL = (11, 115, 110)
TEAL_DEEP = (14, 82, 94)
MINT = (89, 210, 204)
WHITE = (245, 248, 251)
MUTED = (178, 214, 214)


def font(weight, size):
    return ImageFont.truetype(
        str(ROOT / 'assets' / 'fonts' / f'PlusJakartaSans-{weight}.ttf'), size)


def shot(name):
    return Image.open(SHOTS / f'{name}.png').convert('RGBA')


def gradient(size, top, bottom):
    ramp = Image.new('RGBA', (1, 2))
    ramp.putpixel((0, 0), top + (255,))
    ramp.putpixel((0, 1), bottom + (255,))
    return ramp.resize(size, Image.BILINEAR)


def rounded(image, radius):
    mask = Image.new('L', (image.width * 4, image.height * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, mask.width - 1, mask.height - 1), radius * 4, fill=255)
    out = image.copy()
    out.putalpha(mask.resize(image.size, Image.LANCZOS))
    return out


def shadow(canvas, box, radius, blur=40, strength=150):
    layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle(box, radius, fill=(0, 0, 0, strength))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def paste(canvas, image, x, y):
    """Like alpha_composite, but the image may hang off the canvas."""
    layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    layer.paste(image, (x, y))
    canvas.alpha_composite(layer)


def phone(screen, width):
    """The screen inside a thin-rimmed handset."""
    screen = screen.resize(
        (width, round(screen.height * width / screen.width)), Image.LANCZOS)
    bezel, rim = 16, 5
    body = Image.new(
        'RGBA', (width + 2 * (bezel + rim), screen.height + 2 * (bezel + rim)),
        MINT + (255,))
    inner = Image.new(
        'RGBA', (body.width - 2 * rim, body.height - 2 * rim), (5, 8, 14, 255))
    body.alpha_composite(rounded(inner, 66), (rim, rim))
    body.alpha_composite(rounded(screen, 52), (rim + bezel, rim + bezel))
    return rounded(body, 71)


def headline(draw, text, centre_y):
    face = font('ExtraBold', 86)
    lines = text.split('\n')
    top = centre_y - 108 * len(lines) / 2
    for index, line in enumerate(lines):
        draw.text((W / 2, top + 108 * index + 54), line, font=face,
                  fill=WHITE, anchor='mm')
    return top + 108 * len(lines)


def pill(draw, y, text):
    face = font('SemiBold', 32)
    half = draw.textlength(text, font=face) / 2 + 30
    draw.rounded_rectangle((W / 2 - half, y, W / 2 + half, y + 62), 31,
                           fill=(255, 255, 255, 255))
    draw.text((W / 2, y + 31), text, font=face, fill=TEAL, anchor='mm')


def screenshot(name, title, screen, words_on_top, note=None):
    canvas = gradient((W, H), SLATE, NAVY)
    panel = gradient((W, 760 if words_on_top else 640), TEAL, TEAL_DEEP)
    if words_on_top:
        # The panel's top corners are off the canvas; only the bottom ones show.
        tall = gradient((W, 840), TEAL, TEAL_DEEP)
        paste(canvas, rounded(tall, 72), 0, -80)
        handset = phone(screen, 790)
        x = (W - handset.width) // 2
        y = 520
        words_at = 235
    else:
        tall = gradient((W, 720), TEAL, TEAL_DEEP)
        paste(canvas, rounded(tall, 72), 0, H - 640)
        handset = phone(screen, 740)
        x = (W - handset.width) // 2
        y = 1390 - handset.height
        words_at = 1640
    shadow(canvas, (x, y + 20, x + handset.width, y + handset.height + 20), 80)
    paste(canvas, handset, x, y)
    draw = ImageDraw.Draw(canvas)
    if note:
        bottom = headline(draw, title, words_at - 30)
        pill(draw, bottom + 22, note)
    else:
        headline(draw, title, words_at)
    canvas.convert('RGB').save(OUT / 'screenshots' / f'{name}.png', optimize=True)


def status_bar(draw):
    draw.text((78, 72), '9:00', font=font('SemiBold', 40), fill=WHITE,
              anchor='lm')
    draw.rounded_rectangle((956, 55, 986, 91), 6, fill=WHITE)
    draw.rectangle((963, 48, 979, 56), fill=WHITE)


def home_screen():
    """The captured widget, dark and light, on a plain home screen."""
    screen = gradient((1080, 2400), (35, 62, 92), (9, 14, 26))
    draw = ImageDraw.Draw(screen)
    status_bar(draw)
    # The top of the phone is cut off in the finished image, so start low.
    y = 640
    for name in ('w_dark', 'w_light'):
        widget = rounded(shot(name), 58)
        widget = widget.resize(
            (1000, round(widget.height * 1000 / widget.width)), Image.LANCZOS)
        shadow(screen, (40, y + 18, 1040, y + widget.height + 18), 62, 30, 130)
        screen.alpha_composite(widget, (40, y))
        y += widget.height + 120
    # Blank app icons, drawn on their own layer so they stay faint.
    dock = Image.new('RGBA', screen.size, (0, 0, 0, 0))
    for index in range(4):
        left = 105 + index * 250
        ImageDraw.Draw(dock).ellipse(
            (left, 2110, left + 120, 2230), fill=(255, 255, 255, 46))
    screen.alpha_composite(dock)
    return screen


def lock_screen():
    """The captured notification on a plain lock screen."""
    screen = gradient((1080, 2400), (9, 14, 26), (20, 70, 78))
    draw = ImageDraw.Draw(screen)
    status_bar(draw)
    draw.text((540, 700), '9:00', font=font('Medium', 250), fill=WHITE,
              anchor='mm')
    draw.text((540, 880), 'Friday, 11 December', font=font('Medium', 46),
              fill=MUTED, anchor='mm')
    card = shot('lock_card')
    card = card.resize((1010, round(card.height * 1010 / card.width)),
                       Image.LANCZOS)
    screen.alpha_composite(rounded(card, 62), (35, 1080))
    return screen


def feature_graphic():
    canvas = gradient((1024, 500), (20, 58, 74), NAVY)
    glow = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((560, -160, 1120, 400), fill=MINT + (70,))
    canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(90)))

    widget = rounded(shot('w_dark'), 58).resize((452, 281), Image.LANCZOS)
    x, y = 530, (500 - widget.height) // 2
    shadow(canvas, (x, y + 14, x + 452, y + 14 + widget.height), 30, 24, 170)
    canvas.alpha_composite(widget, (x, y))

    icon = Image.open(ROOT / 'assets' / 'app_icon.jpeg').convert('RGBA')
    canvas.alpha_composite(
        rounded(icon.resize((112, 112), Image.LANCZOS), 26), (60, 70))
    draw = ImageDraw.Draw(canvas)
    draw.text((56, 286), 'Nex30', font=font('ExtraBold', 96), fill=WHITE,
              anchor='ls')
    draw.text((60, 344), 'Tamil Quotes & Kural', font=font('SemiBold', 38),
              fill=MINT, anchor='ls')
    draw.text((60, 404), 'On your home screen', font=font('Medium', 28),
              fill=MUTED, anchor='ls')
    draw.text((60, 442), 'and lock screen', font=font('Medium', 28),
              fill=MUTED, anchor='ls')
    canvas.convert('RGB').save(OUT / 'feature_graphic_1024x500.png',
                               optimize=True)


def main():
    (OUT / 'screenshots').mkdir(parents=True, exist_ok=True)
    screenshot('1_daily', 'A Tamil Thought\nEvery Day', shot('s_home'), True)
    screenshot('2_widget', 'Wisdom on Your\nHome Screen', home_screen(), False,
               note='Mood buttons: Nex30 Pro')
    screenshot('3_moods', 'Words for How\nYou Feel', shot('s_calm'), True,
               note='Part of Nex30 Pro')
    screenshot('4_books', 'Nine Classic\nTamil Books', shot('s_books').crop((0, 0, 1080, 2300)),
               False)
    screenshot('5_designs', 'Make the\nWidget Yours', shot('s_gallery'), True,
               note='Part of Nex30 Pro')
    screenshot('6_lock', 'Read It on Your\nLock Screen', lock_screen(), False,
               note='Mood buttons: Nex30 Pro')
    feature_graphic()


if __name__ == '__main__':
    main()
