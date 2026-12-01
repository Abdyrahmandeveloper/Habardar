import json, re

har = json.load(open('c:/Users/user/Desktop/railway/railway.gov.tm.har', encoding='utf-8'))
entries = har['log']['entries']

print('=== Cookies after login (entries 5-25) ===')
for i in range(5, min(25, len(entries))):
    e = entries[i]
    url  = e['request']['url']
    cks  = [(c['name'], c['value'][:30]) for c in e['request'].get('cookies', [])]
    rcks = [(c['name'], c['value'][:30], c.get('domain', '')) for c in e['response'].get('cookies', [])]
    if cks or rcks:
        print('[' + str(i) + '] ' + url[:70])
        if cks:
            print('  SENT:', cks)
        if rcks:
            print('  SET:', rcks)
    else:
        meth = e['request']['method']
        print('[' + str(i) + '] ' + meth + ' ' + url[:65] + '  (no cookies)')

print()
print('=== Entry 3 key headers (phone send) ===')
for h in entries[3]['request']['headers']:
    n = h['name'].lower()
    if 'next-action' in n or 'state-tree' in n or 'next-url' in n:
        print(h['name'] + ': ' + h['value'])

print()
print('=== Entry 4 key headers (OTP verify) ===')
for h in entries[4]['request']['headers']:
    n = h['name'].lower()
    if 'next-action' in n or 'state-tree' in n or 'next-url' in n:
        print(h['name'] + ': ' + h['value'])

# Check if action IDs appear in JS chunks in later entries
print()
print('=== Searching for action IDs in JS content ===')
action1 = '401a4c579932453c6b27db8010990a6a5ccf5f177a'
action2 = '6011f8f654eea408a4133bc1d8b5c2b0baa50a42a0'
for i, e in enumerate(entries):
    text = e['response']['content'].get('text', '')
    if action1 in text or action2 in text:
        url = e['request']['url']
        print('[' + str(i) + '] FOUND action IDs in: ' + url[:80])
        # Show surrounding context
        for aid in [action1, action2]:
            idx = text.find(aid)
            if idx >= 0:
                print('  ' + aid[:20] + '... at pos ' + str(idx) + ' context: ' + text[max(0,idx-30):idx+60])
