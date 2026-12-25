"""Dựng ảnh cho trang Google Play từ store/raw/ và icon.

Chạy từ thư mục dự án: python tool/make_store_images.py <đường dẫn chrome>
"""
import os
import pathlib
import subprocess
import sys
import tempfile

from PIL import Image

CAPTIONS = [
    'Mở RAR, ZIP, 7z và TAR',
    'Chỉ lấy những file bạn cần',
    'Mở được cả file có mật khẩu',
    'File lớn vẫn chạy khi bạn rời app',
    'Xem ảnh, chia sẻ hoặc lưu ra máy',
    'Tìm lại mọi thứ trong Thư viện',
]
STATUS_BAR = 140  # Cắt thanh trạng thái của máy ảo.
STORE = pathlib.Path('store').resolve()

BASE = '''<!DOCTYPE html><meta charset="utf-8"><style>
*{box-sizing:border-box;margin:0}
body{background:#0F766E;color:#F2FFFB;font-family:"Segoe UI",sans-serif;overflow:hidden}
'''


def render(html, size, target):
    with tempfile.TemporaryDirectory() as temp:
        page = pathlib.Path(temp, 'page.html')
        page.write_text(BASE + html, encoding='utf8')
        shot = pathlib.Path(temp, 'shot.png')
        subprocess.run([
            sys.argv[1], '--headless', '--disable-gpu', '--hide-scrollbars',
            '--allow-file-access-from-files', f'--window-size={size[0]},{size[1]}',
            f'--user-data-dir={temp}{os.sep}profile', f'--screenshot={shot}',
            page.as_uri()], check=True, capture_output=True, timeout=60)
        Image.open(shot).convert('RGB').save(STORE / target)


for number, caption in enumerate(CAPTIONS, 1):
    raw = STORE / 'raw' / f'{number}.png'
    width, height = Image.open(raw).size
    shown = 1500
    scaled = round(shown * width / (height - STATUS_BAR))
    offset = round(STATUS_BAR * scaled / width)
    render(f'''
h1{{height:330px;display:flex;align-items:center;justify-content:center;
  padding:30px 90px 0;font-size:76px;line-height:1.15;font-weight:600;
  text-align:center;text-wrap:balance}}
div{{width:{scaled}px;height:{shown}px;margin:20px auto 0;border-radius:44px;
  overflow:hidden;box-shadow:0 0 0 10px #0A4F4A}}
img{{width:100%;display:block;margin-top:-{offset}px}}
</style><h1>{caption}</h1><div><img src="{raw.as_uri()}"></div>''',
           (1080, 1920), f'anh-{number}.png')

icon = STORE / 'icon-512.png'
render(f'''
body{{display:flex;align-items:center;height:500px;padding:0 20px 0 80px}}
h1{{font-size:104px;line-height:1;white-space:nowrap;font-weight:700}}
p{{font-size:38px;line-height:1.35;margin-top:26px}}
img{{width:380px;margin-left:auto}}
</style><div><h1>Unboxy</h1><p>RAR, ZIP, 7z, TAR<br>ngay trên điện thoại</p></div>
<img src="{icon.as_uri()}">''', (1024, 500), 'anh-bia.png')
