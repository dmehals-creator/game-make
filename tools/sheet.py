"""사진 여러 장을 번호를 붙여 한 장에 모은다(PIL). 한 판을 화면으로 따라갈 때(tests/long_run.gd --walk) 쓴다.
    python3 tools/sheet.py 폴더 첫번호 끝번호 나갈그림.jpg [칸수 4] [한 칸의 너비 620]
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

folder, first, last, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 4
w = int(sys.argv[6]) if len(sys.argv) > 6 else 620
h = w * 9 // 16
nums = [i for i in range(first, last + 1) if os.path.exists("%s/%03d.jpg" % (folder, i))]
sheet = Image.new("RGB", (cols * w, max(1, (len(nums) + cols - 1) // cols) * h))
draw = ImageDraw.Draw(sheet)
font = ImageFont.truetype(os.path.join(os.path.dirname(__file__), "../assets/fonts/NotoSerifKR-VF.ttf"), 22)
for k, i in enumerate(nums):
    x, y = k % cols * w, k // cols * h
    sheet.paste(Image.open("%s/%03d.jpg" % (folder, i)).resize((w, h), Image.LANCZOS), (x, y))
    draw.text((x + 4, y + h - 28), str(i), font=font, fill=(255, 0, 0))
sheet.save(out, quality=88)
print("%s · %d장" % (out, len(nums)))
