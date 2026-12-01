"""
railway.gov.tm – Telefon OTP Girisi + Bilet Izleyici
======================================================
Kullanim:
  python monitor.py --source 17 --destination 49 --date 2026-12-01
  python monitor.py --source 17 --destination 49 --date 2026-12-01 --interval 30 --debug
  python monitor.py --source 17 --destination 49 --date 2026-12-01 --relogin
  python monitor.py --source 17 --destination 49 --date 2026-12-01 --telegram-token TOKEN --telegram-chat CHATID

Istasyon IDleri:  17=Asgabat  49=Turkmenabat
"""

import argparse, http.cookiejar, json, os, re, ssl
import string, random, subprocess, time, urllib.parse, urllib.request
from datetime import datetime

# ── Terminal renkleri ─────────────────────────────────────────────────────────
E      = chr(27)
RED    = E + '[91m'
GREEN  = E + '[92m'
YELLOW = E + '[93m'
CYAN   = E + '[96m'
RESET  = E + '[0m'
BOLD   = E + '[1m'
DIM    = E + '[2m'

AMP  = chr(38)
BASE = 'https://railway.gov.tm'
SOLD = ['satyldy', 'ticket-x', 'lucide-ticket-x']

UA = ('Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/157.0.0.0 Mobile Safari/537.36')

# Next.js server action IDleri (HAR analizinden)
ACTION_SEND_PHONE      = '401a4c579932453c6b27db8010990a6a5ccf5f177a'
ACTION_VERIFY_OTP      = '6011f8f654eea408a4133bc1d8b5c2b0baa50a42a0'
ACTION_SAVE_PASSENGERS = '4040461268d86a5f84d28f0f53fbb1ee821f84e0b7'
ACTION_CREATE_BOOKING  = '40005915b00b1ff03b947184d934a64645d2c68c1e'
ACTION_LIST_TICKETS    = '40745eb41c919aedb4784e20cc8e429fe5a471184e'

LOGIN_STATE = (
    '%5B%22%22%2C%7B%22children%22%3A%5B%5B%22locale%22%2C%22tk%22%2C%22d%22%2Cnull%5D%2C'
    '%7B%22children%22%3A%5B%22login%22%2C%7B%22children%22%3A%5B%22__PAGE__%22%2C%7B%7D%2C'
    'null%2Cnull%2C0%5D%7D%2Cnull%2Cnull%2C0%5D%7D%2Cnull%2Cnull%2C0%5D%7D%2Cnull%2Cnull%2C16%5D'
)
BOOKING_STATE = (
    '%5B%22%22%2C%7B%22children%22%3A%5B%5B%22locale%22%2C%22tk%22%2C%22d'
    '%22%2Cnull%5D%2C%7B%22children%22%3A%5B%22booking%22%2C%7B%22children'
    '%22%3A%5B%22__PAGE__%22%2C%7B%7D%2Cnull%2C%22refetch%22%2C0%5D%7D%2C'
    'null%2Cnull%2C4%5D%7D%2Cnull%2Cnull%2C8%5D%7D%2Cnull%2Cnull%2C24%5D'
)
CHECKOUT_STATE = urllib.parse.quote(json.dumps([
    '', {'children': [
        ['locale', 'tk', 'd', None],
        {'children': ['booking', {'children': ['checkout', {'children': ['__PAGE__', {}, None, 'refetch', 0]}, None, None, 4]}, None, None, 12]},
        None, None, 8
    ]},
    None, None, 24
], separators=(',', ':')))
CHECKOUT_ACTION_STATE = urllib.parse.quote(json.dumps([
    '', {'children': [
        ['locale', 'tk', 'd', None],
        {'children': ['booking', {'children': ['checkout', {'children': ['__PAGE__', {}, None, None, 0]}, None, None, 4]}, None, None, 12]},
        None, None, 8
    ]},
    None, None, 24
], separators=(',', ':')))

ME_TICKETS_STATE = urllib.parse.quote(json.dumps([
    '', {'children': [
        ['locale', 'tk', 'd', None],
        {'children': ['me', {'children': ['tickets', {'children': ['__PAGE__', {}, None, None, 0]}, None, None, 4]}, None, None, 8]},
        None, None, 16
    ]},
    None, None, 24
], separators=(',', ':')))

COOKIE_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'session.json')

# ── HTTP yardimcilari ─────────────────────────────────────────────────────────

def _ssl():
    return ssl.create_default_context()

def make_opener():
    jar    = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(
        urllib.request.HTTPSHandler(context=_ssl()),
        urllib.request.HTTPCookieProcessor(jar),
    )
    opener._jar = jar
    return opener

def _hdr(referer=None, extra=None):
    h = {
        'User-Agent': UA,
        'Accept-Language': 'en-US,en;q=0.9',
        'Connection': 'keep-alive',
        'Host': 'railway.gov.tm',
        'Sec-Fetch-Site': 'same-origin',
        'sec-ch-ua': '"Not-A.Brand";v="99", "Google Chrome";v="157", "Chromium";v="157"',
        'sec-ch-ua-mobile': '?1',
        'sec-ch-ua-platform': '"Android"',
    }
    if referer:
        h['Referer'] = referer
        h['Origin']  = BASE
    if extra:
        h.update(extra)
    return h

def _get(opener, url, extra=None, timeout=15):
    h = _hdr(extra={'Accept': 'text/html,*/*', 'Sec-Fetch-Dest': 'document',
                    'Sec-Fetch-Mode': 'navigate'})
    if extra:
        h.update(extra)
    req = urllib.request.Request(url, headers=h)
    with opener.open(req, timeout=timeout) as r:
        return r.read().decode('utf-8', errors='replace')

def _action(opener, url, action_id, body, referer, state, timeout=15):
    data = json.dumps(body, ensure_ascii=False).encode('utf-8')
    h = _hdr(referer=referer, extra={
        'Accept': 'text/x-component',
        'Content-Type': 'text/plain;charset=UTF-8',
        'Content-Length': str(len(data)),
        'Sec-Fetch-Dest': 'empty',
        'Sec-Fetch-Mode': 'cors',
        'next-action': action_id,
        'next-router-state-tree': state,
    })
    req = urllib.request.Request(url, data=data, headers=h, method='POST')
    with opener.open(req, timeout=timeout) as r:
        return r.read().decode('utf-8', errors='replace')

def _rsc_get(opener, url, prev_ref=None, timeout=15):
    ref = prev_ref or BASE + '/'
    h = _hdr(referer=ref, extra={
        'Accept': '*/*',
        'Cache-Control': 'no-cache',
        'Pragma': 'no-cache',
        'Sec-Fetch-Dest': 'empty',
        'Sec-Fetch-Mode': 'cors',
        'next-router-state-tree': BOOKING_STATE,
        'next-url': '/tk/booking',
        'rsc': '1',
    })
    req = urllib.request.Request(url, headers=h)
    with opener.open(req, timeout=timeout) as r:
        return r.read().decode('utf-8', errors='replace')

# ── Cookie kaydet/yukle ───────────────────────────────────────────────────────

def save_cookies(jar):
    data = {c.name: {'value': c.value, 'domain': c.domain, 'path': c.path}
            for c in jar}
    with open(COOKIE_FILE, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=2)
    print(CYAN + '  Oturum kaydedildi: ' + COOKIE_FILE + RESET)

