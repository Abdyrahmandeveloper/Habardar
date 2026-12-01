"""Parse /me/tickets RSC responses in detail."""
import json

har_path = r'c:\Users\user\Desktop\railway\railway.gov.tm_menin_BILETIM.har'
with open(har_path, encoding='utf-8') as f:
    har = json.load(f)

entries = har['log']['entries']

# Entry 59 (index 58): GET /me/tickets?_rsc=... - 5775B  <- asil veri
# Entry 63 (index 62): POST /me/tickets - 90B
# Entry 65 (index 64): GET /me/tickets - 246B

ticket_entries = [e for e in entries if '/me/tickets' in e['request']['url']]

for i, e in enumerate(ticket_entries):
    url = e['request']['url']
    method = e['request']['method']
    status = e['response']['status']
    size = e['response']['content'].get('size', 0)
    ct = e['response']['content'].get('mimeType','')
    text = e['response']['content'].get('text','')
    
    print(f"\n{'='*80}")
    print(f"[{method}] {status} {size}B  {ct}")
    print(f"URL: {url}")
    
    # Request headers/body
    if method == 'POST':
        body = e['request'].get('postData', {})
        print(f"POST body: {body}")
    
    req_headers = {h['name']: h['value'] for h in e['request']['headers']}
    for k in ['next-action', 'next-router-state-tree', 'rsc']:
        if k in req_headers:
            print(f"  Header {k}: {req_headers[k][:100]}")
    
    print(f"\nRESPONSE:\n{text}")
