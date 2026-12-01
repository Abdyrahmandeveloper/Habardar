import json, re

har     = json.load(open('c:/Users/user/Desktop/railway/railway.gov.tm.har', encoding='utf-8'))
entries = har['log']['entries']

print('Total entries:', len(entries))

# En buyuk booking yanitini bul (en fazla veri iceren)
best_i, best_len = -1, 0
for i, e in enumerate(entries):
    url  = e['request']['url']
    if '/booking' in url and '/checkout' not in url:
        text = e['response']['content'].get('text', '')
        if len(text) > best_len:
            best_len = len(text)
            best_i   = i

print('En buyuk booking yaniti: entry', best_i, 'length', best_len)
raw = entries[best_i]['response']['content']['text']

print()
print('--- Ilk 500 char ---')
print(raw[:500])
print()

# Vagon/fiyat/saat arama
print('=== Saat kaliplari ===')
for m in re.finditer(r'\\?"(\d{1,2}:\d{2})"', raw):
    ctx_s = max(0, m.start()-80)
    ctx_e = min(len(raw), m.end()+80)
    print(' TIME:', m.group(1), '  ctx:', repr(raw[ctx_s:ctx_e]))
    print()

print('=== Tren no kaliplari ===')
for m in re.finditer(r'\\u2116\d+|No?[.\s]*\d+|\\u00b0\d+|\xb0\d+|#\d{2,3}', raw):
    ctx_s = max(0, m.start()-60)
    ctx_e = min(len(raw), m.end()+60)
    print(' TRAIN:', m.group(), '  ctx:', repr(raw[ctx_s:ctx_e]))

print()
print('=== Plaskart/Kupe kaliplari ===')
for kw in ['Plaskart', 'Kupe', 'VIP', 'laskart']:
    for m in re.finditer(kw, raw, re.IGNORECASE):
        ctx_s = max(0, m.start()-100)
        ctx_e = min(len(raw), m.end()+100)
        print(' WAGON:', m.group(), '  ctx:', repr(raw[ctx_s:ctx_e]))
        print()

print('=== Fiyat (manat) ===')
for m in re.finditer(r'\d+[,\.]\d+\s*m\.?', raw, re.IGNORECASE):
    ctx_s = max(0, m.start()-80)
    ctx_e = min(len(raw), m.end()+80)
    print(' PRICE:', m.group(), '  ctx:', repr(raw[ctx_s:ctx_e]))
    print()

print('=== Checkout URL\'leri ===')
for m in re.finditer(r'checkout[^"\'\\\\]+', raw):
    ctx_s = max(0, m.start()-100)
    ctx_e = min(len(raw), m.end()+150)
    print(' CHECKOUT ctx:', repr(raw[ctx_s:ctx_e]))
    print()