def load_cookies(jar):
    if not os.path.exists(COOKIE_FILE):
        return False
    try:
        data = json.load(open(COOKIE_FILE, encoding='utf-8'))
        if not data:
            return False
        for name, info in data.items():
            jar.set_cookie(http.cookiejar.Cookie(
                0, name, info['value'], None, False,
                info.get('domain', 'railway.gov.tm'), True, False,
                info.get('path', '/'), True, True, None, False, None, None, {}))
        return True
    except Exception:
        return False

# ── RSC PARSER: tren + bilet bilgisi ─────────────────────────────────────────

_DOLLAR = chr(36)


def _fix_encoding(s):
    """Chrome HAR mojibake'ini duzeltir (canli UTF-8 ise dokunmaz)."""
    if not isinstance(s, str):
        return s
    if any(ch in s for ch in ('Ã', 'Å', 'â')):
        for enc in ('cp1252', 'latin-1'):
            try:
                return s.encode(enc).decode('utf-8')
            except Exception:
                pass
    return s


def _parse_rsc_chunks(raw):
    """RSC satirlarini {chunk_id: json_obj} sozlugune cevirir."""
    chunks = {}
    for line in raw.splitlines():
        cid, sep, rest = line.partition(':')
        if cid and sep and rest and rest[0] in '[{':
            try:
                chunks[cid] = json.loads(rest)
            except Exception:
                pass
    return chunks


def _deref(node, chunks, seen=None):
    """Tek bir RSC chunk referansini ($Lxx / $xx) guvenli cozer."""
    if seen is None:
        seen = set()
    hops = 0
    while isinstance(node, str) and node.startswith(_DOLLAR) and hops < 12:
        rest = node[2:] if node.startswith(_DOLLAR + 'L') else node[1:]
        if rest and re.fullmatch(r'[0-9a-fA-F]+', rest) and rest in chunks and rest not in seen:
            seen = seen | {rest}
            node = chunks[rest]
            hops += 1
        else:
            break
    return node, seen


def _resolve_rsc(node, chunks, seen=None, chunk_hops=0):
    """RSC alt agacini dongusuz ve derinlik sinirina takilmadan cozer."""
    if seen is None:
        seen = set()
    if isinstance(node, str) and node.startswith(_DOLLAR):
        rest = node[2:] if node.startswith(_DOLLAR + 'L') else node[1:]
        if rest and re.fullmatch(r'[0-9a-fA-F]+', rest) and rest in chunks:
            if rest in seen or chunk_hops >= 15:
                return node
            return _resolve_rsc(chunks[rest], chunks, seen | {rest}, chunk_hops + 1)
        return node
    if isinstance(node, list):
        return [_resolve_rsc(x, chunks, seen, chunk_hops) for x in node]
    if isinstance(node, dict):
        return {
            k: _resolve_rsc(v, chunks, seen, chunk_hops)
            for k, v in node.items()
            if k not in ('iconNode', 'localeCookie')
        }
    return node


def _is_react_elem(node):
    return (isinstance(node, list) and len(node) >= 4
            and node[0] == _DOLLAR and isinstance(node[3], dict))


def _collect_strings(node, out):
    """Resolved RSC alt agacindan sadece gorunen metinleri sirayla toplar."""
    if isinstance(node, str):
        if not node.startswith(_DOLLAR) and not node.startswith('/_next'):
            out.append(_fix_encoding(node))
    elif _is_react_elem(node):
        # Tag (node[1]) ve key (node[2]) atlanir; sadece props['children'] gezilir
        props = node[3]
        if 'children' in props:
            _collect_strings(props['children'], out)
    elif isinstance(node, list):
        for x in node:
            _collect_strings(x, out)
    elif isinstance(node, dict):
        if 'children' in node:
            _collect_strings(node['children'], out)


def _find_train_container(node, chunks, seen=None):
    """Tren listesini tutan container div'i (mt-6 space-y-4) bulur."""
    node, seen = _deref(node, chunks, seen)
    if _is_react_elem(node):
        cls = node[3].get('className', '')
        if isinstance(cls, str) and 'mt-6' in cls and 'space-y-4' in cls:
            return node[3].get('children', [])
        return _find_train_container(node[3].get('children'), chunks, seen)
    if isinstance(node, list):
        for x in node:
            res = _find_train_container(x, chunks, seen)
            if res is not None:
                return res
    elif isinstance(node, dict):
        for k, v in node.items():
            if k in ('iconNode', 'localeCookie'):
                continue
            res = _find_train_container(v, chunks, seen)
            if res is not None:
                return res
    return None


def _find_train_cards(node, cards, seen_keys):
    """Resolved RSC agacinda tren kartlarini (data-slot='item') bulur."""
    if _is_react_elem(node):
        if node[1] == 'div' and node[3].get('data-slot') == 'item':
            k = str(node[2]) if node[2] is not None else str(len(cards))
            if k not in seen_keys:
                seen_keys.add(k)
                cards.append(node)
            return
        _find_train_cards(node[3].get('children'), cards, seen_keys)
    elif isinstance(node, list):
        for x in node:
            _find_train_cards(x, cards, seen_keys)
    elif isinstance(node, dict):
        for k, v in node.items():
            if k not in ('iconNode', 'localeCookie'):
                _find_train_cards(v, cards, seen_keys)


def _find_wagon_elements(node, out):
    """Tren karti icindeki vagon kutularini (flex-wrap gap-2 altindakiler) bulur."""
    if isinstance(node, list):
        if (len(node) >= 4 and node[0] == _DOLLAR and node[1] == 'div'
                and isinstance(node[3], dict)):
            cls = node[3].get('className', '')
            if isinstance(cls, str) and 'flex-wrap' in cls and 'gap-2' in cls and 'children' in node[3]:
                ch = node[3]['children']
                if isinstance(ch, list):
                    out.extend(ch)
                    return
        for x in node:
            _find_wagon_elements(x, out)
    elif isinstance(node, dict):
        for v in node.values():
            _find_wagon_elements(v, out)


def _find_hrefs(node, out):
    """Bir vagon ogesi icindeki checkout href'lerini bulur."""
    if isinstance(node, list):
        for x in node:
            _find_hrefs(x, out)
    elif isinstance(node, dict):
        href = node.get('href')
        if isinstance(href, str) and '/booking/checkout' in href:
            out.append(href)
        for k, v in node.items():
            if k != 'href':
                _find_hrefs(v, out)


def _parse_wagon_item(item, default_trip=''):
    """Tek bir vagon kutusunu (musait link veya 'Yer yok' div'i) cozumler."""
    if not isinstance(item, list) or len(item) < 4 or not isinstance(item[3], dict):
        return None
    wagon_key = str(item[2]) if item[2] is not None else '?'
    texts = []
    _collect_strings(item[3].get('children'), texts)
    texts = [t.strip() for t in texts if t and t.strip()]

    hrefs = []
    _find_hrefs(item, hrefs)

    price = None
    wclass = None
    is_no_seat = False
    for t in texts:
        tl = t.lower()
        if re.fullmatch(r'\d+[,\.]\d+', t):
            price = t
        elif t in ('m.', 'm', 'TMT'):
            continue
        elif re.search(r'(?:ýer|yer)\s*(?:ýok|yok)|er\s*ýok|satyldy|ýerler', tl):
            is_no_seat = True
        elif 'ok' in tl and len(tl) < 12 and 'kupe' not in tl and 'plaskart' not in tl:
            is_no_seat = True
        else:
            wclass = t

    if hrefs:
        href = hrefs[0]
        m_trip = re.search(r'[?&]trip=(\d+)', href)
        m_wag  = re.search(r'[?&]wagon=(\d+)', href)
        return {
            'available': True,
            'trip':      m_trip.group(1) if m_trip else default_trip,
            'wagon':     m_wag.group(1) if m_wag else wagon_key,
            'class':     wclass or ('Vagon#' + wagon_key),
            'price':     price or '?',
            'status':    'var',
            'href':      href,
        }

    if is_no_seat or wclass:
        return {
            'available': False,
            'trip':      default_trip,
            'wagon':     wagon_key,
            'class':     wclass or ('Vagon#' + wagon_key),
            'price':     None,
            'status':    'Yer yok',
            'href':      None,
        }
    return None


