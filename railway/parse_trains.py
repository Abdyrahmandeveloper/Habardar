"""HAR entry 26'daki RSC yanitini analiz eder - tren bilgisi nasil cikartilir."""
import json, re

har  = json.load(open('c:/Users/user/Desktop/railway/railway.gov.tm.har', encoding='utf-8'))
raw  = har['log']['entries'][26]['response']['content']['text']

print('Response length:', len(raw))
print()

# 1. Tren numarasi ve kalki/varis saatleri
print('=== Zaman / Saat kaliplari ===')
for m in re.finditer(r'\d{1,2}:\d{2}', raw):
    start = max(0, m.start()-60)
    end   = min(len(raw), m.end()+60)
    print(' [', m.group(), ']  context:', repr(raw[start:end]))
    print()

# 2. Tren no (Nr, No, N:)
print('=== Tren numarasi kaliplari ===')
for m in re.finditer(r'[Nn][ro\xb0]\.?\s*\d+', raw):
    start = max(0, m.start()-40)
    end   = min(len(raw), m.end()+40)
    print(' [', m.group(), ']  context:', repr(raw[start:end]))

# 3. Wagon sinifi (Plaskart, Kupe vs)
print()
print('=== Vagon sinifi kaliplari ===')
for keyword in ['Plaskart', 'Kupe', 'VIP', 'laskart', 'upe']:
    for m in re.finditer(keyword, raw, re.IGNORECASE):
        start = max(0, m.start()-80)
        end   = min(len(raw), m.end()+80)
        print(' [', m.group(), ']  context:', repr(raw[start:end]))
        print()

# 4. Fiyat kaliplari (m. = manat)
print('=== Fiyat kaliplari ===')
for m in re.finditer(r'\d+[,\.]\d+\s*[mM]', raw):
    start = max(0, m.start()-60)
    end   = min(len(raw), m.end()+60)
    print(' [', m.group(), ']  context:', repr(raw[start:end]))
    print()

# 5. Checkout URL'lerinin yakini (vagon + sinif + fiyat birlikte olmali)
print('=== Checkout URL yakini (genis) ===')
for m in re.finditer(r'/booking/checkout[?][^"\'\\]+', raw):
    start = max(0, m.start()-200)
    end   = min(len(raw), m.end()+200)
    print('URL:', m.group()[:80])
    print('Context:', repr(raw[start:end]))
    print()
