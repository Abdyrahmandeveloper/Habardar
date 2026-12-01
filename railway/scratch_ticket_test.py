"""_parse_extras ve parse_checkout_rsc extras entegrasyon testi."""
import sys
sys.path.insert(0, r'c:\Users\user\Desktop\railway')
import monitor

# checkout_raw.rsc gercek dosyasini kullan
with open(r'c:\Users\user\Desktop\railway\checkout_raw.rsc', encoding='utf-8', errors='replace') as f:
    raw = f.read()

result = monitor.parse_checkout_rsc(raw)

print("parse_checkout_rsc ok:", result['ok'])
print("Vagon sayisi:", len(result.get('wagons', [])))
print("Toplam musait koltuk:", result.get('total_available'))
print()

extras = result.get('extras', {})
print("=== EXTRAS ===")

bedding = extras.get('bedding', {})
print(f"Yatak: key={bedding.get('key')} default={bedding.get('default')}")
for opt in bedding.get('options', []):
    print(f"  - {opt['value']}: {opt['title']} -> {opt['amount']} TMT")

wifi = extras.get('media_wifi', {})
print(f"\nWi-Fi: key={wifi.get('key')} default={wifi.get('default')} yes={wifi.get('amount_yes')} TMT no={wifi.get('amount_no')} TMT")

hyg = extras.get('hygienic', {})
print(f"Hijyen: key={hyg.get('key')} default={hyg.get('default')} yes={hyg.get('amount_yes')} TMT no={hyg.get('amount_no')} TMT")

# Dogrulama
assert bedding.get('options', [{}])[0]['amount'] == 5, "Yatak normal fiyati 5 TMT olmali"
assert bedding.get('options', [{}]*2)[1]['amount'] == 13, "Bir gezeklik 13 TMT olmali"
assert wifi.get('amount_yes') == 5, "Wifi 5 TMT olmali"
assert hyg.get('amount_yes') == 9, "Hijyen 9 TMT olmali"
assert extras  # bos olmamali

print("\n=== TUM TESTLER GECTI ===")