def _parse_train_card(card):
    """Tek bir tren kartini dict olarak cozumler."""
    trip_key = str(card[2]) if len(card) > 2 and card[2] is not None else ''
    children = card[3].get('children', []) if len(card) > 3 and isinstance(card[3], dict) else []

    texts = []
    _collect_strings(children, texts)
    clean_texts = [t.strip() for t in texts if t and t.strip()]

    # Tren no: '№' isaretinden hemen sonraki sayi veya metin icinde №NN
    train_no = '?'
    for idx, t in enumerate(clean_texts):
        if t in ('№', 'No', 'N°') and idx + 1 < len(clean_texts) and clean_texts[idx + 1].isdigit():
            train_no = clean_texts[idx + 1]
            break
        m_no = re.search(r'(?:№|No\.?)\s*(\d+)', t)
        if m_no:
            train_no = m_no.group(1)
            break

    # Tren tipi (ilk metin, ornek: 'Tiz otly')
    train_name = 'Otly'
    for t in clean_texts:
        if any(w in t.lower() for w in ('otly', 'poezd', 'ekspress', 'tren')):
            train_name = t
            break

    # Saatler (HH:MM) ve +1 gun bilgisi
    times = [t for t in clean_texts if re.fullmatch(r'\d{1,2}:\d{2}', t)]
    dep = times[0] if len(times) > 0 else '?'
    arr = times[1] if len(times) > 1 else '?'
    if arr != '?' and '+1' in clean_texts:
        arr += '+1'

    # Yol suresi
    dur = '?'
    for t in clean_texts:
        if re.search(r'\d+\s*(?:sag|min|saat|dk)', t, re.I):
            dur = t
            break

    # Vagon ogeleri
    wagon_elems = []
    _find_wagon_elements(children, wagon_elems)
    wagons = []
    for we in wagon_elems:
        parsed = _parse_wagon_item(we, default_trip=trip_key)
        if parsed:
            wagons.append(parsed)

    avail_wagons = [w for w in wagons if w['available']]
    sold_text = any(
        'satyldy' in t.lower() or 'ýer ýok' in t.lower() or 'yer yok' in t.lower()
        for t in clean_texts
    )
    all_sold_out = (not avail_wagons) and (sold_text or bool(wagons) or 'ticket-x' in json.dumps(children))

    return {
        'trip':     trip_key,
        'name':     train_name,
        'no':       train_no,
        'dep':      dep,
        'arr':      arr,
        'dur':      dur,
        'sold_out': all_sold_out and not avail_wagons,
        'wagons':   wagons,
    }


def parse_trains(raw):
    """
    RSC yanitindan tren listesi ve her trenin tum vagon durumlarini cikarir.
    """
    chunks = _parse_rsc_chunks(raw)
    cards = []
    seen_keys = set()

    # 1) Once tren listesi container'ini ('mt-6 space-y-4') bul
    container = None
    if '0' in chunks:
        container = _find_train_container(chunks['0'], chunks)
    if container is None:
        for obj in chunks.values():
            container = _find_train_container(obj, chunks)
            if container is not None:
                break

    if container is not None:
        resolved = _resolve_rsc(container, chunks)
        _find_train_cards(resolved, cards, seen_keys)

    # 2) Fallback: eger container bulunamadiysa tum chunk'larda ara
    if not cards:
        for root_k in ('0', 'e', 'a'):
            if root_k in chunks:
                resolved = _resolve_rsc(chunks[root_k], chunks)
                _find_train_cards(resolved, cards, seen_keys)
                if cards:
                    break
    if not cards:
        for obj in chunks.values():
            resolved = _resolve_rsc(obj, chunks)
            _find_train_cards(resolved, cards, seen_keys)

    trains = [_parse_train_card(c) for c in cards]
    return trains, {}


def format_train_block(train, url_base=''):
    """Tek bir treni tum vagon siniflariyla renkli terminal blogu olarak formatlar."""
    name = train.get('name') or 'Tiz otly'
    no   = train['no']
    dep  = train['dep']
    arr  = train['arr']
    dur  = train['dur']

    header = (BOLD + name + ' №' + no + RESET + '  '
              + CYAN + dep + RESET + ' → ' + CYAN + arr + RESET
              + DIM + '  (' + dur + ')' + RESET)

    wagons = train.get('wagons', [])
    if not wagons:
        return header + '\n    ' + RED + '✗ Ahli yerler satyldy' + RESET

    lines = [header]
    for w in wagons:
        cls = w['class']
        if w['available']:
            price = w['price']
            price_str = (price + ' m.') if price and price != '?' else ''
            lines.append('    ' + GREEN + '✓ ' + BOLD + f'{cls:<10}' + RESET
                         + '  ' + YELLOW + f'{price_str:<8}' + RESET
                         + DIM + '  wagon#' + w['wagon'] + RESET)
        else:
            lines.append('    ' + RED + '✗ ' + f'{cls:<10}' + RESET
                         + '  ' + DIM + 'Yer yok   wagon#' + w['wagon'] + RESET)
    return '\n'.join(lines)


def check_tickets(opener, src, dst, date, adult, child, prev_date=None, debug=False):
    p = dict(source=src, destination=dst, adult=str(adult),
             child=str(child), date=date)
    rsc_url = (BASE + '/booking?' + urllib.parse.urlencode(p)
               + AMP + '_rsc='
               + ''.join(random.choices(string.ascii_letters + string.digits, k=16)))
    plain_url = BASE + '/booking?' + urllib.parse.urlencode(p)
    if prev_date:
        ref = (BASE + '/booking?' + urllib.parse.urlencode(
               dict(source=src, destination=dst, adult=str(adult),
                    child=str(child), date=prev_date)))
    else:
        ref = BASE + '/'
    try:
        raw = _rsc_get(opener, rsc_url, prev_ref=ref)
    except Exception as ex:
        return dict(ok=False, available=False, sold_out=False, is_login=False,
                    trains=[], raw_len=0, error=str(ex), plain_url=plain_url)

    is_login = 'LoginForm' in raw or 'Ulgama girmek' in raw

    # Ham checkout link kontrolu (fallback)
    pat1 = re.compile(r'/booking/checkout[?]trip=(\d+)' + AMP + r'wagon=(\d+)')
    pat2 = re.compile(r'/booking/checkout[?]trip=(\d+)' + AMP + r'amp;wagon=(\d+)')
    has_links = bool(pat1.search(raw) or pat2.search(raw))

    trains = []
    if len(raw) > 5000:
        trains, _ = parse_trains(raw)

    if trains:
        available = any(any(w['available'] for w in t['wagons']) for t in trains)
    else:
        available = has_links

    sold_out = (not available) and (
        bool(re.search(r'satyldy|ticket-x', raw, re.I)) or bool(trains) or len(raw) > 5000
    )

    return dict(ok=True, available=available, sold_out=sold_out, is_login=is_login,
                trains=trains, raw_len=len(raw), error=None, plain_url=plain_url)


