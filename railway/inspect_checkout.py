"""
Checkout sayfasindan (koltuk haritasi & yolcu formu) API/RSC yapisini kesfeder.
Kullanim:
  python inspect_checkout.py
"""
import json
import re
import urllib.parse
from datetime import date, timedelta
import monitor

CHECKOUT_STATE = urllib.parse.quote(json.dumps([
    "", {"children": [
        ["locale", "tk", "d", None],
        {"children": ["booking", {"children": ["checkout", {"children": ["__PAGE__", {}, None, "refetch", 0]}, None, None, 4]}, None, None, 12]},
        None, None, 8
    ]},
    None, None, 24
], separators=(",", ":")))


def find_first_available(opener):
    today = date.today()
    for offset in range(1, 15):
        d = str(today + timedelta(days=offset))
        print(f"Tarih kontrol ediliyor: {d} ...")
        res = monitor.check_tickets(opener, "17", "49", d, 1, 0)
        if res.get("is_login"):
            print("OTURUM KAPALI! Once monitor.py veya app.py ile giris yapin.")
            return None
        for t in res.get("trains", []):
            for w in t.get("wagons", []):
                if w.get("available") and w.get("href"):
                    print(f"Bulundu: {d} | Tren No{t['no']} | {w['class']} | {w['href']}")
                    return w["href"]
    print("Musait bilet bulunamadi.")
    return None


def main():
    opener = monitor.make_opener()
    if not monitor.load_cookies(opener._jar):
        print("session.json bulunamadi! Once monitor.py ile giris yapin.")
        return

    href = find_first_available(opener)
    if not href:
        return

    full_url = monitor.BASE + href
    seats_url = full_url + ("&step=seats" if "?" in full_url else "?step=seats")

    out = []
    out.append("=== URL: " + full_url)

    # 1. Normal HTML fetch
    html = monitor._get(opener, full_url)
    out.append(f"\n=== 1) CHECKOUT HTML len={len(html)} ===")
    if "LoginForm" in html or "Ulgama girmek" in html:
        out.append("LOGIN REDIRECT!")

    # Extract Next.js Flight __next_f payloads from HTML
    pushes = re.findall(r'self\.__next_f\.push\(\[1,"(.*?)"\]\)', html, re.DOTALL)
    out.append(f"__next_f pushes: {len(pushes)}")
    joined_push = "\n".join(pushes).encode("utf-8").decode("unicode_escape", errors="replace") if pushes else ""
    out.append(f"decoded pushes len={len(joined_push)}")

    # Search keywords in HTML / decoded pushes
    for kw in ("seat", "wagon", "train_wagon", "identityType", "birth_certificate", "passport", "outboundJourneys", "places", "occupied", "available"):
        matches = [m.start() for m in re.finditer(kw, html + "\n" + joined_push, re.I)]
        out.append(f"  kw '{kw}': {len(matches)} hits")
        if matches:
            src_txt = html + "\n" + joined_push
            pos = matches[0]
            out.append("    sample: " + repr(src_txt[max(0, pos-150):pos+300]))

    # 2. RSC refetch fetch
    h_rsc = monitor._hdr(referer=full_url, extra={
        "Accept": "*/*",
        "Cache-Control": "no-cache",
        "Sec-Fetch-Dest": "empty",
        "Sec-Fetch-Mode": "cors",
        "next-router-state-tree": CHECKOUT_STATE,
        "next-url": "/tk/booking/checkout",
        "rsc": "1",
    })
    import urllib.request
    req = urllib.request.Request(full_url, headers=h_rsc)
    with opener.open(req, timeout=15) as r:
        rsc_raw = r.read().decode("utf-8", errors="replace")
    out.append(f"\n=== 2) CHECKOUT RSC len={len(rsc_raw)} ===")
    for line in rsc_raw.splitlines():
        if any(k in line.lower() for k in ("seat", "wagon", "journey", "identity", "passenger", "455", "905")):
            out.append("  RSC LINE: " + line[:600])

    # 3. Also inspect chunks referenced in checkout HTML
    chunks = sorted(set(re.findall(r'/_next/static/chunks/[^"\']+\.js', html)))
    out.append(f"\n=== 3) CHUNKS ({len(chunks)}) ===")
    for ch in chunks:
        out.append("  " + ch)
        # Fetch small/medium page-specific chunks (skip giant framework chunks if needed)
        try:
            js = monitor._get(opener, monitor.BASE + ch)
            if any(k in js for k in ("identityType", "outboundJourneys", "train_wagon_id", "seat", "wagon")):
                out.append(f"    -> RELEVANT CHUNK ({len(js)} bytes)!")
                for pat in (r'[a-f0-9]{40,42}', r'identityType[^}]{0,300}', r'train_wagon_id[^}]{0,300}', r'/api/[^"\'`\s]+'):
                    hits = re.findall(pat, js)
                    if hits:
                        out.append(f"       {pat}: {hits[:10]}")
        except Exception as ex:
            out.append(f"    -> fetch err: {ex}")

    with open("checkout_debug.txt", "w", encoding="utf-8") as f:
        f.write("\n".join(out))

    # Save raw rsc & html too just in case
    with open("checkout_raw.rsc", "w", encoding="utf-8") as f:
        f.write(rsc_raw)

    print("TAMAM! Sonuclar checkout_debug.txt ve checkout_raw.rsc dosyasina yazildi.")
    print(f"RSC uzunlugu: {len(rsc_raw)} | HTML uzunlugu: {len(html)}")


if __name__ == "__main__":
    main()
