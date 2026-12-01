"""Login sayfasini analiz edip form action endpoint'ini bulur."""
import ssl, urllib.request, re, json

UA = ('Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/157.0.0.0 Mobile Safari/537.36')

ctx = ssl.create_default_context()
req = urllib.request.Request('https://railway.gov.tm/tk/login', headers={
    'User-Agent': UA,
    'Accept': 'text/html,application/xhtml+xml,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9',
    'Sec-Fetch-Dest': 'document',
    'Sec-Fetch-Mode': 'navigate',
    'Sec-Fetch-Site': 'none',
    'sec-ch-ua': '"Not-A.Brand";v="99", "Google Chrome";v="157"',
    'sec-ch-ua-mobile': '?1',
})
with urllib.request.urlopen(req, context=ctx, timeout=15) as r:
    html = r.read().decode('utf-8', errors='replace')

# Save full HTML for inspection
with open('login_page.html', 'w', encoding='utf-8') as f:
    f.write(html)
print('Full HTML saved to login_page.html, length:', len(html))
print()

# 1. form tags
print('=== <form> tags ===')
for m in re.finditer(r'<form([^>]*)>', html, re.IGNORECASE):
    print(' FORM attrs:', m.group(1)[:200])

# 2. action attributes on forms
print()
print('=== action= values ===')
for m in re.findall(r'action=["\x27]([^"\x27]+)["\x27]', html):
    print(' ', m)

# 3. Next.js action IDs (various formats)
print()
print('=== Next-Action / ACTION patterns ===')
for m in re.findall(r'["\x27]([a-f0-9]{40,})["\x27]', html):
    print('  hash:', m)
for m in re.findall(r'ACTION_ID_([a-f0-9]+)', html):
    print('  ACTION_ID:', m)
for m in re.findall(r'encryptedActionBoundArgs["\x27\s:,]+["\x27]([^"\x27]+)', html):
    print('  encryptedBound:', m[:80])

# 4. All <input> fields
print()
print('=== <input> fields ===')
for m in re.finditer(r'<input([^>]*)>', html, re.IGNORECASE):
    attrs = m.group(1)
    name  = re.search(r'name=["\x27]([^"\x27]+)', attrs)
    typ   = re.search(r'type=["\x27]([^"\x27]+)', attrs)
    val   = re.search(r'value=["\x27]([^"\x27]*)', attrs)
    print('  type={} name={} value={}'.format(
        typ.group(1) if typ else '?',
        name.group(1) if name else '?',
        val.group(1)[:40] if val else '?',
    ))

# 5. fetch/POST patterns in inline scripts
print()
print('=== fetch() / POST in inline scripts ===')
inline_scripts = re.findall(r'<script[^>]*>(.*?)</script>', html, re.DOTALL)
for sc in inline_scripts:
    if 'fetch' in sc or 'POST' in sc or 'phone' in sc.lower() or 'otp' in sc.lower():
        print('  SCRIPT:', sc[:300])
        print()

# 6. All script src
print()
print('=== External script srcs ===')
for m in re.findall(r'src=["\x27](/_next/static/chunks/[^"\x27]+)["\x27]', html):
    print(' ', m)

# 7. Look for phone/tel input type
print()
print('=== tel/phone inputs ===')
for m in re.finditer(r'<input[^>]*(tel|phone)[^>]*>', html, re.IGNORECASE):
    print(' ', m.group(0)[:200])

# 8. Look for server action markers
print()
print('=== Server action markers ===')
for pattern in [r'data-action="([^"]+)"', r'"action":"([^"]+)"', r'SERVER_ACTION_([a-f0-9]+)']:
    for m in re.findall(pattern, html):
        print(' ', m[:100])

# 9. __NEXT_DATA__ 
print()
print('=== __NEXT_DATA__ ===')
m = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', html, re.DOTALL)
if m:
    print(m.group(1)[:1000])
else:
    print('  (not found)')