# ── CHECKOUT: vagon & koltuk haritasi + yolcu kaydetme ────────────────────────

def _find_checkout_props(node):
    """Checkout RSC payload'i icinden 'legs' ve 'train_wagons' iceren props sozlugunu bulur."""
    if isinstance(node, dict):
        if 'legs' in node and isinstance(node['legs'], list):
            return node
        for v in node.values():
            res = _find_checkout_props(v)
            if res is not None:
                return res
    elif isinstance(node, list):
        for item in node:
            res = _find_checkout_props(item)
            if res is not None:
                return res
    return None


def _parse_extras(pricing):
    """
    pricing['optional'] listesinden extras seceneklerini ve fiyatlarini cikarir.
    Dondurur:
    {
      'bedding': {'key':'bedding_type','default':'bedding','options':[
          {'value':'bedding','title':'Ýapynja','amount':5},
          {'value':'one_time_bedding','title':'Bir gezeklik ýapynja','amount':13},
      ]},
      'media_wifi': {'key':'has_media_wifi','default':True,'amount_yes':5,'amount_no':0},
      'hygienic':   {'key':'has_hygienic_supplies','default':False,'amount_yes':9,'amount_no':0},
    }
    """
    result = {}
    for item in (pricing.get('optional') or []):
        key = item.get('key', '')
        opts = item.get('options', [])
        if key == 'bedding_type':
            result['bedding'] = {
                'key': 'bedding_type',
                'title': _fix_encoding(item.get('title', 'Yatak')),
                'default': item.get('default_value', 'bedding'),
                'options': [
                    {
                        'value': o.get('value', ''),
                        'title': _fix_encoding(o.get('title', '')),
                        'amount': o.get('amount', 0),
                    }
                    for o in opts
                ],
            }
        elif key == 'has_media_wifi':
            yes = next((o for o in opts if o.get('value') is True), {})
            no  = next((o for o in opts if o.get('value') is False), {})
            result['media_wifi'] = {
                'key': 'has_media_wifi',
                'title': _fix_encoding(item.get('title', 'Media/Wi-Fi')),
                'default': bool(item.get('default_value', True)),
                'amount_yes': yes.get('amount', 0),
                'amount_no':  no.get('amount', 0),
            }
        elif key == 'has_hygienic_supplies':
            yes = next((o for o in opts if o.get('value') is True), {})
            no  = next((o for o in opts if o.get('value') is False), {})
            result['hygienic'] = {
                'key': 'has_hygienic_supplies',
                'title': _fix_encoding(item.get('title', 'Hijyen seti')),
                'default': bool(item.get('default_value', False)),
                'amount_yes': yes.get('amount', 0),
                'amount_no':  no.get('amount', 0),
            }
    return result


def parse_checkout_rsc(raw):
    """
    /booking/checkout RSC yanitindan tum vagonlari, koltuk numaralarini
    (available/occupied, level) ve kayitli yolculari cikarir.
    """
    chunks = _parse_rsc_chunks(raw)
    props = None
    for obj in chunks.values():
        props = _find_checkout_props(obj)
        if props is not None:
            break

    if not props or not props.get('legs'):
        return {
            'ok': False,
            'error': 'Koltuk verisi bulunamadi',
            'wagons': [],
            'total_available': 0,
            'saved_passengers': [],
        }

    leg = props['legs'][0]
    trip = leg.get('trip', {})
    journeys = trip.get('journeys', [])
    if not journeys:
        return {
            'ok': False,
            'error': 'Sefer bilgisi bos',
            'wagons': [],
            'total_available': 0,
            'saved_passengers': props.get('savedPassengers', []),
        }

    j = journeys[0]
    wagons_out = []
    total_avail = 0
    for w in j.get('train_wagons', []):
        seats = w.get('seats', [])
        avail_cnt = sum(1 for s in seats if s.get('available'))
        total_avail += avail_cnt
        wagons_out.append({
            'id': w.get('id'),
            'number': w.get('number'),
            'wagon_type_id': w.get('wagon_type_id'),
            'wagon_type_title': w.get('wagon_type_title', ''),
            'layout_map': w.get('layout_map', ''),
            'total_seats': len(seats),
            'available_count': avail_cnt,
            'seats': [
                {
                    'id': s.get('id'),
                    'label': str(s.get('label', '')),
                    'level': str(s.get('level', '1')),
                    'available': bool(s.get('available')),
                }
                for s in seats
            ],
        })

    return {
        'ok': True,
        'error': None,
        'trip_id': trip.get('trip_id'),
        'journey_id': j.get('id'),
        'source': j.get('source', ''),
        'destination': j.get('destination', ''),
        'departure_time': j.get('departure_time', ''),
        'arrival_time': j.get('arrival_time', ''),
        'travel_time': j.get('travel_time'),
        'train_run_number': j.get('train_run_number', ''),
        'service_type_title': j.get('service_type_title', ''),
        'wagons': wagons_out,
        'total_available': total_avail,
        'saved_passengers': props.get('savedPassengers', []),
        'default_phone': props.get('defaultPhoneDigits', ''),
        'default_email': props.get('defaultEmail', ''),
        'extras': _parse_extras(leg.get('pricing', {})),
    }


def fetch_checkout_details(opener, checkout_href):
    """/booking/checkout RSC endpoint'inden vagon ve koltuk detaylarini ceker."""
    if not checkout_href.startswith('http'):
        url = BASE + (checkout_href if checkout_href.startswith('/') else '/' + checkout_href)
    else:
        url = checkout_href

    hdrs = _hdr(referer=url, extra={
        'Accept': '*/*',
        'Cache-Control': 'no-cache',
        'Pragma': 'no-cache',
        'Sec-Fetch-Dest': 'empty',
        'Sec-Fetch-Mode': 'cors',
        'next-router-state-tree': CHECKOUT_STATE,
        'next-url': '/tk/booking/checkout',
        'rsc': '1',
    })
    try:
        req = urllib.request.Request(url, headers=hdrs)
        with opener.open(req, timeout=15) as r:
            raw = r.read().decode('utf-8', errors='replace')
    except Exception as ex:
        return {'ok': False, 'is_login': False, 'error': str(ex), 'wagons': [], 'total_available': 0}

    if 'LoginForm' in raw or 'Ulgama girmek' in raw:
        return {'ok': False, 'is_login': True, 'error': 'Oturum kapali', 'wagons': [], 'total_available': 0}

    res = parse_checkout_rsc(raw)
    res['is_login'] = False
    return res


def save_passenger_remote(opener, checkout_href, passenger):
    """Yolcu bilgisini site hesabina ('Yatda sakla') kaydeder."""
    if not checkout_href.startswith('http'):
        url = BASE + (checkout_href if checkout_href.startswith('/') else '/' + checkout_href)
    else:
        url = checkout_href
    if 'step=seats' not in url:
        url = url + ('&step=seats' if '?' in url else '?step=seats')

    payload = [[{
        'name': passenger.get('name', '').strip(),
        'surname': passenger.get('surname', '').strip(),
        'dob': passenger.get('dob', '').strip(),
        'gender': passenger.get('gender', 'male'),
        'identityType': passenger.get('identityType', 'passport'),
        'identityPrefix': passenger.get('identityPrefix', '').strip(),
        'identityNumber': passenger.get('identityNumber', '').strip(),
    }]]
    resp = _action(opener, url, ACTION_SAVE_PASSENGERS, payload, url, CHECKOUT_ACTION_STATE)
    return {'ok': ('imported' in resp or '"ok":true' in resp), 'raw': resp[:300]}


