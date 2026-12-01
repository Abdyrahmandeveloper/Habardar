"""Parse full /booking/pay RSC - Entry 1 (3199 bytes) in detail."""
import json, re

har_path = r'c:\Users\user\Desktop\railway\railway.gov.tm_koltuk.har'
with open(har_path, encoding='utf-8') as f:
    har = json.load(f)

entries = har['log']['entries']
pay_entries = [e for e in entries if '/booking/pay' in e['request']['url']]

# Entry 1 is the main one (3199 bytes, text/x-component)
e = pay_entries[0]
text = e['response']['content'].get('text','')
print("FULL RSC CONTENT of /booking/pay (Entry 1):")
print("="*80)
print(text)
print("="*80)

# Also look for any profile/tickets/orders entries in ALL HAR entries
print("\n\nALL URLs in koltuk HAR:")
for entry in entries:
    url = entry['request']['url']
    status = entry['response']['status']
    ct = entry['response']['content'].get('mimeType','')
    size = entry['response']['content'].get('size',0)
    print(f"  {status} {size:6d}B  {url[:100]}")
