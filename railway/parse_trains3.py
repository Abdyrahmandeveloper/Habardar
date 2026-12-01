import json, re

har  = json.load(open('c:/Users/user/Desktop/railway/railway.gov.tm.har', encoding='utf-8'))
raw  = har['log']['entries'][8]['response']['content']['text']

# Checkout URL'in tam etrafindaki 600 karakteri goster - vagon sinifi, fiyat ve tren bilgisi orada
print('=== Her checkout URL etrafinda 600 char ===')
for m in re.finditer(r'checkout\?trip=(\d+)&wagon=(\d+)[^"]+', raw):
    trip  = m.group(1)
    wagon = m.group(2)
    s = max(0, m.start()-600)
    e = min(len(raw), m.end()+100)
    block = raw[s:e]
    print('--- trip=' + trip + ' wagon=' + wagon + ' ---')
    print(block)
    print()

# Tren bilgileri (saat + no) - ayni satirdaki JSON blogu
print()
print('=== "13:50" ve "19:50" etrafinda 1000 char ===')
for time_str in ['13:50', '19:50']:
    idx = raw.find(time_str)
    if idx >= 0:
        s = max(0, idx - 500)
        e = min(len(raw), idx + 500)
        print('--- ' + time_str + ' ---')
        print(raw[s:e])
        print()