def parse_create_booking_rsc(raw):
    """Rezervasyon Server Action yanitindan bookingNumber ve formUrl cikarir."""
    chunks = _parse_rsc_chunks(raw)
    for obj in chunks.values():
        if isinstance(obj, dict) and 'ok' in obj:
            if obj.get('ok'):
                data = obj.get('data') or {}
                form_url = data.get('formUrl', '')
                m_order = re.search(r'[?&]mdOrder=([^&]+)', form_url)
                pay_url = (BASE + '/booking/pay?mdOrder=' + m_order.group(1) + '&bank=altyn') if m_order else ''
                return {
                    'ok': True,
                    'bookingNumber': data.get('bookingNumber', ''),
                    'formUrl': form_url,
                    'payUrl': pay_url,
                    'customPage': bool(data.get('customPage', True)),
                    'error': None,
                }
            return {
                'ok': False,
                'error': obj.get('error') or obj.get('message') or str(obj),
            }
    if 'LoginForm' in raw or 'Ulgama girmek' in raw:
        return {'ok': False, 'is_login': True, 'error': 'Oturum kapali'}
    return {'ok': False, 'error': 'Rezervasyon yaniti cozumlenemedi: ' + raw[:200]}


def create_booking_remote(
    opener,
    checkout_href,
    passenger,
    phone_digits,
    email,
    journey_id,
    trip_id,
    seat_id,
    train_wagon_id,
    wagon_type_id,
    bedding_type='bedding',
    has_media_wifi=True,
    has_hygienic_supplies=False,
):
    """
    Secilen koltuk ve yolcu bilgisiyle resmi rezervasyon olusturur ve
    dogrudan banka odeme linkini (formUrl / mpi.gov.tm) dondurur.
    """
    if not checkout_href.startswith('http'):
        url = BASE + (checkout_href if checkout_href.startswith('/') else '/' + checkout_href)
    else:
        url = checkout_href
    if 'step=seats' not in url:
        url = url + ('&step=seats' if '?' in url else '?step=seats')

    digits = re.sub(r'[^\d]', '', str(phone_digits or ''))
    if digits.startswith('00993'):
        digits = digits[5:]
    elif digits.startswith('993'):
        digits = digits[3:]

    payload = [{
        'passengers': [{
            'name': passenger.get('name', '').strip(),
            'surname': passenger.get('surname', '').strip(),
            'dob': passenger.get('dob', '').strip(),
            'gender': passenger.get('gender', 'male'),
            'tariff': passenger.get('tariff', 'adult'),
            'identityType': passenger.get('identityType', 'passport'),
            'identityPrefix': passenger.get('identityPrefix', '').strip(),
            'identityNumber': passenger.get('identityNumber', '').strip(),
        }],
        'contact': {
            'phoneDigits': digits,
            'email': (email or '').strip(),
        },
        'outboundJourneys': [{
            'id': int(journey_id),
            'tripId': int(trip_id),
            'seats': [{
                'id': int(seat_id),
                'train_wagon_id': int(train_wagon_id),
            }],
        }],
        'inboundJourneys': _DOLLAR + 'undefined',
        'wagonTypeId': int(wagon_type_id),
        'apiClient': 'web',
        'outboundExtras': {
            'beddingType': bedding_type or 'bedding',
            'hasMediaWifi': bool(has_media_wifi),
            'hasHygienicSupplies': bool(has_hygienic_supplies),
        },
        'inboundExtras': _DOLLAR + 'undefined',
    }]

    resp = _action(opener, url, ACTION_CREATE_BOOKING, payload, url, CHECKOUT_ACTION_STATE)
    return parse_create_booking_rsc(resp)


# ── BİLETLERİM (me/tickets) ───────────────────────────────────────────────────

def parse_my_tickets_rsc(raw):
    """
    POST /me/tickets Server Action yanitini parse eder.
    Cevap: {"ok":true,"data":[{...}, ...]}
    Her bilet objesi: id, bookingNumber, status, departure, arrival,
                      departureDate, arrivalDate, trainNumber, wagon,
                      seat, price, currency, passenger, ...
    """
    chunks = _parse_rsc_chunks(raw)
    for obj in chunks.values():
        if isinstance(obj, dict) and 'ok' in obj:
            if obj.get('ok'):
                data = obj.get('data') or []
                tickets = []
                for t in (data if isinstance(data, list) else []):
                    # Normalize / guvenli alan cekimi
                    dep = t.get('departure') or t.get('departureStation') or ''
                    arr = t.get('arrival') or t.get('arrivalStation') or ''
                    # Bazi alanlarin adi farkli olabilir, hepsini tut
                    tickets.append({
                        'id':              t.get('id', ''),
                        'bookingNumber':   t.get('bookingNumber', t.get('number', '')),
                        'status':          t.get('status', ''),
                        'departure':       _fix_encoding(str(dep)),
                        'arrival':         _fix_encoding(str(arr)),
                        'departureDate':   t.get('departureDate', t.get('date', '')),
                        'arrivalDate':     t.get('arrivalDate', ''),
                        'trainNumber':     t.get('trainNumber', t.get('train', '')),
                        'wagon':           t.get('wagon', t.get('wagonNumber', '')),
                        'seat':            t.get('seat', t.get('seatNumber', '')),
                        'price':           t.get('price', ''),
                        'currency':        t.get('currency', 'TMT'),
                        'passenger':       _fix_encoding(
                            (t.get('passenger') or {}).get('fullName', '')
                            or t.get('passengerName', '')
                        ),
                        '_raw': t,
                    })
                return {'ok': True, 'tickets': tickets, 'total': len(tickets)}
            return {'ok': False, 'error': obj.get('error') or str(obj)}
    if 'LoginForm' in raw or 'Ulgama girmek' in raw:
        return {'ok': False, 'is_login': True, 'error': 'Oturum kapali'}
    return {'ok': False, 'error': 'Bilet listesi cozumlenemedi: ' + raw[:200]}


def fetch_my_tickets(opener, offset=0, limit=50):
    """
    Kullanicinin satin aldigi biletleri /me/tickets Server Action ile ceker.
    Dondurur: {'ok': True, 'tickets': [...], 'total': N}
    Her bilet: id, bookingNumber, status, departure, arrival,
               departureDate, arrivalDate, trainNumber, wagon, seat,
               price, currency, passenger
    """
    url = BASE + '/me/tickets'
    payload = [{'offset': int(offset), 'limit': int(limit)}]
    resp = _action(opener, url, ACTION_LIST_TICKETS, payload,
                   BASE + '/me/tickets', ME_TICKETS_STATE)
    return parse_my_tickets_rsc(resp)


# ── LOGIN ─────────────────────────────────────────────────────────────────────

