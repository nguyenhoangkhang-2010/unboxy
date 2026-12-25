"""Sinh store/privacy-policy.html từ assets/privacy_vi.txt."""
import html

blocks = open('assets/privacy_vi.txt', encoding='utf8').read().strip().split('\n\n')
title = blocks[0].removeprefix('# ')
body = []
for block in blocks:
    for mark, tag in (('## ', 'h2'), ('# ', 'h1'), ('', 'p')):
        if block.startswith(mark):
            body.append(f'<{tag}>{html.escape(block[len(mark):])}</{tag}>')
            break
with open('store/privacy-policy.html', 'w', encoding='utf8', newline='\n') as file:
    file.write(f'''<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<style>
body {{ max-width: 42rem; margin: 0 auto; padding: 2rem 1.25rem 4rem;
  font: 1.0625rem/1.6 system-ui, sans-serif; color: #17211f; background: #f7fcfa; }}
h1 {{ font-size: 1.75rem; line-height: 1.25; text-wrap: balance; }}
h2 {{ font-size: 1.2rem; margin: 2rem 0 .25rem; }}
p {{ margin: .5rem 0; }}
</style>
</head>
<body>
{chr(10).join(body)}
</body>
</html>
''')
