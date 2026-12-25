"""Vẽ icon hộp mở: sinh vector cho Android, ảnh cho iOS và Google Play.

Chạy từ thư mục dự án: python tool/make_icon.py <đường dẫn chrome>
"""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image

BACKGROUND, BODY, FLAP, ARROW = '#0F766E', '#F2FFFB', '#9ADBCB', '#FFD166'
RES = 'android/app/src/main/res/'

# Khung 108x108; phần luôn hiện là hình tròn bán kính 33 quanh tâm (54, 54).
# Mỗi hình: (đường, màu, độ dày nét); độ dày 0 là tô kín.
shapes = [
    ('M35,57H73V76Q73,80 69,80H39Q35,80 35,76Z', BODY, 0),
    ('M35,57L27,46H45L54,57Z', FLAP, 0),
    ('M73,57L81,46H63L54,57Z', FLAP, 0),
    ('M54,47V29M45,37L54,28L63,37', ARROW, 6),
]


def vector(mono):
    out = ['<!-- Sinh bởi tool/make_icon.py. -->',
           '<vector xmlns:android="http://schemas.android.com/apk/res/android"',
           '    android:width="108dp"', '    android:height="108dp"',
           '    android:viewportWidth="108"', '    android:viewportHeight="108">']
    for path, color, width in shapes:
        paint = 'stroke' if width else 'fill'
        out += ['    <path', f'        android:{paint}Color="{"#FFFFFF" if mono else color}"']
        if mono and color == FLAP:
            out.append('        android:fillAlpha="0.6"')
        if width:
            out += [f'        android:strokeWidth="{width}"',
                    '        android:strokeLineCap="round"',
                    '        android:strokeLineJoin="round"']
        out.append(f'        android:pathData="{path}"/>')
    return '\n'.join(out + ['</vector>', ''])


def svg(view_box):
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view_box}" '
           'style="display:block;width:100vw;height:100vh">'
           f'<rect width="108" height="108" fill="{BACKGROUND}"/>']
    out += [f'<path d="{path}" ' + (
        f'fill="none" stroke="{color}" stroke-width="{width}" '
        'stroke-linecap="round" stroke-linejoin="round"/>' if width
        else f'fill="{color}"/>') for path, color, width in shapes]
    return ''.join(out + ['</svg>'])


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf8', newline='\n') as file:
        file.write(text)


write(RES + 'drawable/ic_launcher_foreground.xml', vector(False))
write(RES + 'drawable/ic_launcher_monochrome.xml', vector(True))
write(RES + 'values/colors.xml',
      '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
      f'    <color name="ic_launcher_background">{BACKGROUND}</color>\n</resources>\n')
write(RES + 'mipmap-anydpi/ic_launcher.xml', '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>
</adaptive-icon>
''')

with tempfile.TemporaryDirectory() as temp:
    page = os.path.join(temp, 'icon.html')
    shot = os.path.join(temp, 'icon.png')
    # Google Play và iOS tự bo góc, nên ảnh phải vuông và kín nền.
    write(page, '<body style="margin:0">' + svg('16 16 76 76'))
    subprocess.run([sys.argv[1], '--headless', '--disable-gpu', '--hide-scrollbars',
                    '--window-size=1024,1024', f'--user-data-dir={temp}/profile',
                    f'--screenshot={shot}',
                    'file:///' + page.replace(os.sep, '/')],
                   check=True, capture_output=True, timeout=60)
    icon = Image.open(shot).convert('RGB')

# Google Play cần PNG 32 bit; iOS thì không nhận icon có kênh trong suốt.
icon.resize((512, 512), Image.LANCZOS).convert('RGBA').save('store/icon-512.png')
folder = os.path.abspath('ios/Runner/Assets.xcassets/AppIcon.appiconset') + os.sep
if os.name == 'nt':
    folder = '\\\\?\\' + folder  # Đường dẫn dài hơn 260 ký tự.
with open(folder + 'Contents.json', encoding='utf8') as file:
    for image in json.load(file)['images']:
        size = round(float(image['size'].split('x')[0]) * int(image['scale'][0]))
        icon.resize((size, size), Image.LANCZOS).save(folder + image['filename'])