def login_flow(opener, next_path, debug=False):
    sep = '-' * 56
    print()
    print(BOLD + CYAN + sep + RESET)
    print(BOLD + '  Oturum Acma  (railway.gov.tm)' + RESET)
    print(CYAN + sep + RESET)
    print()

    login_url = BASE + '/login?next=' + urllib.parse.quote(next_path, safe='')
    referer   = login_url

    raw_phone = input(BOLD + '  Telefon numaranizi girin (orn: 65123456): ' + RESET).strip()
    if not raw_phone:
        return False
    phone = re.sub(r'[^\d]', '', raw_phone)
    if phone.startswith('00993'):
        phone = phone[5:]
    elif phone.startswith('993'):
        phone = phone[3:]

    print()
    print('  [1/3] SMS kodu isteniyor (' + phone + ') ...')
    try:
        r1 = _action(opener, login_url, ACTION_SEND_PHONE, [phone], referer, LOGIN_STATE)
        if debug:
            print('  SMS yanit: ' + r1[:120])
        print(GREEN + '  SMS gonderildi!' + RESET)
    except Exception as ex:
        print(YELLOW + '  Uyari: ' + str(ex) + RESET)
        print(YELLOW + '  SMS yine de geldiyse devam edin.' + RESET)

    print()
    otp = re.sub(r'[^\d]', '',
                 input(BOLD + '  Telefonunuza gelen 6 haneli kodu girin: ' + RESET).strip())
    if not otp:
        return False

    print()
    print('  [2/3] Kod dogrulaniyor...')
    try:
        r2 = _action(opener, login_url, ACTION_VERIFY_OTP, [phone, otp], referer, LOGIN_STATE)
        if debug:
            print('  OTP yanit uzunlugu: ' + str(len(r2)))
    except Exception as ex:
        print(RED + '  Hata: ' + str(ex) + RESET)
        return False

    print('  [3/3] Giris kontrol ediliyor...')
    if len(r2) > 5000:
        print(GREEN + BOLD + '  Giris BASARILI!' + RESET)
        save_cookies(opener._jar)
        return True
    else:
        # Hizli kontrol
        try:
            test = _get(opener, BASE + '/booking?source=17' + AMP
                        + 'destination=49' + AMP + 'adult=1' + AMP
                        + 'child=0' + AMP + 'date=2026-12-01')
            if 'LoginForm' in test or 'Ulgama girmek' in test:
                print(RED + '  Giris basarisiz (hala login sayfasi).' + RESET)
                return False
        except Exception:
            pass
        print(GREEN + BOLD + '  Giris BASARILI!' + RESET)
        save_cookies(opener._jar)
        return True


# ── BILDIRIM ─────────────────────────────────────────────────────────────────

def beep(n=3):
    for _ in range(n):
        try:
            import winsound
            winsound.MessageBeep(winsound.MB_ICONEXCLAMATION)
            time.sleep(0.4)
        except Exception:
            print(chr(7), end='', flush=True)

def notify_win(title, msg):
    try:
        q  = chr(39)
        js = ('javascript:var sh=new ActiveXObject(' + q + 'WScript.Shell' + q + ');'
              'sh.Popup(' + q + msg[:80].replace(q, '') + q
              + ',10,' + q + title + q + ',64);window.close()')
        subprocess.Popen(['mshta', js])
    except Exception:
        pass

def tg_send(token, chat, text):
    if not token or not chat:
        return
    try:
        api = 'https://api.telegram.org/bot' + token + '/sendMessage'
        d   = urllib.parse.urlencode(
            {'chat_id': chat, 'text': text, 'parse_mode': 'HTML'}).encode()
        urllib.request.urlopen(
            urllib.request.Request(api, data=d, method='POST'), timeout=10)
    except Exception as ex:
        print('  [tg] ' + str(ex))


SMS_CONFIG_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sms_config.json')


def default_sms_config():
    return {
        'enabled': False,
        'mode': 'android_gateway',   # android_gateway | gsm_modem | webhook
        'phone': '',                 # +99365XXXXXX
        'gateway_url': 'http://192.168.1.100:8082',
        'gateway_token': '',
        'com_port': 'COM3',
        'baudrate': 115200,
        'webhook_url': '',           # Ornek: https://api.ornek.com/sms?to={phone}&text={message}
        'webhook_method': 'POST',
    }


def load_sms_config():
    cfg = default_sms_config()
    if os.path.exists(SMS_CONFIG_FILE):
        try:
            with open(SMS_CONFIG_FILE, encoding='utf-8') as f:
                data = json.load(f)
            if isinstance(data, dict):
                cfg.update(data)
        except Exception:
            pass
    return cfg


def save_sms_config(cfg):
    base = default_sms_config()
    base.update(cfg or {})
    with open(SMS_CONFIG_FILE, 'w', encoding='utf-8') as f:
        json.dump(base, f, ensure_ascii=False, indent=2)
    return base


def normalize_tm_phone(raw_phone):
    """Telefon numarasini +993XXXXXXXX formatina cevirir."""
    digits = re.sub(r'[^\d]', '', str(raw_phone or ''))
    if not digits:
        return ''
    if digits.startswith('00993'):
        digits = digits[2:]
    elif digits.startswith('993'):
        pass
    elif digits.startswith('8') and len(digits) == 9:
        digits = '993' + digits[1:]
    elif len(digits) == 8:
        digits = '993' + digits
    return '+' + digits


def _ascii_gsm(text):
    """Turkmen/Turkce karakterleri GSM-7 guvenli ASCII'ye cevirir."""
    tr = str.maketrans({
        'ä': 'a', 'Ä': 'A', 'ç': 'c', 'Ç': 'C', 'ğ': 'g', 'Ğ': 'G',
        'ı': 'i', 'İ': 'I', 'ň': 'n', 'Ň': 'N', 'ö': 'o', 'Ö': 'O',
        'ş': 's', 'Ş': 'S', 'ü': 'u', 'Ü': 'U', 'ý': 'y', 'Ý': 'Y',
        'ž': 'z', 'Ž': 'Z', '№': 'No', '→': '->', '✓': '+', '✗': 'x',
    })
    cleaned = str(text or '').translate(tr)
    return cleaned.encode('ascii', errors='ignore').decode('ascii')[:160]


def list_com_ports():
    """Windows / pyserial uzerinden mevcut COM portlarini listeler."""
    ports = []
    try:
        import serial.tools.list_ports
        for p in serial.tools.list_ports.comports():
            ports.append({'port': p.device, 'desc': p.description or p.device})
        if ports:
            return ports
    except Exception:
        pass
    try:
        res = subprocess.run(
            ['powershell', '-NoProfile', '-Command',
             '[System.IO.Ports.SerialPort]::GetPortNames() -join ","'],
            capture_output=True, text=True, timeout=5
        )
        for name in res.stdout.strip().split(','):
            name = name.strip()
            if name:
                ports.append({'port': name, 'desc': name})
    except Exception:
        pass
    return ports


def send_sms_android_gateway(phone, text, gateway_url, token=''):
    """
    Ayni agdaki Android telefonda calisan SMS Gateway (ornek: Traccar SMS Gateway)
    uzerinden internetsiz hedef telefona gercek GSM SMS gonderir.
    """
    url = (gateway_url or '').strip()
    if not url:
        return {'ok': False, 'error': 'Android Gateway URL bos'}
    if not url.startswith('http://') and not url.startswith('https://'):
        url = 'http://' + url

    payload = json.dumps({'to': phone, 'message': text}, ensure_ascii=False).encode('utf-8')
    hdrs = {'Content-Type': 'application/json', 'Accept': 'application/json'}
    if token:
        hdrs['Authorization'] = token.strip()

    try:
        req = urllib.request.Request(url, data=payload, headers=hdrs, method='POST')
        with urllib.request.urlopen(req, timeout=12) as r:
            body = r.read().decode('utf-8', errors='replace')
        return {'ok': True, 'detail': body[:200] or 'Gateway kabul etti'}
    except Exception as ex:
        return {'ok': False, 'error': 'Android Gateway hatasi: ' + str(ex)}


