import json, re

har  = json.load(open('c:/Users/user/Desktop/railway/railway.gov.tm.har', encoding='utf-8'))
raw  = har['log']['entries'][8]['response']['content']['text']

# Varis saatini gormek icin 02:17 etrafina bak
for t in ['02:17', '09:29']:
    idx = raw.find(t)
    if idx < 0:
        print(t, 'NOT FOUND')
        continue
    s = max(0, idx-200)
    e = min(len(raw), idx+200)
    print('=== ' + t + ' CONTEXT ===')
    print(repr(raw[s:e]))
    print()
