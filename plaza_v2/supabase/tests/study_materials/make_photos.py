"""Draws the made-up exam papers in photos/ and makes them look like phone photos. Needs Pillow and the DejaVu fonts."""
import json
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "photos")
INK = (35, 35, 40)
font = lambda size, bold=False: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif%s.ttf" % ("-Bold" if bold else ""), size)


class Page:
    def __init__(self):
        self.im = Image.new("RGB", (1240, 1650), (246, 243, 234))
        self.d = ImageDraw.Draw(self.im)
        self.y = 80

    def centre(self, text, size=28):
        self.d.text(((1240 - self.d.textlength(text, font(size, True))) / 2, self.y), text, font=font(size, True), fill=INK)
        self.y += int(size * 1.6)

    def head(self, course):
        self.centre("SAMPLE UNIVERSITY", 36)
        self.centre("Faculty of Science, Department of Biological Sciences", 24)
        self.centre("First Semester Examination, 2022/2023", 24)
        self.centre(course, 28)
        self.y += 20

    def lines(self, text):
        for line in text.split("\n"):
            x = 90 + (60 if line[:2] in ("A.", "B.", "C.", "D.") else 40 if line[:1] == "(" else 0)
            self.d.text((x, self.y), line, font=font(25), fill=INK)
            self.y += 42

    def table(self, rows):
        for r in rows:
            for i, cell in enumerate(r):
                self.d.rectangle((130 + i * 330, self.y, 460 + i * 330, self.y + 46), outline=INK, width=2)
                self.d.text((144 + i * 330, self.y + 8), cell, font=font(24), fill=INK)
            self.y += 46
        self.y += 20

    def cell(self):
        y = self.y + 10
        self.d.rounded_rectangle((330, y, 800, y + 300), 50, outline=INK, width=6)
        self.d.rounded_rectangle((346, y + 16, 784, y + 284), 40, outline=INK, width=2)
        self.d.ellipse((400, y + 70, 540, y + 200), outline=INK, width=4)
        self.d.ellipse((450, y + 115, 490, y + 155), fill=INK)
        self.d.ellipse((600, y + 60, 740, y + 240), outline=INK, width=3)
        for (x1, y1), (x2, y2), t in [((470, y + 90), (230, y + 60), "A"), ((670, y + 150), (900, y + 150), "B"), ((560, y + 298), (560, y + 340), "C")]:
            self.d.line((x1, y1, x2, y2), fill=INK, width=2)
            self.d.text((x2 - 8 if t == "C" else x2 + (8 if x2 > x1 else -30), y2 - (0 if t == "C" else 16)), t, font=font(28, True), fill=INK)
        self.d.text((440, y + 385), "Fig. 1: A plant cell", font=font(23), fill=INK)
        self.y = y + 430

    def photo(self, name, tilt=1.6, blur=0.8, quality=84, scale=1.0):
        bg = Image.new("RGB", (1500, 1960), (96, 70, 50))
        page = self.im.convert("RGBA").rotate(tilt, expand=True, resample=Image.BICUBIC)
        bg.paste(page, (100, 130), page)
        shade = Image.linear_gradient("L").resize(bg.size)
        bg = Image.composite(bg, Image.eval(bg, lambda v: int(v * 0.6)), Image.eval(shade, lambda v: min(255, 325 - v))).filter(ImageFilter.GaussianBlur(blur))
        if scale != 1:
            bg = bg.resize((int(1500 * scale), int(1960 * scale)))
        bg.save(os.path.join(OUT, name), quality=quality)


MCQ = "1. Which part of the cell makes ATP?\nA. Nucleus\nB. Mitochondrion\nC. Ribosome\nD. Vacuole\n2. The formula of hydrogen peroxide is\nA. H₂O\nB. H₂O₂\nC. HO\nD. H₃O⁺"
THEORY = "3. (a) Define osmosis. [5 marks]\n(b) A culture grows as y = x² + 3x. Find y when x = 4. [5 marks]\n4. A buffer has a concentration of 2.5 × 10⁻¹ mol/L.\n(a) Explain what a buffer does. [4 marks]\n(b) State two uses of buffers in the laboratory. [6 marks]"
TIME = "Time allowed: 2 hours\nInstructions: Answer ALL questions."
os.makedirs(OUT, exist_ok=True)
want = {}


def short(name, **look):
    p = Page()
    p.head("BIO 101: General Biology")
    p.lines(TIME + "\n" + MCQ + "\n" + THEORY)
    p.photo(name + ".jpg", **look)
    want[name] = {"photos": [name + ".jpg"], "text": TIME + "\n" + MCQ + "\n" + THEORY, "drawings": 0}


short("clear")
short("blurry", blur=3.6, tilt=-3.5, quality=45, scale=0.55)

a, b = Page(), Page()
a.head("BIO 102: Botany")
a.lines(TIME + "\nSECTION A\n" + MCQ)
a.photo("pages_1.jpg")
more = "SECTION B\n" + THEORY + "\n5. Discuss the economic importance of fungi in Nigeria. [20 marks]"
b.lines(more)
b.photo("pages_2.jpg", tilt=-1.2)
want["pages"] = {"photos": ["pages_1.jpg", "pages_2.jpg"], "text": TIME + "\nSECTION A\n" + MCQ + "\n" + more, "drawings": 0}

p = Page()
p.head("BIO 201: Cell Biology")
p.lines("1. Name the parts labelled A, B and C in Fig. 1. [6 marks]")
p.cell()
p.lines("2. The table shows the height of a seedling.")
p.table([("Day", "Height (cm)"), ("1", "2.0"), ("2", "3.5"), ("3", "4.1")])
p.lines("(a) Draw a graph of the results. [6 marks]\n(b) Describe the trend. [4 marks]")
p.photo("drawing.jpg", tilt=1.2)
want["drawing"] = {"photos": ["drawing.jpg"], "drawings": 1,
                   "text": "1. Name the parts labelled A, B and C in Fig. 1. [6 marks]\nFig. 1: A plant cell\n2. The table shows the height of a seedling.\nDay | Height (cm)\n1 | 2.0\n2 | 3.5\n3 | 4.1\n(a) Draw a graph of the results. [6 marks]\n(b) Describe the trend. [4 marks]"}
json.dump(want, open(os.path.join(OUT, "expected.json"), "w"), ensure_ascii=False, indent=1)