def send_sms_gsm_modem(phone, text, com_port='COM3', baudrate=115200):
    """
    PC'ye takili SIM kartli USB 3G/4G GSM modem uzerinden AT komutlariyla
    gercek GSM SMS gonderir (pyserial veya Windows .NET SerialPort).
    """
    safe_phone = re.sub(r'[^+\d]', '', phone)
    safe_msg = _ascii_gsm(text)
    if not safe_phone or not safe_msg:
        return {'ok': False, 'error': 'Gecersiz telefon veya mesaj'}

    try:
        import serial
        with serial.Serial(com_port, int(baudrate), timeout=5) as ser:
            ser.write(b'AT\r')
            time.sleep(0.3)
            ser.write(b'AT+CMGF=1\r')
            time.sleep(0.4)
            ser.write(('AT+CMGS="' + safe_phone + '"\r').encode('ascii'))
            time.sleep(0.5)
            ser.write(safe_msg.encode('ascii') + b'\x1a')
            time.sleep(2.0)
            resp = ser.read_all().decode('ascii', errors='replace')
            if 'ERROR' in resp:
                return {'ok': False, 'error': 'Modem hatasi: ' + resp.strip()}
            return {'ok': True, 'detail': 'Modem SMS gonderdi (' + com_port + ')'}
    except ImportError:
        pass
    except Exception as ex:
        return {'ok': False, 'error': 'Serial port hatasi: ' + str(ex)}

    # Windows yerlesik .NET SerialPort yedegi (ek paket gerektirmez)
    ps_script = (
        '$p = New-Object System.IO.Ports.SerialPort $env:SMS_PORT,([int]$env:SMS_BAUD),"None",8,"One";'
        '$p.ReadTimeout = 3000; $p.WriteTimeout = 3000;'
        '$p.Open();'
        '$p.Write("AT`r"); Start-Sleep -Milliseconds 300;'
        '$p.Write("AT+CMGF=1`r"); Start-Sleep -Milliseconds 400;'
        '$p.Write("AT+CMGS=`"" + $env:SMS_TO + "`"`r"); Start-Sleep -Milliseconds 500;'
        '$p.Write($env:SMS_BODY + [char]26); Start-Sleep -Milliseconds 1800;'
        '$out = $p.ReadExisting(); $p.Close(); Write-Output $out'
    )
    env = os.environ.copy()
    env['SMS_PORT'] = str(com_port)
    env['SMS_BAUD'] = str(int(baudrate))
    env['SMS_TO'] = safe_phone
    env['SMS_BODY'] = safe_msg
    try:
        res = subprocess.run(
            ['powershell', '-NoProfile', '-Command', ps_script],
            env=env, capture_output=True, text=True, timeout=15
        )
        out = (res.stdout or '') + (res.stderr or '')
        if res.returncode != 0 or 'ERROR' in out:
            return {'ok': False, 'error': (out.strip() or 'COM port acilamadi')}
        return {'ok': True, 'detail': 'GSM Modem SMS gonderdi (' + com_port + ')'}
    except Exception as ex:
        return {'ok': False, 'error': 'GSM Modem hatasi: ' + str(ex)}


def send_sms_webhook(phone, text, webhook_url, method='POST', token=''):
    """Ozel HTTP SMS API / Webhook uzerinden SMS gonderir."""
    raw_url = (webhook_url or '').strip()
    if not raw_url:
        return {'ok': False, 'error': 'Webhook URL bos'}

    if '{phone}' in raw_url or '{message}' in raw_url:
        url = (raw_url
               .replace('{phone}', urllib.parse.quote(phone, safe=''))
               .replace('{message}', urllib.parse.quote(text, safe='')))
        body = None
        hdrs = {}
    else:
        url = raw_url
        body = json.dumps({'to': phone, 'phone': phone, 'message': text, 'text': text}, ensure_ascii=False).encode('utf-8')
        hdrs = {'Content-Type': 'application/json'}

    if token:
        hdrs['Authorization'] = token.strip()

    try:
        m = 'GET' if str(method).upper() == 'GET' or body is None else 'POST'
        req = urllib.request.Request(url, data=body, headers=hdrs, method=m)
        with urllib.request.urlopen(req, timeout=12) as r:
            resp = r.read().decode('utf-8', errors='replace')
        return {'ok': True, 'detail': resp[:200] or 'Webhook gonderildi'}
    except Exception as ex:
        return {'ok': False, 'error': 'Webhook hatasi: ' + str(ex)}


def send_sms(cfg, text):
    """Yapilandirilmis yonteme gore gercek SMS gonderir."""
    if not cfg or not cfg.get('phone'):
        return {'ok': False, 'error': 'Alici telefon numarasi bos'}
    phone = normalize_tm_phone(cfg['phone'])
    mode = cfg.get('mode', 'android_gateway')
    if mode == 'android_gateway':
        return send_sms_android_gateway(phone, text, cfg.get('gateway_url', ''), cfg.get('gateway_token', ''))
    if mode == 'gsm_modem':
        return send_sms_gsm_modem(phone, text, cfg.get('com_port', 'COM3'), cfg.get('baudrate', 115200))
    if mode == 'webhook':
        return send_sms_webhook(phone, text, cfg.get('webhook_url', ''), cfg.get('webhook_method', 'POST'), cfg.get('gateway_token', ''))
    return {'ok': False, 'error': 'Bilinmeyen SMS modu: ' + str(mode)}


# ── ANA DONGU ─────────────────────────────────────────────────────────────────

def _match_class(wagon_class, class_filter):
    cf = class_filter.strip().lower()
    wc = wagon_class.strip().lower()
    if cf == 'kupe':
        return wc == 'kupe'
    return cf in wc


def _matching_wagons(trains, train_filter='', class_filter=''):
    """Filtrelere uyan musait (train, wagon) ciftlerini dondurur."""
    tf = train_filter.strip().lstrip('0') if train_filter else ''
    matches = []
    for t in trains:
        if tf and t['no'].lstrip('0') != tf:
            continue
        for w in t.get('wagons', []):
            if not w.get('available'):
                continue
            if class_filter and not _match_class(w['class'], class_filter):
                continue
            matches.append((t, w))
    return matches


