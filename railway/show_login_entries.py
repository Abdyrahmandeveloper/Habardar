import json

har = json.load(open('c:/Users/user/Desktop/railway/railway.gov.tm.har', encoding='utf-8'))
entries = har['log']['entries']

for i in [3, 4]:
    e = entries[i]
    method = e['request']['method']
    url    = e['request']['url']
    print('=== ENTRY', i, ':', method, url[:100], '===')
    print('Request headers:')
    for h in e['request']['headers']:
        print(' ', h['name'] + ':', h['value'][:120])
    print('Post body:', e['request'].get('postData', {}))
    print()
    print('Response status:', e['response']['status'])
    print('Response headers:')
    for h in e['response']['headers']:
        print(' ', h['name'] + ':', h['value'][:120])
    resp_text = e['response']['content'].get('text', '')
    print('Response body (' + str(len(resp_text)) + ' chars):', resp_text[:400])
    print()
