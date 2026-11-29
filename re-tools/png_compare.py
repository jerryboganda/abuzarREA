"""Differing pixels of two screenshots of the main window, below the title bar (it carries a clock) and without the one
toolbar picture the two PowerBuilder runtimes draw differently.

usage: python png_compare.py <a.png> <b.png>      (needs Pillow)
Prints `<differing pixels> <bounding box>`, or `size` when the pictures differ in size.
"""
import sys
from PIL import Image, ImageChops, ImageDraw

a, b = Image.open(sys.argv[1]).convert('RGB'), Image.open(sys.argv[2]).convert('RGB')
if a.size != b.size:
    print('size', a.size, b.size)
else:
    d = ImageChops.difference(a, b).convert('L').point(lambda v: 255 if v else 0)
    ImageDraw.Draw(d).rectangle((0, 0, d.width, 59), fill=0)
    ImageDraw.Draw(d).rectangle((495, 55, 525, 75), fill=0)
    print(d.histogram()[255], d.getbbox())