def monitor_loop(args, opener):
    src, dst, date = args.source, args.destination, args.date
    adult, child   = args.adult, args.child
    ivl            = args.interval
    tt, tc         = args.telegram_token or '', args.telegram_chat or ''
    debug          = args.debug
    train_filter   = getattr(args, 'train', '') or ''
    class_filter   = getattr(args, 'wagon_class', '') or ''

    sms_cfg = load_sms_config()
    if getattr(args, 'sms_phone', ''):
        sms_cfg['enabled'] = True
        sms_cfg['phone'] = args.sms_phone
    if getattr(args, 'sms_mode', ''):
        sms_cfg['mode'] = args.sms_mode
    if getattr(args, 'sms_url', ''):
        sms_cfg['gateway_url'] = args.sms_url
        sms_cfg['webhook_url'] = args.sms_url
    if getattr(args, 'sms_token', ''):
        sms_cfg['gateway_token'] = args.sms_token
    if getattr(args, 'sms_com', ''):
        sms_cfg['com_port'] = args.sms_com

    plain_url = (BASE + '/booking?' + urllib.parse.urlencode(
        dict(source=src, destination=dst, adult=adult, child=child, date=date)))
    next_path = '/booking?' + urllib.parse.urlencode(
        dict(source=src, destination=dst, adult=adult, child=child, date=date))

    try:
        from datetime import date as dt, timedelta
        prev_date = str(dt.fromisoformat(date) + timedelta(days=1))
    except Exception:
        prev_date = None

    sep = '=' * 60
    print()
    print(BOLD + CYAN + sep + RESET)
    print(BOLD + '  railway.gov.tm Bilet Izleyici' + RESET)
    print(CYAN + sep + RESET)
    print('  Guzergah  : ' + src + ' --> ' + dst)
    print('  Tarih     : ' + date + '  |  ' + str(adult) + ' yetiskin  ' + str(child) + ' cocuk')
    print('  Kontrol   : her ' + str(ivl) + ' saniyede bir')
    if train_filter or class_filter:
        flt = []
        if train_filter:
            flt.append('Tren №' + train_filter)
        if class_filter:
            flt.append('Sinif: ' + class_filter)
        print('  Filtre    : ' + ' | '.join(flt))
    print('  URL       : ' + plain_url)
    if tt and tc:
        print('  Telegram  : aktif chat=' + tc)
    if sms_cfg.get('enabled') and sms_cfg.get('phone'):
        print('  SMS       : aktif (' + sms_cfg.get('mode', '') + ') -> ' + normalize_tm_phone(sms_cfg['phone']))
    print(CYAN + sep + RESET)
    print()

    n, alerted, login_fails = 0, False, 0

    while True:
        n  += 1
        now = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        r   = check_tickets(opener, src, dst, date, adult, child, prev_date, debug)
        rl  = r['raw_len']
        pfx = '[' + now + '] #' + str(n).zfill(4) + '  '

        if r['error']:
            print(pfx + RED + 'HATA: ' + r['error'] + RESET)

        elif r['is_login']:
            login_fails += 1
            print(pfx + YELLOW + 'Oturum sona erdi — yeniden giris...' + RESET)
            if login_fails > 3:
                print(RED + 'Cok fazla giris hatasi, durduruluyor.' + RESET)
                break
            if login_flow(opener, next_path, debug):
                login_fails = 0
            else:
                time.sleep(15)
            continue

        elif r['available']:
            trains = r['trains']
            has_filter = bool(train_filter or class_filter)
            matches = _matching_wagons(trains, train_filter, class_filter) if trains else []
            target_found = bool(matches) if (has_filter and trains) else True

            print()
            if target_found:
                print(pfx + GREEN + BOLD + '*** BILET VAR! ***' + RESET)
            else:
                print(pfx + YELLOW + 'Hedef bilet henuz yok (diger secenekler var):' + RESET)
            print()

            if trains:
                for train in trains:
                    for line in format_train_block(train, plain_url).split('\n'):
                        print('    ' + line)
                    print()
            else:
                print('    ' + GREEN + 'Bilet mevcut (detay alinamadi)' + RESET)
            print()

            if target_found and not alerted:
                alerted = True
                if not matches and trains:
                    matches = _matching_wagons(trains)
                info_parts = [
                    'No' + t['no'] + ' ' + t['dep'] + ' ' + w['class']
                    for t, w in matches
                ]
                info_str = ' | '.join(info_parts) if info_parts else 'Bilet mevcut'
                plain    = 'BILET CIKTI! ' + date + ' ' + src + '->' + dst + ' ' + info_str
                beep(5)
                notify_win('Bilet Cikti!', plain)
                if tt and tc:
                    tg_lines = ['<b>BILET CIKTI!</b>', date, src + '->' + dst]
                    for t, w in matches:
                        price_txt = (w['price'] + ' m.') if w.get('price') and w['price'] != '?' else ''
                        tg_lines.append('No' + t['no'] + ' ' + t['dep']
                                        + ' - ' + w['class']
                                        + (' - ' + price_txt if price_txt else ''))
                    tg_lines.append(plain_url)
                    tg_send(tt, tc, '\n'.join(tg_lines))
                if sms_cfg.get('enabled') and sms_cfg.get('phone'):
                    sms_res = send_sms(sms_cfg, plain)
                    if sms_res.get('ok'):
                        print(GREEN + '  [SMS] Gonderildi -> ' + normalize_tm_phone(sms_cfg['phone']) + RESET)
                    else:
                        print(RED + '  [SMS] Hata: ' + str(sms_res.get('error')) + RESET)
                try:
                    import webbrowser
                    webbrowser.open(plain_url)
                except Exception:
                    pass
            elif not target_found:
                alerted = False

        elif r['sold_out']:
            print(pfx + RED + 'Bilet yok' + RESET + DIM + '  (' + str(rl) + ' char)' + RESET)
            if r['trains']:
                for train in r['trains']:
                    for line in format_train_block(train, plain_url).split('\n'):
                        print('    ' + line)
                print()
            alerted = False

        else:
            lbl = 'Kisa yanit' if rl < 1000 else 'Belirsiz yanit'
            print(pfx + YELLOW + lbl + RESET + DIM + '  (' + str(rl) + ' char)' + RESET)

        time.sleep(ivl)


# ── GIRIS NOKTASI ─────────────────────────────────────────────────────────────

def main():
    p = argparse.ArgumentParser(description='railway.gov.tm – bilet izleyici')
    p.add_argument('--source',         required=True)
    p.add_argument('--destination',    required=True)
    p.add_argument('--date',           required=True, help='YYYY-MM-DD')
    p.add_argument('--adult',          type=int, default=1)
    p.add_argument('--child',          type=int, default=0)
    p.add_argument('--interval',       type=int, default=60, help='Saniye')
    p.add_argument('--train',          default='', help='Belirli tren no (orn: 95 veya 03)')
    p.add_argument('--class',          dest='wagon_class', default='',
                   help='Belirli vagon sinifi (orn: Kupe, Plaskart, VIP)')
    p.add_argument('--telegram-token', default='', metavar='TOKEN')
    p.add_argument('--telegram-chat',  default='', metavar='CHAT_ID')
    p.add_argument('--sms-phone',      default='', help='Bildirim SMS gidecek telefon (+993...)')
    p.add_argument('--sms-mode',       default='', choices=['', 'android_gateway', 'gsm_modem', 'webhook'])
    p.add_argument('--sms-url',        default='', help='Android Gateway veya Webhook URL')
    p.add_argument('--sms-token',      default='', help='Gateway/Webhook Authorization token')
    p.add_argument('--sms-com',        default='', help='USB GSM Modem COM portu (orn: COM3)')
    p.add_argument('--debug',          action='store_true')
    p.add_argument('--relogin',        action='store_true', help='Oturumu sil, yeniden giris')
    args = p.parse_args()

    opener    = make_opener()
    next_path = '/booking?' + urllib.parse.urlencode(dict(
        source=args.source, destination=args.destination,
        adult=args.adult, child=args.child, date=args.date))

    if args.relogin and os.path.exists(COOKIE_FILE):
        os.remove(COOKIE_FILE)
        print(YELLOW + 'Eski oturum silindi.' + RESET)

    have = not args.relogin and load_cookies(opener._jar)
    if have:
        print(GREEN + 'Kayitli oturum yuklendi.' + RESET)
    else:
        if not login_flow(opener, next_path, args.debug):
            print(RED + 'Giris yapilamadi.' + RESET)
            return

    try:
        monitor_loop(args, opener)
    except KeyboardInterrupt:
        print(YELLOW + '\nDurduruldu.' + RESET)

if __name__ == '__main__':
    main()
