"""checkout_raw.rsc - tam extras/options yapisi."""
import re, json

with open(r'c:\Users\user\Desktop\railway\checkout_raw.rsc', encoding='utf-8', errors='replace') as f:
    text = f.read()

# beddingOptions, mediaWifi, hygienic gibi bloklari bul
# RSC'de buyuk JSON nesneleri satir satir gelir
# Tum RSC satirlarini parse et
chunks = {}
for line in text.split('\n'):
    m = re.match(r'^([0-9a-f]+):(.+)$', line.strip())
    if m:
        key, val = m.group(1), m.group(2)
        try:
            chunks[key] = json.loads(val)
        except:
            chunks[key] = val

# Ilginc nesneleri bul
print("=== EXTRAS / OPTIONS iceren objeler ===\n")
def find_extras(obj, path=''):
    if isinstance(obj, dict):
        # bedding, media, hygienic, options, extras ara
        keys_lower = {k.lower(): k for k in obj}
        interesting = any(k in keys_lower for k in 
            ['beddingoptions','beddingtype','mediaWifi','hasmediawifi',
             'hygienicsupplies','hashygienicsupplies','options','extras',
             'amount','total','value','string_value'])
        if interesting and ('amount' in keys_lower or 'value' in keys_lower):
            print(f"PATH={path}")
            print(json.dumps(obj, indent=2, ensure_ascii=False)[:500])
            print()
        for k, v in obj.items():
            find_extras(v, path + '.' + k)
    elif isinstance(obj, list):
        for i, item in enumerate(obj):
            find_extras(item, path + f'[{i}]')

for key, val in chunks.items():
    find_extras(val, f'chunk[{key}]')

# Ayrica direkt regex ile beddingOptions iceren blogu bul
print("\n=== beddingOptions / mediaWifi blok ===")
m = re.search(r'"beddingOptions":\s*(\[.*?\])', text, re.DOTALL)
if m:
    print("beddingOptions:", m.group(0)[:500])
m2 = re.search(r'"mediaWifi"[^}]{0,200}', text)
if m2:
    print("mediaWifi context:", m2.group()[:300])
m3 = re.search(r'"hygienicSupplies"[^}]{0,200}', text)
if m3:
    print("hygienicSupplies context:", m3.group()[:300])

# Tum "amount" olan bloklari listele
print("\n=== Tum amount iceren objeler ===")
for m in re.finditer(r'\{[^{}]{0,600}"amount"[^{}]{0,600}\}', text):
    blob = m.group()
    print(blob[:300])
    print('---')
