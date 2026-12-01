import ssl, urllib.request, re

UA = ('Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/157.0.0.0 Mobile Safari/537.36')

ctx = ssl.create_default_context()

req = urllib.request.Request('https://railway.gov.tm/tk/login', headers={
    'User-Agent': UA,
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9',
    'Sec-Fetch-Dest': 'document',
    'Sec-Fetch-Mode': 'navigate',
    'Sec-Fetch-Site': 'none',
    'sec-ch-ua': '"Not-A.Brand";v="99", "Google Chrome";v="157", "Chromium";v="157"',
    'sec-ch-ua-mobile': '?1',
})

with urllib.request.urlopen(req, context=ctx, timeout=15) as r:
    html = r.read().decode('utf-8', errors='replace')
    print('Status:', r.status)
    print('Length:', len(html))

print()
print('=== Next-Action / ACTION_ID ===')
for m in re.findall(r'ACTION_ID_[a-f0-9]+', html):
    print(' ', m)

print()
print('=== form action attrs ===')
for m in re.findall(r'action="([^"]+)"', html):
    print(' ', m)

print()
print('=== /api/ paths ===')
for m in sorted(set(re.findall(r'["\x27](/api/[a-zA-Z0-9/_-]+)', html))):
    print(' ', m)

print()
print('=== script src chunks (may contain auth logic) ===')
for m in re.findall(r'src="(/_next/static/chunks/[^"]+)"', html):
    print(' ', m)

print()
print('=== First 3000 chars ===')
print(html[:3000])
