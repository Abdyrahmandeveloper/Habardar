import asyncio
import json
import os
import re
import urllib.parse
from datetime import datetime
from typing import Dict, Any, Optional

from fastapi import FastAPI, Request, HTTPException
from fastapi.responses import HTMLResponse, StreamingResponse
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

import monitor

app = FastAPI(title="Railway Bilet Takip Prototipi")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Global Durum ve Takipçi Yönetimi
opener = monitor.make_opener()
monitor.load_cookies(opener._jar)
PASSENGERS_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "passengers.json")


def load_local_passengers():
    if not os.path.exists(PASSENGERS_FILE):
        return []
    try:
        with open(PASSENGERS_FILE, encoding="utf-8") as f:
            data = json.load(f)
            return data if isinstance(data, list) else []
    except Exception:
        return []


def save_local_passengers(passengers):
    with open(PASSENGERS_FILE, "w", encoding="utf-8") as f:
        json.dump(passengers, f, ensure_ascii=False, indent=2)


class MonitorState:
    running: bool = False
    source: str = "17"
    destination: str = "49"
    date: str = datetime.now().strftime("%Y-%m-%d")
    adult: int = 1
    child: int = 0
    interval: int = 15
    train_filter: str = ""
    class_filter: str = ""
    fetch_seats: bool = False

    last_check_time: Optional[str] = None
    last_status: str = "Beklemede"
    trains_data: list = []
    logs: list = []
    matched_tickets_count: int = 0
    audio_alert_requested: bool = False
    sms_alerted: bool = False

state = MonitorState()
task_handle: Optional[asyncio.Task] = None
subscribers = set()

def add_log(msg: str, level: str = "info"):
    now = datetime.now().strftime("%H:%M:%S")
    entry = {"time": now, "message": msg, "level": level}
    state.logs.append(entry)
    if len(state.logs) > 60:
        state.logs.pop(0)

async def notify_clients():
    data = json.dumps({
        "running": state.running,
        "last_check_time": state.last_check_time,
        "last_status": state.last_status,
        "trains": state.trains_data,
        "logs": state.logs[-15:],
        "audio_alert": state.audio_alert_requested,
        "source": state.source,
        "destination": state.destination,
        "date": state.date,
        "fetch_seats": state.fetch_seats,
        "matched_tickets_count": state.matched_tickets_count
    }, ensure_ascii=False)
    
    state.audio_alert_requested = False
    
    dead = set()
    for q in subscribers:
        try:
            q.put_nowait(data)
        except Exception:
            dead.add(q)
    for q in dead:
        subscribers.remove(q)

async def background_monitor():
    add_log(f"İzleme başlatıldı: {state.source} -> {state.destination} ({state.date})", "success")
    while state.running:
        state.last_check_time = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        try:
            # Senkron check_tickets fonksiyonunu thread pool'da çalıştır
            loop = asyncio.get_running_loop()
            res = await loop.run_in_executor(
                None,
                monitor.check_tickets,
                opener,
                state.source,
                state.destination,
                state.date,
                state.adult,
                state.child,
                None,
                False
            )
            
            if res.get("error"):
                state.last_status = f"Hata: {res['error']}"
                add_log(f"Sorgu hatası: {res['error']}", "error")
            elif res.get("is_login"):
                state.last_status = "Oturum Kapalı (SMS Girişi Gerekli)"
                add_log("Oturum süresi dolmuş. Lütfen panelden giriş yapın.", "warning")
            else:
                trains = res.get("trains", [])

                # İsteğe bağlı olarak müsait vagonların koltuk sayısını da çek
                if state.fetch_seats and trains:
                    for t in trains:
                        for w in t.get("wagons", []):
                            if w.get("available") and w.get("href"):
                                try:
                                    cd = await loop.run_in_executor(
                                        None, monitor.fetch_checkout_details, opener, w["href"]
                                    )
                                    if cd.get("ok"):
                                        w["available_seats"] = cd.get("total_available", 0)
                                        w["wagon_counts"] = [
                                            {"number": wg["number"], "avail": wg["available_count"], "total": wg["total_seats"]}
                                            for wg in cd.get("wagons", [])
                                        ]
                                except Exception:
                                    pass

                state.trains_data = trains
                
                # Filtre kontrolü
                matches = monitor._matching_wagons(trains, state.train_filter, state.class_filter) if trains else []
                state.matched_tickets_count = len(matches)
                
                if matches:
                    state.last_status = f"BİLET BULUNDU! ({len(matches)} uygun seçenek)"
                    summary = ", ".join([
                        f"№{t['no']} {w['class']}" + (f" ({w['available_seats']} koltuk)" if "available_seats" in w else "")
                        for t, w in matches
                    ])
                    add_log(f"🎉 BİLET VAR: {summary}", "success")
                    state.audio_alert_requested = True
                    try:
                        loop.run_in_executor(None, monitor.beep, 2)
                    except Exception:
                        pass
                    if not state.sms_alerted:
                        sms_cfg = monitor.load_sms_config()
                        if sms_cfg.get("enabled") and sms_cfg.get("phone"):
                            state.sms_alerted = True
                            sms_text = f"BILET CIKTI! {state.date} {state.source}->{state.destination}: {summary}"
                            try:
                                sms_res = await loop.run_in_executor(None, monitor.send_sms, sms_cfg, sms_text)
                                if sms_res.get("ok"):
                                    add_log(f"📲 SMS gönderildi -> {monitor.normalize_tm_phone(sms_cfg['phone'])}", "success")
                                else:
                                    add_log(f"SMS gönderilemedi: {sms_res.get('error')}", "error")
                            except Exception as se:
                                add_log(f"SMS hatası: {se}", "error")
                elif any(any(w.get("available") for w in t.get("wagons", [])) for t in trains):
                    state.last_status = "Biletler var (Filtre dışı)"
                    add_log("Genel bilet var fakat seçtiğiniz filtreye uymuyor.", "info")
                    state.sms_alerted = False
                else:
                    state.last_status = "Bilet yok (Tüm yerler dolu)"
                    add_log("Kontrol edildi: Yer yok.", "muted")
                    state.sms_alerted = False
                    
        except Exception as e:
            state.last_status = f"Beklenmeyen Hata: {str(e)}"
            add_log(f"İstisna: {str(e)}", "error")
            
        await notify_clients()
        await asyncio.sleep(state.interval)

# Pydantic Modelleri
class StartMonitorRequest(BaseModel):
    source: str = "17"
    destination: str = "49"
    date: str
    adult: int = 1
    child: int = 0
    interval: int = 15
    train: str = ""
    wagon_class: str = ""
    fetch_seats: bool = False

class SendPhoneRequest(BaseModel):
    phone: str
    next_path: str = "/booking?source=17&destination=49&adult=1&child=0&date=2026-12-01"

class VerifyOtpRequest(BaseModel):
    phone: str
    otp: str
    next_path: str = "/booking?source=17&destination=49&adult=1&child=0&date=2026-12-01"

class PassengerRequest(BaseModel):
    name: str
    surname: str
    dob: str
    gender: str = "male"
    identityType: str = "passport"
    identityPrefix: str = ""
    identityNumber: str
    checkout_href: str = ""

class SmsConfigRequest(BaseModel):
    enabled: bool = False
    mode: str = "android_gateway"
    phone: str = ""
    gateway_url: str = "http://192.168.1.100:8082"
    gateway_token: str = ""
    com_port: str = "COM3"
    baudrate: int = 115200
    webhook_url: str = ""
    webhook_method: str = "POST"

class SmsTestRequest(SmsConfigRequest):
    message: str = "Test: railway.gov.tm Bilet Izleyici SMS bildirimi calisiyor!"

@app.get("/api/sms/config")
async def get_sms_config():
    return monitor.load_sms_config()

@app.post("/api/sms/config")
async def save_sms_config_api(req: SmsConfigRequest):
    data = req.model_dump() if hasattr(req, "model_dump") else req.dict()
    saved = monitor.save_sms_config(data)
    add_log(f"SMS ayarları kaydedildi ({saved.get('mode')})", "info")
    return {"ok": True, "config": saved}

@app.get("/api/sms/ports")
async def get_com_ports():
    loop = asyncio.get_running_loop()
    ports = await loop.run_in_executor(None, monitor.list_com_ports)
    return {"ports": ports}

@app.post("/api/sms/test")
async def test_sms_api(req: SmsTestRequest):
    data = req.model_dump() if hasattr(req, "model_dump") else req.dict()
    saved = monitor.save_sms_config(data)
    loop = asyncio.get_running_loop()
    res = await loop.run_in_executor(None, monitor.send_sms, saved, req.message)
    if res.get("ok"):
        add_log(f"Test SMS gönderildi -> {monitor.normalize_tm_phone(saved['phone'])}", "success")
    else:
        add_log(f"Test SMS hatası: {res.get('error')}", "error")
    return res

class BookSeatRequest(BaseModel):
    checkout_href: str
    trip_id: int
    journey_id: int
    seat_id: int
    train_wagon_id: int
    wagon_type_id: int
    phone_digits: str
    email: str = ""
    bedding_type: str = "bedding"
    has_media_wifi: bool = True
    has_hygienic_supplies: bool = False

@app.post("/api/checkout/book")
async def create_booking_api(req: BookSeatRequest):
    passengers = load_local_passengers()
    if not passengers:
        raise HTTPException(status_code=400, detail="Önce yolagçy maglumatlaryny kaydedin.")
    if not req.phone_digits.strip():
        raise HTTPException(status_code=400, detail="İletişim telefonu gerekli.")

    loop = asyncio.get_running_loop()
    try:
        res = await loop.run_in_executor(
            None,
            monitor.create_booking_remote,
            opener,
            req.checkout_href,
            passengers[0],
            req.phone_digits,
            req.email,
            req.journey_id,
            req.trip_id,
            req.seat_id,
            req.train_wagon_id,
            req.wagon_type_id,
            req.bedding_type,
            req.has_media_wifi,
            req.has_hygienic_supplies,
        )
    except Exception as ex:
        add_log(f"Rezervasyon hatası: {ex}", "error")
        raise HTTPException(status_code=400, detail=str(ex))

    if res.get("is_login"):
        raise HTTPException(status_code=401, detail="Oturum kapalı. Lütfen SMS ile tekrar giriş yapın.")
    if not res.get("ok"):
        add_log(f"Rezervasyon başarısız: {res.get('error')}", "error")
        raise HTTPException(status_code=400, detail=res.get("error") or "Rezervasyon oluşturulamadı")

    add_log(f"🎫 Rezervasyon oluşturuldu! Kod: {res.get('bookingNumber')}", "success")
    return res

@app.get("/api/state")
async def get_state():
    has_session = os.path.exists(monitor.COOKIE_FILE)
    return {
        "running": state.running,
        "has_session": has_session,
        "last_check_time": state.last_check_time,
        "last_status": state.last_status,
        "source": state.source,
        "destination": state.destination,
        "date": state.date,
        "interval": state.interval,
        "train_filter": state.train_filter,
        "class_filter": state.class_filter,
        "fetch_seats": state.fetch_seats,
        "trains": state.trains_data,
        "logs": state.logs,
        "passengers": load_local_passengers(),
        "matched_tickets_count": state.matched_tickets_count
    }

@app.get("/api/passengers")
async def get_passengers():
    return {"passengers": load_local_passengers()}

@app.post("/api/passengers/save")
async def save_passenger(req: PassengerRequest):
    p_obj = {
        "name": req.name.strip(),
        "surname": req.surname.strip(),
        "dob": req.dob.strip(),
        "gender": req.gender,
        "identityType": req.identityType,
        "identityPrefix": req.identityPrefix.strip(),
        "identityNumber": req.identityNumber.strip(),
    }
    save_local_passengers([p_obj])

    # Müsait bir checkout linki bul veya parametreden al ve siteye ("Yatda sakla") da kaydet
    href = req.checkout_href.strip()
    if not href:
        for t in state.trains_data:
            for w in t.get("wagons", []):
                if w.get("available") and w.get("href"):
                    href = w["href"]
                    break
            if href:
                break

    remote_ok = False
    remote_msg = "Yerel olarak kaydedildi."
    if href and os.path.exists(monitor.COOKIE_FILE):
        try:
            loop = asyncio.get_running_loop()
            r = await loop.run_in_executor(None, monitor.save_passenger_remote, opener, href, p_obj)
            remote_ok = bool(r.get("ok"))
            if remote_ok:
                remote_msg = "Yolcu hem panele hem railway.gov.tm hesabınıza kaydedildi!"
                add_log(f"Yolcu kaydedildi: {p_obj['name']} {p_obj['surname']}", "success")
        except Exception as e:
            remote_msg = f"Panele kaydedildi (siteye gönderilemedi: {e})"

    return {"ok": True, "remote_ok": remote_ok, "message": remote_msg, "passenger": p_obj}

@app.get("/api/checkout/seats")
async def get_checkout_seats(href: str):
    if not href:
        raise HTTPException(status_code=400, detail="href gerekli")
    loop = asyncio.get_running_loop()
    res = await loop.run_in_executor(None, monitor.fetch_checkout_details, opener, href)
    if res.get("is_login"):
        raise HTTPException(status_code=401, detail="Oturum kapalı. Lütfen SMS ile giriş yapın.")
    if not res.get("ok"):
        raise HTTPException(status_code=400, detail=res.get("error") or "Koltuk verisi alınamadı")

    # Eğer sitede kayıtlı yolcu varsa yerelde de senkronize tut
    if res.get("saved_passengers") and not load_local_passengers():
        save_local_passengers(res["saved_passengers"])

    return res


@app.get("/api/tickets")
async def get_my_tickets(offset: int = 0, limit: int = 50):
    """Kullanıcının satın aldığı biletleri listele."""
    loop = asyncio.get_running_loop()
    res = await loop.run_in_executor(
        None, monitor.fetch_my_tickets, opener, offset, limit
    )
    if res.get("is_login"):
        raise HTTPException(status_code=401, detail="Oturum kapalı. Lütfen SMS ile giriş yapın.")
    if not res.get("ok"):
        raise HTTPException(status_code=400, detail=res.get("error") or "Biletler alınamadı")
    return res

@app.post("/api/monitor/start")
async def start_monitor(req: StartMonitorRequest):
    global task_handle
    if state.running:
        state.running = False
        if task_handle:
            task_handle.cancel()
            
    state.source = req.source
    state.destination = req.destination
    state.date = req.date
    state.adult = req.adult
    state.child = req.child
    state.interval = max(5, req.interval)
    state.train_filter = req.train
    state.class_filter = req.wagon_class
    state.fetch_seats = req.fetch_seats
    state.running = True
    
    task_handle = asyncio.create_task(background_monitor())
    return {"status": "started", "config": req.model_dump() if hasattr(req, "model_dump") else req.dict()}

@app.post("/api/monitor/stop")
async def stop_monitor():
    global task_handle
    state.running = False
    if task_handle:
        task_handle.cancel()
    state.last_status = "Durduruldu"
    add_log("İzleyici durduruldu.", "warning")
    await notify_clients()
    return {"status": "stopped"}

@app.post("/api/auth/send-phone")
async def send_phone(req: SendPhoneRequest):
    phone = re.sub(r"[^\d]", "", req.phone)
    if phone.startswith("00993"):
        phone = phone[5:]
    elif phone.startswith("993"):
        phone = phone[3:]
        
    login_url = monitor.BASE + "/login?next=" + urllib.parse.quote(req.next_path, safe="")
    loop = asyncio.get_running_loop()
    try:
        resp = await loop.run_in_executor(
            None,
            monitor._action,
            opener,
            login_url,
            monitor.ACTION_SEND_PHONE,
            [phone],
            login_url,
            monitor.LOGIN_STATE
        )
        add_log(f"SMS kodu istendi ({phone})", "info")
        return {"ok": True, "phone": phone, "response_snippet": resp[:120]}
    except Exception as e:
        add_log(f"SMS gönderme hatası: {str(e)}", "error")
        raise HTTPException(status_code=400, detail=str(e))

@app.post("/api/auth/verify-otp")
async def verify_otp(req: VerifyOtpRequest):
    phone = re.sub(r"[^\d]", "", req.phone)
    if phone.startswith("00993"):
        phone = phone[5:]
    elif phone.startswith("993"):
        phone = phone[3:]
    otp = re.sub(r"[^\d]", "", req.otp)
    
    login_url = monitor.BASE + "/login?next=" + urllib.parse.quote(req.next_path, safe="")
    loop = asyncio.get_running_loop()
    try:
        resp = await loop.run_in_executor(
            None,
            monitor._action,
            opener,
            login_url,
            monitor.ACTION_VERIFY_OTP,
            [phone, otp],
            login_url,
            monitor.LOGIN_STATE
        )
        if len(resp) > 5000 or '"ok":true' in resp:
            monitor.save_cookies(opener._jar)
            add_log("Giriş başarılı! Oturum kaydedildi.", "success")
            return {"ok": True, "message": "Giriş başarılı"}
        else:
            add_log("Kod doğrulanamadı.", "error")
            return {"ok": False, "message": "Kod doğrulanamadı", "raw": resp[:200]}
    except Exception as e:
        add_log(f"Doğrulama hatası: {str(e)}", "error")
        raise HTTPException(status_code=400, detail=str(e))

@app.get("/api/events")
async def events():
    q = asyncio.Queue()
    subscribers.add(q)
    
    async def event_generator():
        # İlk durumu hemen gönder
        initial_data = json.dumps({
            "running": state.running,
            "last_check_time": state.last_check_time,
            "last_status": state.last_status,
            "trains": state.trains_data,
            "logs": state.logs[-15:],
            "audio_alert": False,
            "source": state.source,
            "destination": state.destination,
            "date": state.date,
            "matched_tickets_count": state.matched_tickets_count
        }, ensure_ascii=False)
        yield f"data: {initial_data}\n\n"
        
        try:
            while True:
                data = await q.get()
                yield f"data: {data}\n\n"
        except asyncio.CancelledError:
            subscribers.remove(q)

    return StreamingResponse(event_generator(), media_type="text/event-stream")

# HTML Dashboard
@app.get("/", response_class=HTMLResponse)
async def index():
    return HTML_CONTENT

HTML_CONTENT = """<!DOCTYPE html>
<html lang="tr">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Demirýollary Bilet Yakalayıcı (Canlı Prototip)</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
  <style>
    @keyframes pulse-fast {
      0%, 100% { opacity: 1; transform: scale(1); }
      50% { opacity: 0.92; transform: scale(1.01); }
    }
    .ticket-alert {
      animation: pulse-fast 1.8s infinite;
    }
    /* Vagon haritası yatay kaydırma çubuğu */
    .wagon-scroll::-webkit-scrollbar { height: 8px; }
    .wagon-scroll::-webkit-scrollbar-track { background: #0f172a; border-radius: 8px; }
    .wagon-scroll::-webkit-scrollbar-thumb { background: #334155; border-radius: 8px; }
  </style>
</head>
<body class="bg-slate-900 text-slate-100 min-h-screen flex flex-col font-sans">

  <!-- Üst Bar -->
  <header class="bg-slate-800/80 backdrop-blur border-b border-slate-700/60 sticky top-0 z-40">
    <div class="max-w-7xl mx-auto px-4 py-3 flex flex-wrap items-center justify-between gap-3">
      <div class="flex items-center gap-3">
        <div class="w-10 h-10 rounded-xl bg-gradient-to-tr from-emerald-500 to-teal-400 flex items-center justify-center shadow-lg shadow-emerald-500/20">
          <i class="fa-solid fa-train text-white text-lg"></i>
        </div>
        <div>
          <h1 class="text-base font-bold text-white tracking-wide">Railway.gov.tm Canlı Takip</h1>
          <p class="text-xs text-slate-400">Next.js RSC Doğrudan Backend & Koltuk Haritası</p>
        </div>
      </div>

      <div class="flex flex-wrap items-center gap-2">
        <button id="smsBtn" onclick="openSmsModal()" class="px-3 py-1.5 rounded-lg bg-slate-700/60 hover:bg-slate-700 text-xs text-slate-200 border border-slate-600 transition flex items-center gap-2">
          <i class="fa-solid fa-comment-sms text-amber-400"></i>
          <span id="smsBtnText">SMS Bildirim</span>
        </button>
        <button id="passengerBtn" onclick="openPassengerModal()" class="px-3 py-1.5 rounded-lg bg-slate-700/60 hover:bg-slate-700 text-xs text-slate-200 border border-slate-600 transition flex items-center gap-2">
          <i class="fa-solid fa-user-check text-emerald-400"></i>
          <span id="passengerBtnText">Yolagçy Bilgileri</span>
        </button>
        <button id="soundToggle" onclick="toggleSound()" class="px-3 py-1.5 rounded-lg bg-slate-700/60 hover:bg-slate-700 text-xs text-slate-300 border border-slate-600 transition flex items-center gap-2">
          <i id="soundIcon" class="fa-solid fa-volume-high text-emerald-400"></i>
          <span id="soundText">Ses Açık</span>
        </button>
        <button onclick="openTicketsModal()" class="px-3 py-1.5 rounded-lg bg-violet-600/20 hover:bg-violet-600/30 text-violet-400 border border-violet-500/30 text-xs font-medium transition flex items-center gap-2">
          <i class="fa-solid fa-ticket"></i>
          <span>Biletlerim</span>
        </button>
        <button onclick="openLoginModal()" class="px-3 py-1.5 rounded-lg bg-blue-600/20 hover:bg-blue-600/30 text-blue-400 border border-blue-500/30 text-xs font-medium transition flex items-center gap-2">
          <i class="fa-solid fa-mobile-screen"></i>
          <span>Oturum Aç / SMS</span>
        </button>
      </div>
    </div>
  </header>

  <!-- Ana İçerik -->
  <main class="max-w-7xl mx-auto px-4 py-6 flex-1 w-full grid grid-cols-1 lg:grid-cols-12 gap-6">

    <!-- Sol Sütun: Ayarlar ve Kontroller -->
    <div class="lg:col-span-4 space-y-5">
      <div class="bg-slate-800/60 rounded-2xl p-5 border border-slate-700/60 shadow-xl space-y-4">
        <h2 class="text-sm font-semibold text-slate-200 flex items-center gap-2">
          <i class="fa-solid fa-sliders text-emerald-400"></i> Sefer ve Filtre Ayarları
        </h2>

        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Kalkış İstasyonu</label>
          <select id="source" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
            <option value="17" selected>Aşgabat (17)</option>
            <option value="49">Türkmenabat (49)</option>
            <option value="1">Mary (1)</option>
            <option value="2">Daşoguz (2)</option>
            <option value="3">Türkmenbaşy (3)</option>
          </select>
        </div>

        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Varış İstasyonu</label>
          <select id="destination" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
            <option value="49" selected>Türkmenabat (49)</option>
            <option value="17">Aşgabat (17)</option>
            <option value="1">Mary (1)</option>
            <option value="2">Daşoguz (2)</option>
            <option value="3">Türkmenbaşy (3)</option>
          </select>
        </div>

        <div class="grid grid-cols-2 gap-3">
          <div>
            <label class="block text-xs font-medium text-slate-400 mb-1">Tarih</label>
            <input type="date" id="dateInput" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
          </div>
          <div>
            <label class="block text-xs font-medium text-slate-400 mb-1">Aralık (Sn)</label>
            <input type="number" id="interval" value="15" min="5" max="300" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
          </div>
        </div>

        <!-- Özel Filtreler -->
        <div class="p-3 bg-slate-900/60 rounded-xl border border-slate-800 space-y-3">
          <p class="text-xs font-medium text-slate-400">Hedef Bilet Filtreleri (Opsiyonel)</p>
          <div class="grid grid-cols-2 gap-2">
            <div>
              <label class="text-[11px] text-slate-500">Tren No</label>
              <input type="text" id="trainFilter" placeholder="Örn: 95" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-2.5 py-1.5 text-xs outline-none">
            </div>
            <div>
              <label class="text-[11px] text-slate-500">Vagon Sınıfı</label>
              <select id="classFilter" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-2.5 py-1.5 text-xs outline-none">
                <option value="">Fark etmez</option>
                <option value="Kupe">Kupe</option>
                <option value="Plaskart">Plaskart</option>
                <option value="VIP Kupe">VIP Kupe</option>
              </select>
            </div>
          </div>
          <label class="flex items-center gap-2 pt-1 cursor-pointer select-none">
            <input type="checkbox" id="fetchSeatsCheck" class="accent-emerald-500 rounded">
            <span class="text-xs text-slate-300">Her kontrolde boş koltuk sayısını da çek</span>
          </label>
        </div>

        <!-- Butonlar -->
        <div class="pt-2 flex gap-3">
          <button id="btnStart" onclick="startMonitor()" class="flex-1 bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-semibold py-2.5 rounded-xl transition shadow-lg shadow-emerald-500/20 flex items-center justify-center gap-2">
            <i class="fa-solid fa-play"></i> Takibi Başlat
          </button>
          <button id="btnStop" onclick="stopMonitor()" class="hidden flex-1 bg-rose-500/20 hover:bg-rose-500/30 text-rose-400 border border-rose-500/30 font-semibold py-2.5 rounded-xl transition flex items-center justify-center gap-2">
            <i class="fa-solid fa-stop"></i> Durdur
          </button>
        </div>
      </div>

      <!-- Durum Göstergesi -->
      <div class="bg-slate-800/60 rounded-2xl p-5 border border-slate-700/60 shadow-xl space-y-3">
        <h3 class="text-xs font-semibold text-slate-400 uppercase tracking-wider">Sistem Durumu</h3>
        <div class="flex items-center gap-3">
          <div id="statusPulse" class="w-3.5 h-3.5 rounded-full bg-slate-600"></div>
          <div>
            <p id="statusText" class="text-sm font-semibold text-slate-200">Beklemede</p>
            <p id="lastCheckTime" class="text-xs text-slate-500">Son sorgu: Henüz yapılmadı</p>
          </div>
        </div>
      </div>

      <!-- Loglar -->
      <div class="bg-slate-800/60 rounded-2xl p-5 border border-slate-700/60 shadow-xl space-y-2">
        <h3 class="text-xs font-semibold text-slate-400 uppercase tracking-wider flex items-center justify-between">
          <span>Canlı Loglar</span>
          <span class="text-[10px] text-slate-500">Son 15 olay</span>
        </h3>
        <div id="logContainer" class="bg-slate-950/80 rounded-xl p-3 h-44 overflow-y-auto font-mono text-[11px] space-y-1.5 border border-slate-800/60">
          <div class="text-slate-500">Sistem hazır.</div>
        </div>
      </div>
    </div>

    <!-- Sağ Sütun: Canlı Tren ve Vagon Sonuçları -->
    <div class="lg:col-span-8 space-y-5">
      <div class="flex items-center justify-between">
        <h2 class="text-base font-bold text-white flex items-center gap-2">
          <i class="fa-solid fa-ticket text-emerald-400"></i> Sefer ve Koltuk Durumu
        </h2>
        <div id="resultBadge" class="hidden text-xs font-medium px-2.5 py-1 rounded-full bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">
          Canlı Veri
        </div>
      </div>

      <!-- Boş Durum -->
      <div id="emptyState" class="bg-slate-800/40 rounded-2xl border border-slate-800 p-12 text-center space-y-3">
        <div class="w-16 h-16 mx-auto rounded-full bg-slate-800 flex items-center justify-center text-slate-600 text-2xl">
          <i class="fa-solid fa-magnifying-glass"></i>
        </div>
        <p class="text-sm font-medium text-slate-400">Henüz arama başlatılmadı</p>
        <p class="text-xs text-slate-500 max-w-sm mx-auto">Sol taraftaki panelden tarih ve güzergah seçip "Takibi Başlat" butonuna tıklayın. Müsait vagonlara tıklayarak koltuk numaralarını harita üzerinden görebilirsiniz.</p>
      </div>

      <!-- Tren Kartları Listesi -->
      <div id="trainsContainer" class="space-y-4"></div>
    </div>

  </main>

  <!-- Biletlerim Modal -->
  <div id="ticketsModal" class="hidden fixed inset-0 bg-black/70 backdrop-blur-sm z-50 flex items-center justify-center p-4">
    <div class="bg-slate-800 border border-slate-700 rounded-2xl w-full max-w-2xl p-6 space-y-4 shadow-2xl max-h-[90vh] flex flex-col">
      <div class="flex items-center justify-between border-b border-slate-700/60 pb-3">
        <h3 class="text-base font-bold text-white flex items-center gap-2">
          <i class="fa-solid fa-ticket text-violet-400"></i> Meniň Biletlerim
        </h3>
        <button onclick="closeTicketsModal()" class="text-slate-400 hover:text-white transition text-lg">&times;</button>
      </div>
      <div id="ticketsLoading" class="hidden flex items-center justify-center py-8 text-slate-400 text-sm gap-2">
        <i class="fa-solid fa-circle-notch fa-spin text-violet-400"></i> Biletler yükleniyor...
      </div>
      <div id="ticketsList" class="overflow-y-auto space-y-3 flex-1"></div>
      <div id="ticketsEmpty" class="hidden text-center py-8 text-slate-500 text-sm">
        <i class="fa-solid fa-ticket-simple text-3xl mb-3 opacity-30 block"></i>
        Henüz satın alınmış biletiniz yok.<br>
        <span class="text-xs text-slate-600">Rezervasyon yapıp ödeme tamamlandıktan sonra burada görünür.</span>
      </div>
      <div class="flex justify-between items-center pt-2 border-t border-slate-700/60">
        <span id="ticketsCount" class="text-xs text-slate-500"></span>
        <button onclick="loadMyTickets()" class="px-3 py-1.5 rounded-lg bg-violet-600/20 hover:bg-violet-600/30 text-violet-400 border border-violet-500/30 text-xs transition flex items-center gap-2">
          <i class="fa-solid fa-rotate-right"></i> Yenile
        </button>
      </div>
    </div>
  </div>

  <!-- Login Modal -->
  <div id="loginModal" class="hidden fixed inset-0 bg-black/70 backdrop-blur-sm z-50 flex items-center justify-center p-4">
    <div class="bg-slate-800 border border-slate-700 rounded-2xl w-full max-w-md p-6 space-y-5 shadow-2xl">
      <div class="flex items-center justify-between border-b border-slate-700/60 pb-3">
        <h3 class="text-base font-bold text-white flex items-center gap-2">
          <i class="fa-solid fa-lock text-emerald-400"></i> railway.gov.tm SMS Girişi
        </h3>
        <button onclick="closeLoginModal()" class="text-slate-400 hover:text-white"><i class="fa-solid fa-xmark"></i></button>
      </div>

      <p class="text-xs text-slate-400 leading-relaxed">
        Bilet ve koltuk sorgularının sorunsuz çalışması için sitenin resmi SMS onayını buradan tamamlayabilirsiniz. Oturum <code class="text-emerald-400 bg-slate-900 px-1 py-0.5 rounded">session.json</code> dosyasında saklanır.
      </p>

      <div id="stepPhone" class="space-y-3">
        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Telefon Numarası</label>
          <div class="flex">
            <span class="inline-flex items-center px-3 rounded-l-xl border border-r-0 border-slate-700 bg-slate-900 text-slate-400 text-sm">+993</span>
            <input type="text" id="phoneInput" placeholder="65123456" class="flex-1 bg-slate-900 border border-slate-700 rounded-r-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
          </div>
        </div>
        <button onclick="sendPhone()" id="btnSendPhone" class="w-full bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-semibold py-2 rounded-xl transition text-sm">
          SMS Kodu İste
        </button>
      </div>

      <div id="stepOtp" class="hidden space-y-3">
        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">6 Haneli Doğrulama Kodu</label>
          <input type="text" id="otpInput" placeholder="123456" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm text-center tracking-widest text-lg font-bold focus:border-emerald-500 outline-none">
        </div>
        <button onclick="verifyOtp()" id="btnVerifyOtp" class="w-full bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-semibold py-2 rounded-xl transition text-sm">
          Girişi Tamamla
        </button>
      </div>

      <div id="loginFeedback" class="text-xs hidden p-2.5 rounded-lg"></div>
    </div>
  </div>

  <!-- SMS Bildirim Modal -->
  <div id="smsModal" class="hidden fixed inset-0 bg-black/75 backdrop-blur-sm z-50 flex items-center justify-center p-4">
    <div class="bg-slate-800 border border-slate-700 rounded-2xl w-full max-w-lg p-6 space-y-4 shadow-2xl max-h-[92vh] overflow-y-auto">
      <div class="flex items-center justify-between border-b border-slate-700/60 pb-3">
        <h3 class="text-base font-bold text-white flex items-center gap-2">
          <i class="fa-solid fa-comment-sms text-amber-400"></i> İnternetsiz SMS Bildirim Ayarları
        </h3>
        <button onclick="closeSmsModal()" class="text-slate-400 hover:text-white"><i class="fa-solid fa-xmark"></i></button>
      </div>

      <p class="text-xs text-slate-400 leading-relaxed">
        Alıcı telefonun <strong>interneti tamamen kapalı olsa bile</strong> bilet çıktığı an doğrudan GSM SMS gönderilir. Gönderici olarak masadaki bir Android telefon (SMS Gateway) veya bilgisayara takılı SIM kartlı USB 3G/4G modem kullanabilirsiniz.
      </p>

      <label class="flex items-center gap-2.5 p-3 rounded-xl bg-slate-900/70 border border-slate-700/60 cursor-pointer">
        <input type="checkbox" id="smsEnabled" class="accent-emerald-500 w-4 h-4">
        <span class="text-sm font-semibold text-white">Bilet çıkınca otomatik SMS gönder</span>
      </label>

      <div class="space-y-3">
        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">SMS Alacak Telefon Numarası</label>
          <input type="text" id="smsPhone" placeholder="+99365123456 veya 65123456" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
        </div>

        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Gönderim Yöntemi</label>
          <select id="smsMode" onchange="toggleSmsModeFields()" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
            <option value="android_gateway">1) Android SMS Gateway (Aynı Wi-Fi'deki Telefon SIM'i)</option>
            <option value="gsm_modem">2) USB 3G/4G GSM Modem (PC'ye Takılı SIM Kart / COM Port)</option>
            <option value="webhook">3) Özel HTTP SMS API / Webhook</option>
          </select>
        </div>

        <!-- Mod 1: Android Gateway -->
        <div id="smsAndroidFields" class="space-y-3 p-3.5 rounded-xl bg-slate-900/60 border border-slate-800">
          <div class="text-[11px] text-amber-300/90 leading-relaxed">
            <i class="fa-solid fa-circle-info mr-1"></i>
            Yedek Android telefona <strong>Traccar SMS Gateway</strong> (veya HTTP SMS Gateway) kurup aynı Wi-Fi'ye bağlayın. Ekranda yazan IP:Port ve Token'ı girin.
          </div>
          <div>
            <label class="block text-xs font-medium text-slate-400 mb-1">Gateway URL</label>
            <input type="text" id="smsGatewayUrl" placeholder="http://192.168.1.100:8082" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-3 py-2 text-sm outline-none">
          </div>
          <div>
            <label class="block text-xs font-medium text-slate-400 mb-1">Authorization Token (varsa)</label>
            <input type="text" id="smsGatewayToken" placeholder="Opsiyonel güvenlik anahtarı" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-3 py-2 text-sm outline-none">
          </div>
        </div>

        <!-- Mod 2: USB GSM Modem -->
        <div id="smsModemFields" class="hidden space-y-3 p-3.5 rounded-xl bg-slate-900/60 border border-slate-800">
          <div class="text-[11px] text-amber-300/90 leading-relaxed">
            <i class="fa-solid fa-circle-info mr-1"></i>
            Bilgisayara takılı SIM kartlı USB modem (Huawei/ZTE/SIM800) üzerinden AT komutlarıyla doğrudan GSM SMS atar.
          </div>
          <div class="grid grid-cols-2 gap-3">
            <div>
              <label class="block text-xs font-medium text-slate-400 mb-1">COM Portu</label>
              <div class="flex gap-1.5">
                <input type="text" id="smsComPort" placeholder="COM3" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-3 py-2 text-sm outline-none">
                <button type="button" onclick="scanComPorts()" class="px-2.5 py-2 rounded-lg bg-slate-700 hover:bg-slate-600 text-xs text-slate-200" title="Portları Tara">
                  <i class="fa-solid fa-rotate"></i>
                </button>
              </div>
              <div id="comPortsHint" class="text-[10px] text-slate-500 mt-1"></div>
            </div>
            <div>
              <label class="block text-xs font-medium text-slate-400 mb-1">Baudrate</label>
              <input type="number" id="smsBaudrate" value="115200" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-3 py-2 text-sm outline-none">
            </div>
          </div>
        </div>

        <!-- Mod 3: Webhook -->
        <div id="smsWebhookFields" class="hidden space-y-3 p-3.5 rounded-xl bg-slate-900/60 border border-slate-800">
          <div>
            <label class="block text-xs font-medium text-slate-400 mb-1">Webhook / API URL</label>
            <input type="text" id="smsWebhookUrl" placeholder="https://api.ornek.com/sms?to={phone}&text={message}" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-3 py-2 text-sm outline-none">
          </div>
          <div>
            <label class="block text-xs font-medium text-slate-400 mb-1">HTTP Metodu</label>
            <select id="smsWebhookMethod" class="w-full bg-slate-800 border border-slate-700 rounded-lg px-3 py-2 text-sm outline-none">
              <option value="POST">POST (JSON)</option>
              <option value="GET">GET (URL Parametreli)</option>
            </select>
          </div>
        </div>
      </div>

      <div id="smsFeedback" class="hidden text-xs p-2.5 rounded-lg"></div>

      <div class="flex gap-3 pt-2">
        <button type="button" onclick="testSmsSend()" id="btnTestSms" class="px-4 py-2.5 rounded-xl bg-amber-500/20 hover:bg-amber-500/30 text-amber-300 border border-amber-500/30 font-semibold text-xs transition flex items-center gap-2">
          <i class="fa-solid fa-paper-plane"></i> Test SMS Gönder
        </button>
        <button type="button" onclick="saveSmsSettings()" class="flex-1 bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-bold py-2.5 rounded-xl transition text-sm">
          Kaydet
        </button>
      </div>
    </div>
  </div>

  <!-- Yolagçy Bilgileri Modal -->
  <div id="passengerModal" class="hidden fixed inset-0 bg-black/75 backdrop-blur-sm z-50 flex items-center justify-center p-4">
    <div class="bg-slate-800 border border-slate-700 rounded-2xl w-full max-w-lg p-6 space-y-4 shadow-2xl">
      <div class="flex items-center justify-between border-b border-slate-700/60 pb-3">
        <h3 class="text-base font-bold text-white flex items-center gap-2">
          <i class="fa-solid fa-id-card text-emerald-400"></i> Ýolagçy Maglumatlary (Yolcu Bilgileri)
        </h3>
        <button onclick="closePassengerModal()" class="text-slate-400 hover:text-white"><i class="fa-solid fa-xmark"></i></button>
      </div>

      <p class="text-xs text-slate-400">
        Bilgileri bir kez kaydedip <strong>Ýatda sakla</strong> dediğinizde hem burada hatırlanır hem de railway.gov.tm hesabınıza kaydedilir.
      </p>

      <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Ady (İsim)</label>
          <input type="text" id="pName" placeholder="Örn: Abdyrahman" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
        </div>
        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Familiýasy (Soyisim)</label>
          <input type="text" id="pSurname" placeholder="Örn: Döwletgulyýew" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
        </div>
        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Doglan senesi (Doğum Tarihi)</label>
          <input type="date" id="pDob" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
        </div>
        <div>
          <label class="block text-xs font-medium text-slate-400 mb-1">Jynsy (Cinsiyet)</label>
          <select id="pGender" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
            <option value="male">Erkek</option>
            <option value="female">Zenan</option>
          </select>
        </div>
        <div class="sm:col-span-2">
          <label class="block text-xs font-medium text-slate-400 mb-1">Resminamanyň görnüşi (Belge Türü)</label>
          <select id="pIdType" onchange="togglePrefixField()" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
            <option value="passport">Pasport</option>
            <option value="birth_certificate">Dogluş hakynda şahadatnama</option>
            <option value="military_card">Harby bilet</option>
          </select>
        </div>
        <div id="pPrefixWrap">
          <label class="block text-xs font-medium text-slate-400 mb-1">Seriýasy (Pasport Seri)</label>
          <input type="text" id="pIdPrefix" placeholder="Örn: I-AS (opsiyonel)" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
        </div>
        <div id="pNumberWrap">
          <label class="block text-xs font-medium text-slate-400 mb-1">Resminama belgisi (Belge No)</label>
          <input type="text" id="pIdNumber" placeholder="Örn: S N 0440954 veya 123456" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm focus:border-emerald-500 outline-none">
        </div>
      </div>

      <div id="passengerFeedback" class="hidden text-xs p-2.5 rounded-lg"></div>

      <div class="flex gap-3 pt-2">
        <button id="btnSavePassenger" onclick="savePassengerInfo()" class="flex-1 bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-bold py-2.5 rounded-xl transition text-sm flex items-center justify-center gap-2">
          <i class="fa-solid fa-floppy-disk"></i> Ýatda sakla (Kaydet)
        </button>
      </div>
    </div>
  </div>

  <!-- Koltuk Haritası Modal (Wagon-by-Wagon Top-Down View) -->
  <div id="seatModal" class="hidden fixed inset-0 bg-black/80 backdrop-blur-sm z-50 flex items-center justify-center p-3 sm:p-6">
    <div class="bg-slate-800 border border-slate-700 rounded-2xl w-full max-w-5xl max-h-[92vh] flex flex-col shadow-2xl overflow-hidden">
      <!-- Başlık -->
      <div class="px-5 py-4 border-b border-slate-700/70 flex flex-wrap items-center justify-between gap-3 bg-slate-800/95">
        <div>
          <h3 id="seatModalTitle" class="text-base font-bold text-white flex items-center gap-2">
            <i class="fa-solid fa-couch text-emerald-400"></i> Vagon Koltuk Haritası
          </h3>
          <p id="seatModalSubtitle" class="text-xs text-slate-400 mt-0.5">Yükleniyor...</p>
        </div>
        <div class="flex items-center gap-2">
          <a id="seatOfficialLink" href="#" target="_blank" class="px-3 py-1.5 rounded-lg bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-bold text-xs transition flex items-center gap-1.5">
            <span>Resmi Sitede Al</span>
            <i class="fa-solid fa-arrow-up-right-from-square text-[10px]"></i>
          </a>
          <button onclick="closeSeatModal()" class="w-8 h-8 rounded-lg bg-slate-700/60 hover:bg-slate-700 text-slate-300 flex items-center justify-center">
            <i class="fa-solid fa-xmark"></i>
          </button>
        </div>
      </div>

      <!-- İçerik -->
      <div id="seatModalBody" class="p-5 overflow-y-auto space-y-5 flex-1">
        <!-- Yükleniyor -->
        <div id="seatLoading" class="py-12 text-center space-y-3">
          <i class="fa-solid fa-spinner fa-spin text-2xl text-emerald-400"></i>
          <p class="text-sm text-slate-400">Vagon ve koltuk haritası çekiliyor...</p>
        </div>

        <!-- Hata -->
        <div id="seatError" class="hidden p-4 rounded-xl bg-rose-500/15 border border-rose-500/30 text-rose-300 text-sm"></div>

        <!-- Vagonlar & Harita -->
        <div id="seatContent" class="hidden space-y-5">
          <!-- Özet Çubuğu -->
          <div class="flex flex-wrap items-center justify-between gap-3 bg-slate-900/70 border border-slate-700/60 rounded-xl p-3.5">
            <div class="flex flex-wrap items-center gap-4 text-xs">
              <div class="flex items-center gap-2">
                <span class="w-4 h-4 rounded bg-emerald-500/20 border-2 border-emerald-400 inline-block"></span>
                <span class="text-slate-200 font-medium">Boş Koltuk</span>
              </div>
              <div class="flex items-center gap-2">
                <span class="w-4 h-4 rounded bg-slate-800 border border-slate-700 inline-block opacity-60"></span>
                <span class="text-slate-400">Satılmış / Dolu</span>
              </div>
              <div class="text-slate-400 border-l border-slate-700 pl-3">
                <span class="text-emerald-400 font-semibold">Köşedeki L1/L2/L3</span>: Alt / Orta / Üst kat
              </div>
            </div>
            <div id="totalSeatsBadge" class="px-3 py-1 rounded-full bg-emerald-500/15 text-emerald-400 border border-emerald-500/30 text-xs font-bold">
              0 boş ýer
            </div>
          </div>

          <!-- Vagon Sekmeleri -->
          <div>
            <p class="text-xs font-semibold text-slate-400 uppercase tracking-wider mb-2">Vagon Seçin</p>
            <div id="wagonTabs" class="flex flex-wrap gap-2"></div>
          </div>

          <!-- Seçili Vagon Üstten Görünüş Planı -->
          <div class="bg-slate-950/70 border border-slate-700/70 rounded-2xl p-4 space-y-3">
            <div class="flex flex-wrap items-center justify-between gap-2">
              <div id="activeWagonTitle" class="text-sm font-bold text-white">Vagon</div>
              <div id="selectedSeatInfo" class="text-xs text-emerald-400 font-medium">Detay görmek için boş bir koltuğa tıklayın</div>
            </div>

            <!-- Yatay Vagon Gövdesi (Üstten Görünüş) -->
            <div class="wagon-scroll overflow-x-auto pb-2">
              <div id="wagonDiagram" class="inline-flex items-stretch gap-2 bg-slate-900 border-2 border-slate-700 rounded-2xl p-3 min-w-max"></div>
            </div>

            <!-- Boş Koltuk Numaraları Özeti -->
            <div class="pt-2 border-t border-slate-800/80">
              <span class="text-xs text-slate-400 mr-2">Bu vagondaki boş koltuklar:</span>
              <span id="freeSeatList" class="inline-flex flex-wrap gap-1.5 align-middle"></span>
            </div>
          </div>

          <!-- Seçilen Koltuk Rezervasyon & Ödeme Kutusu -->
          <div id="bookingActionBox" class="hidden bg-emerald-950/30 border border-emerald-500/40 rounded-2xl p-4 space-y-4">
            <div class="flex flex-wrap items-center justify-between gap-2 border-b border-emerald-500/20 pb-2.5">
              <div>
                <div class="text-xs text-emerald-400 font-semibold uppercase tracking-wider">Rezervasyon ve Banka Ödemesi</div>
                <div id="bookingSeatSummary" class="text-sm font-bold text-white mt-0.5">-</div>
              </div>
              <div class="text-xs text-slate-300">
                Yolcu: <strong id="bookingPassengerSummary" class="text-emerald-300">-</strong>
                <button type="button" onclick="openPassengerModal()" class="ml-2 underline text-slate-400 hover:text-white">Değiştir</button>
              </div>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label class="block text-xs text-slate-400 mb-1">İletişim Telefonu (8 haneli)</label>
                <input type="text" id="bookPhone" placeholder="65123456" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm outline-none focus:border-emerald-500">
              </div>
              <div>
                <label class="block text-xs text-slate-400 mb-1">E-posta (Bilet makbuzu için)</label>
                <input type="email" id="bookEmail" placeholder="ornek@gmail.com" class="w-full bg-slate-900 border border-slate-700 rounded-xl px-3 py-2 text-sm outline-none focus:border-emerald-500">
              </div>
            </div>

            <div class="space-y-2">
              <div class="text-xs font-medium text-slate-400 mb-2 flex items-center gap-1.5">
                <i class="fa-solid fa-star text-amber-400"></i> Ekstra Hizmetler
                <span class="text-slate-600 font-normal">(fiyatı etkiler)</span>
              </div>

              <!-- Yatak takımı -->
              <div class="bg-slate-900/60 border border-slate-700/40 rounded-xl p-3 space-y-2">
                <div class="text-xs text-slate-300 font-medium flex items-center gap-1.5">
                  <i class="fa-solid fa-bed text-blue-400 text-xs"></i> Yatak takımı
                </div>
                <div class="flex flex-wrap gap-2" id="beddingOptions">
                  <label class="flex items-center gap-2 cursor-pointer bg-slate-800 hover:bg-slate-750 border border-slate-600 rounded-lg px-3 py-1.5 transition has-[:checked]:border-emerald-500 has-[:checked]:bg-emerald-500/10">
                    <input type="radio" name="beddingType" id="beddingNormal" value="bedding" checked class="accent-emerald-500">
                    <span class="text-xs text-slate-200">Ýapynja <span class="text-emerald-400 font-bold">+5 TMT</span></span>
                  </label>
                  <label class="flex items-center gap-2 cursor-pointer bg-slate-800 hover:bg-slate-750 border border-slate-600 rounded-lg px-3 py-1.5 transition has-[:checked]:border-emerald-500 has-[:checked]:bg-emerald-500/10">
                    <input type="radio" name="beddingType" id="beddingOneTime" value="one_time_bedding" class="accent-emerald-500">
                    <span class="text-xs text-slate-200">Bir gezeklik <span class="text-amber-400 font-bold">+13 TMT</span></span>
                  </label>
                </div>
              </div>

              <!-- Media/Wi-Fi ve Hijyen -->
              <div class="flex flex-wrap gap-2">
                <label class="flex-1 min-w-[140px] flex items-center justify-between gap-2 cursor-pointer bg-slate-900/60 border border-slate-700/40 rounded-xl px-3 py-2.5 transition has-[:checked]:border-blue-500/50 has-[:checked]:bg-blue-500/5">
                  <span class="flex items-center gap-2 text-xs text-slate-300">
                    <i class="fa-solid fa-wifi text-blue-400 w-3"></i>
                    Media / Wi-Fi
                    <span id="wifiPrice" class="text-blue-400 font-bold">+5 TMT</span>
                  </span>
                  <input type="checkbox" id="bookWifi" checked class="accent-blue-500 w-4 h-4" onchange="updateExtrasPrice()">
                </label>
                <label class="flex-1 min-w-[140px] flex items-center justify-between gap-2 cursor-pointer bg-slate-900/60 border border-slate-700/40 rounded-xl px-3 py-2.5 transition has-[:checked]:border-pink-500/50 has-[:checked]:bg-pink-500/5">
                  <span class="flex items-center gap-2 text-xs text-slate-300">
                    <i class="fa-solid fa-pump-soap text-pink-400 w-3"></i>
                    Hijyen seti
                    <span id="hygienePrice" class="text-pink-400 font-bold">+9 TMT</span>
                  </span>
                  <input type="checkbox" id="bookHygiene" class="accent-pink-500 w-4 h-4" onchange="updateExtrasPrice()">
                </label>
              </div>

              <!-- Toplam ekstra maliyet -->
              <div class="flex justify-end text-xs text-slate-400 pt-1">
                Ekstra toplam: <span id="extrasTotalLabel" class="ml-1 text-white font-bold">+10 TMT</span>
              </div>
            </div>

            <div id="bookingFeedback" class="hidden text-xs p-3 rounded-xl"></div>

            <div id="bookingResultBox" class="hidden p-4 rounded-xl bg-emerald-500/15 border border-emerald-400/50 space-y-3">
              <div class="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <div class="text-xs text-emerald-300">Rezervasyon Başarılı! Sipariş Kodu:</div>
                  <div id="bookingNumberOut" class="text-xl font-black text-white tracking-wider">-</div>
                </div>
                <a id="directBankLink" href="#" target="_blank" class="px-4 py-2.5 rounded-xl bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-bold text-xs transition flex items-center gap-2 shadow-lg shadow-emerald-500/20">
                  <span>Banka Ödeme Ekranını Aç (mpi.gov.tm)</span>
                  <i class="fa-solid fa-arrow-up-right-from-square"></i>
                </a>
              </div>
              <p class="text-[11px] text-emerald-200/80">
                <i class="fa-solid fa-shield-check mr-1"></i> Bu bağlantı siparişe özel banka sayfasıdır; tekrar railway.gov.tm girişi sormaz, doğrudan kart ve 3D-Secure SMS ekranı açılır.
              </p>
            </div>

            <button type="button" id="btnCreateBooking" onclick="bookSelectedSeat()" class="w-full bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-bold py-3 rounded-xl transition text-sm flex items-center justify-center gap-2 shadow-lg shadow-emerald-500/20">
              <i class="fa-solid fa-lock"></i> Koltuğu Rezerve Et & Banka Ödemesini Aç
            </button>
          </div>
        </div>
      </div>
    </div>
  </div>

  <script>
    const STATIONS = {
      "17": "Aşgabat",
      "49": "Türkmenabat",
      "1": "Mary",
      "2": "Daşoguz",
      "3": "Türkmenbaşy"
    };

    let soundEnabled = true;
    let evtSource = null;
    let savedPassengers = [];
    let pendingSeatContext = null;
    let currentCheckoutData = null;
    let currentCheckoutHref = '';
    let selectedSeatObj = null;
    let activeWagonIdx = 0;

    // Varsayılan tarih: yarın
    const tomorrow = new Date();
    tomorrow.setDate(tomorrow.getDate() + 1);
    document.getElementById('dateInput').value = tomorrow.toISOString().split('T')[0];

    // İlk yüklemede kayıtlı yolcu ve mevcut durumu çek
    fetch('/api/state').then(r => r.json()).then(d => {
      if (d.passengers && d.passengers.length > 0) {
        savedPassengers = d.passengers;
        fillPassengerForm(d.passengers[0]);
      }
      if (d.fetch_seats) {
        document.getElementById('fetchSeatsCheck').checked = true;
      }
      updateUI(d);
    }).catch(() => {});

    fetch('/api/sms/config').then(r => r.json()).then(fillSmsForm).catch(() => {});

    function openSmsModal() {
      toggleSmsModeFields();
      document.getElementById('smsModal').classList.remove('hidden');
    }
    function closeSmsModal() {
      document.getElementById('smsModal').classList.add('hidden');
    }
    function toggleSmsModeFields() {
      const m = document.getElementById('smsMode').value;
      document.getElementById('smsAndroidFields').classList.toggle('hidden', m !== 'android_gateway');
      document.getElementById('smsModemFields').classList.toggle('hidden', m !== 'gsm_modem');
      document.getElementById('smsWebhookFields').classList.toggle('hidden', m !== 'webhook');
    }
    function fillSmsForm(c) {
      if (!c) return;
      document.getElementById('smsEnabled').checked = !!c.enabled;
      document.getElementById('smsPhone').value = c.phone || '';
      document.getElementById('smsMode').value = c.mode || 'android_gateway';
      document.getElementById('smsGatewayUrl').value = c.gateway_url || 'http://192.168.1.100:8082';
      document.getElementById('smsGatewayToken').value = c.gateway_token || '';
      document.getElementById('smsComPort').value = c.com_port || 'COM3';
      document.getElementById('smsBaudrate').value = c.baudrate || 115200;
      document.getElementById('smsWebhookUrl').value = c.webhook_url || '';
      document.getElementById('smsWebhookMethod').value = c.webhook_method || 'POST';
      toggleSmsModeFields();
      document.getElementById('smsBtnText').innerText = (c.enabled && c.phone) ? `SMS: ${c.phone}` : 'SMS Bildirim';
    }
    function collectSmsPayload() {
      return {
        enabled: document.getElementById('smsEnabled').checked,
        mode: document.getElementById('smsMode').value,
        phone: document.getElementById('smsPhone').value.trim(),
        gateway_url: document.getElementById('smsGatewayUrl').value.trim(),
        gateway_token: document.getElementById('smsGatewayToken').value.trim(),
        com_port: document.getElementById('smsComPort').value.trim() || 'COM3',
        baudrate: parseInt(document.getElementById('smsBaudrate').value) || 115200,
        webhook_url: document.getElementById('smsWebhookUrl').value.trim(),
        webhook_method: document.getElementById('smsWebhookMethod').value,
      };
    }
    function showSmsFeedback(msg, type) {
      const el = document.getElementById('smsFeedback');
      el.className = `text-xs p-2.5 rounded-lg ${type === 'success' ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30' : 'bg-rose-500/20 text-rose-400 border border-rose-500/30'}`;
      el.innerText = msg;
      el.classList.remove('hidden');
    }
    async function scanComPorts() {
      document.getElementById('comPortsHint').innerText = 'Taranıyor...';
      try {
        const res = await fetch('/api/sms/ports');
        const data = await res.json();
        const list = (data.ports || []).map(p => p.port).join(', ');
        document.getElementById('comPortsHint').innerText = list ? `Bulunan: ${list}` : 'COM port bulunamadı';
        if (data.ports && data.ports.length > 0) {
          document.getElementById('smsComPort').value = data.ports[0].port;
        }
      } catch (e) {
        document.getElementById('comPortsHint').innerText = 'Port tarama hatası';
      }
    }
    async function saveSmsSettings() {
      const payload = collectSmsPayload();
      const res = await fetch('/api/sms/config', {
        method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(payload)
      });
      const data = await res.json();
      if (data.ok) {
        fillSmsForm(data.config);
        showSmsFeedback("SMS ayarları kaydedildi!", "success");
      } else {
        showSmsFeedback("Ayarlar kaydedilemedi.", "error");
      }
    }
    async function testSmsSend() {
      const payload = collectSmsPayload();
      if (!payload.phone) return showSmsFeedback("Önce alıcı telefon numarası girin.", "error");
      const btn = document.getElementById('btnTestSms');
      btn.disabled = true;
      try {
        const res = await fetch('/api/sms/test', {
          method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(payload)
        });
        const data = await res.json();
        if (data.ok) {
          showSmsFeedback("Test SMS gönderildi: " + (data.detail || "OK"), "success");
        } else {
          showSmsFeedback(data.error || "Test SMS başarısız", "error");
        }
      } catch (e) {
        showSmsFeedback(e.message, "error");
      } finally {
        btn.disabled = false;
      }
    }

    function togglePrefixField() {
      const t = document.getElementById('pIdType').value;
      const prefixWrap = document.getElementById('pPrefixWrap');
      const numWrap = document.getElementById('pNumberWrap');
      if (t === 'passport') {
        prefixWrap.classList.remove('hidden');
        numWrap.classList.remove('sm:col-span-2');
      } else {
        prefixWrap.classList.add('hidden');
        document.getElementById('pIdPrefix').value = '';
        numWrap.classList.add('sm:col-span-2');
      }
    }

    function fillPassengerForm(p) {
      if (!p) return;
      document.getElementById('pName').value = p.name || '';
      document.getElementById('pSurname').value = p.surname || '';
      document.getElementById('pDob').value = p.dob || '';
      document.getElementById('pGender').value = p.gender || 'male';
      document.getElementById('pIdType').value = p.identityType || 'passport';
      document.getElementById('pIdPrefix').value = p.identityPrefix || '';
      document.getElementById('pIdNumber').value = p.identityNumber || '';
      togglePrefixField();
      document.getElementById('passengerBtnText').innerText = `${p.name} ${p.surname}`;
    }

    function toggleSound() {
      soundEnabled = !soundEnabled;
      const icon = document.getElementById('soundIcon');
      const text = document.getElementById('soundText');
      if (soundEnabled) {
        icon.className = 'fa-solid fa-volume-high text-emerald-400';
        text.innerText = 'Ses Açık';
      } else {
        icon.className = 'fa-solid fa-volume-xmark text-slate-500';
        text.innerText = 'Ses Kapalı';
      }
    }

    function playBeep() {
      if (!soundEnabled) return;
      try {
        const ctx = new (window.AudioContext || window.webkitAudioContext)();
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.type = 'triangle';
        osc.frequency.setValueAtTime(880, ctx.currentTime);
        gain.gain.setValueAtTime(0.3, ctx.currentTime);
        gain.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + 0.6);
        osc.start();
        osc.stop(ctx.currentTime + 0.6);
      } catch (e) {}
    }

    // Login Modal
    function openLoginModal() { document.getElementById('loginModal').classList.remove('hidden'); }
    function closeLoginModal() { document.getElementById('loginModal').classList.add('hidden'); }

    // Passenger Modal
    function openPassengerModal() {
      togglePrefixField();
      document.getElementById('passengerModal').classList.remove('hidden');
    }
    function closePassengerModal() {
      document.getElementById('passengerModal').classList.add('hidden');
      pendingSeatContext = null;
    }

    async function savePassengerInfo() {
      const payload = {
        name: document.getElementById('pName').value.trim(),
        surname: document.getElementById('pSurname').value.trim(),
        dob: document.getElementById('pDob').value.trim(),
        gender: document.getElementById('pGender').value,
        identityType: document.getElementById('pIdType').value,
        identityPrefix: document.getElementById('pIdPrefix').value.trim(),
        identityNumber: document.getElementById('pIdNumber').value.trim(),
        checkout_href: pendingSeatContext ? pendingSeatContext.href : ''
      };
      if (!payload.name || !payload.surname || !payload.dob || !payload.identityNumber) {
        return showPassengerFeedback("Lütfen isim, soyisim, doğum tarihi ve belge numarasını doldurun.", "error");
      }

      const btn = document.getElementById('btnSavePassenger');
      btn.disabled = true;
      btn.innerHTML = '<i class="fa-solid fa-spinner fa-spin"></i> Kaydediliyor...';

      try {
        const res = await fetch('/api/passengers/save', {
          method: 'POST',
          headers: {'Content-Type': 'application/json'},
          body: JSON.stringify(payload)
        });
        const data = await res.json();
        if (data.ok) {
          savedPassengers = [data.passenger];
          fillPassengerForm(data.passenger);
          showPassengerFeedback(data.message || "Kaydedildi!", "success");
          const ctx = pendingSeatContext;
          setTimeout(() => {
            document.getElementById('passengerModal').classList.add('hidden');
            btn.disabled = false;
            btn.innerHTML = '<i class="fa-solid fa-floppy-disk"></i> Ýatda sakla (Kaydet)';
            if (ctx) {
              pendingSeatContext = null;
              loadSeatExplorer(ctx.href, ctx.trainLabel, ctx.wagonClass, ctx.price);
            }
          }, 700);
        } else {
          showPassengerFeedback(data.detail || "Kaydedilemedi", "error");
          btn.disabled = false;
          btn.innerHTML = '<i class="fa-solid fa-floppy-disk"></i> Ýatda sakla (Kaydet)';
        }
      } catch (e) {
        showPassengerFeedback(e.message, "error");
        btn.disabled = false;
        btn.innerHTML = '<i class="fa-solid fa-floppy-disk"></i> Ýatda sakla (Kaydet)';
      }
    }

    function showPassengerFeedback(msg, type) {
      const el = document.getElementById('passengerFeedback');
      el.className = `text-xs p-2.5 rounded-lg ${type === 'success' ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30' : 'bg-rose-500/20 text-rose-400 border border-rose-500/30'}`;
      el.innerText = msg;
      el.classList.remove('hidden');
    }

    // Koltuk Haritası Akışı: önce yolcu kontrolü, sonra vagon/koltuk görünümü
    function openSeatExplorer(href, trainLabel, wagonClass, price) {
      if (!savedPassengers || savedPassengers.length === 0) {
        pendingSeatContext = { href, trainLabel, wagonClass, price };
        openPassengerModal();
        showPassengerFeedback("Önce yolagçy maglumatlaryny doldurup 'Ýatda sakla' basyň — soň koltuklary görersiňiz.", "success");
        return;
      }
      loadSeatExplorer(href, trainLabel, wagonClass, price);
    }

    async function loadSeatExplorer(href, trainLabel, wagonClass, price) {
      document.getElementById('seatModal').classList.remove('hidden');
      document.getElementById('seatLoading').classList.remove('hidden');
      document.getElementById('seatError').classList.add('hidden');
      document.getElementById('seatContent').classList.add('hidden');

      document.getElementById('seatModalTitle').innerHTML = `<i class="fa-solid fa-couch text-emerald-400"></i> ${trainLabel} · ${wagonClass} (${price} m.)`;
      document.getElementById('seatModalSubtitle').innerText = "Her vagondaki boş ve satılmış koltuklar";
      document.getElementById('seatOfficialLink').href = `https://railway.gov.tm${href}`;

      try {
        const res = await fetch(`/api/checkout/seats?href=${encodeURIComponent(href)}`);
        const data = await res.json();
        if (!res.ok) {
          throw new Error(data.detail || "Koltuk verisi alınamadı");
        }
        if (data.saved_passengers && data.saved_passengers.length > 0 && savedPassengers.length === 0) {
          savedPassengers = data.saved_passengers;
          fillPassengerForm(data.saved_passengers[0]);
        }

        currentCheckoutData = data;
        currentCheckoutHref = href;
        selectedSeatObj = null;
        document.getElementById('bookingActionBox').classList.add('hidden');
        document.getElementById('bookingResultBox').classList.add('hidden');
        document.getElementById('bookingFeedback').classList.add('hidden');
        if (data.default_phone && !document.getElementById('bookPhone').value) {
          document.getElementById('bookPhone').value = data.default_phone;
        }
        if (data.default_email && !document.getElementById('bookEmail').value) {
          document.getElementById('bookEmail').value = data.default_email;
        }
        // İlk müsait koltuk bulunan vagonu varsayılan seç
        const firstAvailIdx = (data.wagons || []).findIndex(w => w.available_count > 0);
        activeWagonIdx = firstAvailIdx >= 0 ? firstAvailIdx : 0;

        document.getElementById('seatLoading').classList.add('hidden');
        document.getElementById('seatContent').classList.remove('hidden');
        renderSeatExplorer();
      } catch (e) {
        document.getElementById('seatLoading').classList.add('hidden');
        const errEl = document.getElementById('seatError');
        errEl.innerText = e.message;
        errEl.classList.remove('hidden');
      }
    }

    function closeSeatModal() {
      document.getElementById('seatModal').classList.add('hidden');
    }

    function selectWagonTab(idx) {
      activeWagonIdx = idx;
      selectedSeatObj = null;
      document.getElementById('bookingActionBox').classList.add('hidden');
      renderSeatExplorer();
    }

    function renderSeatExplorer() {
      if (!currentCheckoutData || !currentCheckoutData.wagons) return;
      const wagons = currentCheckoutData.wagons;
      const totalAvail = currentCheckoutData.total_available || 0;

      document.getElementById('totalSeatsBadge').innerText = `Toplam ${totalAvail} boş ýer (${wagons.length} wagon)`;

      // Vagon sekmeleri
      document.getElementById('wagonTabs').innerHTML = wagons.map((w, idx) => {
        const active = idx === activeWagonIdx;
        const hasSeats = w.available_count > 0;
        const baseCls = active
          ? 'bg-emerald-500 text-slate-950 border-emerald-400 font-bold shadow-lg shadow-emerald-500/20'
          : (hasSeats
              ? 'bg-slate-900 text-slate-200 border-emerald-500/40 hover:border-emerald-400'
              : 'bg-slate-900/50 text-slate-500 border-slate-800 opacity-60');
        const badgeCls = active
          ? 'bg-slate-950/20 text-slate-950'
          : (hasSeats ? 'bg-emerald-500/20 text-emerald-400' : 'bg-rose-500/15 text-rose-400');

        return `
          <button onclick="selectWagonTab(${idx})" class="px-3 py-2 rounded-xl border text-xs transition flex items-center gap-2 ${baseCls}">
            <span>Wagon #${w.number}</span>
            <span class="px-1.5 py-0.5 rounded-md text-[10px] font-bold ${badgeCls}">${w.available_count} boş</span>
          </button>
        `;
      }).join('');

      const w = wagons[activeWagonIdx];
      if (!w) return;

      document.getElementById('activeWagonTitle').innerHTML =
        `Wagon #${w.number} · <span class="text-emerald-400">${w.wagon_type_title}</span> — ${w.available_count} / ${w.total_seats} boş koltuk`;
      document.getElementById('selectedSeatInfo').innerText = "Rezerve etmek için yeşil bir koltuğa tıklayın";

      // Üstten görünüşlü vagon kompartıman yerleşimi
      renderTopDownWagon(w);

      // Boş koltuk özet listesi
      const freeSeats = w.seats.filter(s => s.available);
      const freeListEl = document.getElementById('freeSeatList');
      if (freeSeats.length === 0) {
        freeListEl.innerHTML = '<span class="text-xs text-rose-400 font-medium">Bu vagonda boş koltuk yok.</span>';
      } else {
        freeListEl.innerHTML = freeSeats.map(s => `
          <button onclick="highlightSeat('${w.number}', '${s.label}', '${s.level}', ${s.id}, ${w.id}, ${w.wagon_type_id})" class="px-2 py-0.5 rounded bg-emerald-500/15 hover:bg-emerald-500/30 border border-emerald-500/30 text-emerald-300 text-xs font-bold">
            #${s.label} <span class="text-[10px] text-emerald-400/80">(L${s.level})</span>
          </button>
        `).join('');
      }
    }

    function highlightSeat(wagonNum, label, level, seatId, trainWagonId, wagonTypeId) {
      const katText = level === "1" ? "1. kat (Alt)" : (level === "2" ? "2. kat (Orta)" : "3. kat (Üst)");
      document.getElementById('selectedSeatInfo').innerText = `Seçilen: Wagon #${wagonNum} · Koltuk #${label} · ${katText} · BOŞ`;

      selectedSeatObj = {
        wagonNum, label, level,
        seat_id: seatId,
        train_wagon_id: trainWagonId,
        wagon_type_id: wagonTypeId
      };
      renderTopDownWagon(currentCheckoutData.wagons[activeWagonIdx]);

      const p = savedPassengers[0];
      document.getElementById('bookingSeatSummary').innerText = `Wagon #${wagonNum} · Koltuk #${label} (${katText})`;
      document.getElementById('bookingPassengerSummary').innerText = p ? `${p.name} ${p.surname}` : 'Kayıtlı yolcu yok';
      document.getElementById('bookingResultBox').classList.add('hidden');
      document.getElementById('bookingFeedback').classList.add('hidden');
      document.getElementById('bookingActionBox').classList.remove('hidden');
    }

    async function bookSelectedSeat() {
      if (!selectedSeatObj || !currentCheckoutData) return;
      const phone = document.getElementById('bookPhone').value.trim();
      const email = document.getElementById('bookEmail').value.trim();
      const fb = document.getElementById('bookingFeedback');
      const btn = document.getElementById('btnCreateBooking');

      if (!phone) {
        fb.className = 'text-xs p-3 rounded-xl bg-rose-500/20 text-rose-300 border border-rose-500/30';
        fb.innerText = 'Lütfen 8 haneli telefon numaranızı girin.';
        fb.classList.remove('hidden');
        return;
      }

      btn.disabled = true;
      btn.innerHTML = '<i class="fa-solid fa-spinner fa-spin"></i> Rezervasyon yapılıyor...';
      fb.classList.add('hidden');

      try {
        const res = await fetch('/api/checkout/book', {
          method: 'POST',
          headers: {'Content-Type': 'application/json'},
          body: JSON.stringify({
            checkout_href: currentCheckoutHref,
            trip_id: currentCheckoutData.trip_id,
            journey_id: currentCheckoutData.journey_id,
            seat_id: selectedSeatObj.seat_id,
            train_wagon_id: selectedSeatObj.train_wagon_id,
            wagon_type_id: selectedSeatObj.wagon_type_id,
            phone_digits: phone,
            email: email,
            bedding_type: (document.querySelector('input[name="beddingType"]:checked') || {value:'bedding'}).value,
            has_media_wifi: document.getElementById('bookWifi').checked,
            has_hygienic_supplies: document.getElementById('bookHygiene').checked,
          })
        });
        const data = await res.json();
        if (!res.ok || !data.ok) {
          throw new Error(data.detail || data.error || 'Rezervasyon oluşturulamadı');
        }

        document.getElementById('bookingNumberOut').innerText = data.bookingNumber || 'OK';
        const payLink = data.formUrl || data.payUrl || '#';
        document.getElementById('directBankLink').href = payLink;
        document.getElementById('bookingResultBox').classList.remove('hidden');
        if (payLink && payLink !== '#') {
          window.open(payLink, '_blank');
        }
      } catch (e) {
        fb.className = 'text-xs p-3 rounded-xl bg-rose-500/20 text-rose-300 border border-rose-500/30';
        fb.innerText = e.message;
        fb.classList.remove('hidden');
      } finally {
        btn.disabled = false;
        btn.innerHTML = '<i class="fa-solid fa-lock"></i> Koltuğu Rezerve Et & Banka Ödemesini Aç';
      }
    }

    function renderTopDownWagon(wagon) {
      const seats = wagon.seats || [];
      const diagram = document.getElementById('wagonDiagram');
      if (seats.length === 0) {
        diagram.innerHTML = '<div class="text-xs text-slate-400 px-4 py-6">Koltuk verisi yok</div>';
        return;
      }

      // Koltukların kat sayısını (level 1..3 veya 1..2) belirle
      const levels = new Set(seats.map(s => s.level));
      const colSize = levels.has("3") ? 3 : (levels.has("2") ? 2 : 1);
      const baySize = colSize * 2; // Bir kompartımanda karşılıklı 2 sıra

      const seatBtn = (s) => {
        if (!s) return '';
        if (s.available) {
          const isSel = selectedSeatObj && selectedSeatObj.seat_id === s.id && selectedSeatObj.train_wagon_id === wagon.id;
          const cls = isSel
            ? 'bg-emerald-500 text-slate-950 border-amber-300 ring-2 ring-amber-400 shadow-lg shadow-emerald-500/40'
            : 'bg-emerald-500/20 hover:bg-emerald-500/35 border-emerald-400 text-emerald-200 shadow-sm shadow-emerald-500/20';
          const badgeCls = isSel ? 'text-slate-900 font-bold' : 'text-emerald-300/80 font-normal';
          return `
            <button onclick="highlightSeat('${wagon.number}', '${s.label}', '${s.level}', ${s.id}, ${wagon.id}, ${wagon.wagon_type_id})"
              class="relative w-12 h-11 rounded-lg border-2 font-bold text-xs flex flex-col items-center justify-center transition cursor-pointer ${cls}">
              <span>${s.label}</span>
              <span class="absolute top-0.5 right-1 text-[9px] ${badgeCls}">${s.level}</span>
            </button>
          `;
        }
        return `
          <div title="Koltuk #${s.label} (Satılmış)"
            class="relative w-12 h-11 rounded-lg bg-slate-800/70 border border-slate-700/80 text-slate-500 text-xs flex flex-col items-center justify-center opacity-55 select-none">
            <span class="line-through">${s.label}</span>
            <span class="absolute top-0.5 right-1 text-[9px] text-slate-600">${s.level}</span>
          </div>
        `;
      };

      // Vagon başı (Tambur / Giriş)
      let html = `
        <div class="flex flex-col justify-between items-center px-2 py-1 border-r border-dashed border-slate-700 text-[10px] text-slate-500 select-none">
          <i class="fa-solid fa-door-open"></i>
          <span class="[writing-mode:vertical-rl] rotate-180 tracking-widest uppercase">Giriş</span>
          <i class="fa-solid fa-restroom"></i>
        </div>
      `;

      // Kompartımanlar (soldan sağa üstten görünüş)
      for (let i = 0; i < seats.length; i += baySize) {
        const bay = seats.slice(i, i + baySize);
        const leftCol = bay.slice(0, colSize);
        const rightCol = bay.slice(colSize, baySize);
        const bayNum = Math.floor(i / baySize) + 1;

        html += `
          <div class="flex flex-col justify-between bg-slate-950/60 border border-slate-800 rounded-xl p-2 gap-2">
            <div class="text-[10px] text-center text-slate-500 font-semibold">Bölüm ${bayNum}</div>
            <div class="flex gap-2">
              <div class="flex flex-col gap-1.5">${leftCol.map(seatBtn).join('')}</div>
              ${rightCol.length ? `<div class="flex flex-col gap-1.5">${rightCol.map(seatBtn).join('')}</div>` : ''}
            </div>
            <div class="border-t border-dashed border-slate-800 pt-1 text-[9px] text-center text-slate-600">Koridor</div>
          </div>
        `;
      }

      // Vagon sonu
      html += `
        <div class="flex flex-col justify-center items-center px-2 py-1 border-l border-dashed border-slate-700 text-[10px] text-slate-500 select-none">
          <span class="[writing-mode:vertical-rl] tracking-widest uppercase">Son</span>
        </div>
      `;

      diagram.innerHTML = html;
    }

    async function sendPhone() {
      const phone = document.getElementById('phoneInput').value.trim();
      if (!phone) return alert("Lütfen telefon numarası girin");
      const btn = document.getElementById('btnSendPhone');
      btn.disabled = true;
      btn.innerText = "Gönderiliyor...";

      try {
        const res = await fetch("/api/auth/send-phone", {
          method: "POST",
          headers: {"Content-Type": "application/json"},
          body: JSON.stringify({phone})
        });
        const data = await res.json();
        if (data.ok) {
          document.getElementById('stepPhone').classList.add('hidden');
          document.getElementById('stepOtp').classList.remove('hidden');
          showFeedback("SMS gönderildi! Telefonunuza gelen kodu girin.", "success");
        } else {
          showFeedback(data.detail || "Hata oluştu", "error");
          btn.disabled = false;
          btn.innerText = "SMS Kodu İste";
        }
      } catch (err) {
        showFeedback(err.message, "error");
        btn.disabled = false;
        btn.innerText = "SMS Kodu İste";
      }
    }

    async function verifyOtp() {
      const phone = document.getElementById('phoneInput').value.trim();
      const otp = document.getElementById('otpInput').value.trim();
      const btn = document.getElementById('btnVerifyOtp');
      btn.disabled = true;
      btn.innerText = "Doğrulanıyor...";

      try {
        const res = await fetch("/api/auth/verify-otp", {
          method: "POST",
          headers: {"Content-Type": "application/json"},
          body: JSON.stringify({phone, otp})
        });
        const data = await res.json();
        if (data.ok) {
          showFeedback("Tebrikler! Oturum başarıyla kaydedildi.", "success");
          setTimeout(() => {
            closeLoginModal();
            document.getElementById('stepPhone').classList.remove('hidden');
            document.getElementById('stepOtp').classList.add('hidden');
            btn.disabled = false;
            btn.innerText = "Girişi Tamamla";
          }, 1500);
        } else {
          showFeedback(data.message || "Kod doğrulanamadı", "error");
          btn.disabled = false;
          btn.innerText = "Girişi Tamamla";
        }
      } catch (err) {
        showFeedback(err.message, "error");
        btn.disabled = false;
        btn.innerText = "Girişi Tamamla";
      }
    }

    function showFeedback(msg, type) {
      const el = document.getElementById('loginFeedback');
      el.className = `text-xs p-2.5 rounded-lg ${type === 'success' ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30' : 'bg-rose-500/20 text-rose-400 border border-rose-500/30'}`;
      el.innerText = msg;
      el.classList.remove('hidden');
    }

    async function startMonitor() {
      const payload = {
        source: document.getElementById('source').value,
        destination: document.getElementById('destination').value,
        date: document.getElementById('dateInput').value,
        interval: parseInt(document.getElementById('interval').value) || 15,
        train: document.getElementById('trainFilter').value.trim(),
        wagon_class: document.getElementById('classFilter').value.trim(),
        fetch_seats: document.getElementById('fetchSeatsCheck').checked
      };

      await fetch("/api/monitor/start", {
        method: "POST",
        headers: {"Content-Type": "application/json"},
        body: JSON.stringify(payload)
      });
    }

    async function stopMonitor() {
      await fetch("/api/monitor/stop", { method: "POST" });
    }

    function connectSSE() {
      evtSource = new EventSource("/api/events");
      evtSource.onmessage = function(event) {
        const data = JSON.parse(event.data);
        updateUI(data);
      };
      evtSource.onerror = function() {
        setTimeout(connectSSE, 3000);
      };
    }

    function updateUI(data) {
      if (data.running) {
        document.getElementById('btnStart').classList.add('hidden');
        document.getElementById('btnStop').classList.remove('hidden');
        document.getElementById('statusPulse').className = "w-3.5 h-3.5 rounded-full bg-emerald-500 animate-ping";
      } else {
        document.getElementById('btnStart').classList.remove('hidden');
        document.getElementById('btnStop').classList.add('hidden');
        document.getElementById('statusPulse').className = "w-3.5 h-3.5 rounded-full bg-slate-600";
      }

      document.getElementById('statusText').innerText = data.last_status || "Beklemede";
      document.getElementById('lastCheckTime').innerText = "Son sorgu: " + (data.last_check_time || "Henüz yapılmadı");

      if (data.audio_alert) {
        playBeep();
      }

      if (data.logs) {
        const logBox = document.getElementById('logContainer');
        logBox.innerHTML = data.logs.map(l => {
          let col = "text-slate-400";
          if (l.level === "success") col = "text-emerald-400 font-bold";
          else if (l.level === "error") col = "text-rose-400";
          else if (l.level === "warning") col = "text-amber-400";
          return `<div class="${col}"><span class="text-slate-600">[${l.time}]</span> ${l.message}</div>`;
        }).join('');
        logBox.scrollTop = logBox.scrollHeight;
      }

      renderTrains(data.trains || [], data.source, data.destination);
    }

    function renderTrains(trains, srcId, dstId) {
      const container = document.getElementById('trainsContainer');
      const emptyEl = document.getElementById('emptyState');
      const badge = document.getElementById('resultBadge');
      const srcName = STATIONS[srcId] || `İstasyon ${srcId || '17'}`;
      const dstName = STATIONS[dstId] || `İstasyon ${dstId || '49'}`;

      if (!trains || trains.length === 0) {
        container.innerHTML = '';
        emptyEl.classList.remove('hidden');
        badge.classList.add('hidden');
        return;
      }

      emptyEl.classList.add('hidden');
      badge.classList.remove('hidden');

      container.innerHTML = trains.map(t => {
        const hasAvail = t.wagons && t.wagons.some(w => w.available);
        const cardBorder = hasAvail ? 'border-emerald-500/40 bg-slate-800/90 ticket-alert shadow-emerald-500/10' : 'border-slate-800 bg-slate-800/40';
        const trainLabel = `${t.name} №${t.no}`;

        const wagonsHtml = (t.wagons && t.wagons.length > 0) ? t.wagons.map(w => {
          if (w.available) {
            const safeHref = (w.href || '').replace(/'/g, "");
            const seatBadge = (typeof w.available_seats === 'number')
              ? `<span class="ml-1.5 px-1.5 py-0.5 rounded bg-emerald-400/20 text-emerald-300 text-[10px] font-bold">${w.available_seats} boş ýer</span>`
              : '';
            return `
              <button type="button" onclick="openSeatExplorer('${safeHref}', '${trainLabel}', '${w.class}', '${w.price}')"
                class="text-left flex items-center justify-between p-3 rounded-xl bg-emerald-500/10 hover:bg-emerald-500/20 border border-emerald-500/30 transition group w-full">
                <div>
                  <div class="flex items-center mb-1">
                    <span class="inline-block px-2 py-0.5 rounded text-[10px] font-bold bg-emerald-500 text-slate-950 uppercase">Müsait</span>
                    ${seatBadge}
                  </div>
                  <div class="text-sm font-bold text-white">${w.class}</div>
                  <div class="text-xs text-slate-400">Vagon Tipi #${w.wagon}</div>
                </div>
                <div class="text-right">
                  <div class="text-base font-extrabold text-emerald-400">${w.price} m.</div>
                  <div class="text-[11px] text-emerald-300/90 group-hover:text-emerald-200 flex items-center gap-1 justify-end">
                    Koltukları Gör <i class="fa-solid fa-table-cells text-[10px]"></i>
                  </div>
                </div>
              </button>
            `;
          } else {
            return `
              <div class="flex items-center justify-between p-3 rounded-xl bg-slate-900/60 border border-slate-800 opacity-60">
                <div>
                  <span class="inline-block px-2 py-0.5 rounded text-[10px] font-medium bg-rose-500/20 text-rose-400 mb-1">Dolu</span>
                  <div class="text-sm font-medium text-slate-300">${w.class}</div>
                  <div class="text-xs text-slate-500">Vagon Tipi #${w.wagon}</div>
                </div>
                <div class="text-xs text-slate-500 font-medium">Yer yok</div>
              </div>
            `;
          }
        }).join('') : `
          <div class="col-span-full py-4 text-center text-xs text-rose-400 bg-rose-500/5 rounded-xl border border-rose-500/10">
            <i class="fa-solid fa-ticket-simple mr-1"></i> Ähli ýerler satyldy (Tüm yerler satıldı)
          </div>
        `;

        return `
          <div class="rounded-2xl border ${cardBorder} p-5 shadow-xl space-y-4 transition">
            <div class="flex flex-wrap items-center justify-between gap-3 border-b border-slate-700/40 pb-3">
              <div class="flex items-center gap-2.5">
                <span class="w-2.5 h-2.5 rounded-full ${hasAvail ? 'bg-emerald-400' : 'bg-slate-600'}"></span>
                <span class="font-bold text-base text-white">${trainLabel}</span>
              </div>
              <div class="text-xs text-slate-400 bg-slate-900 px-3 py-1 rounded-full border border-slate-800">
                <i class="fa-regular fa-clock text-slate-500 mr-1"></i> ${t.dur}
              </div>
            </div>

            <div class="flex items-center justify-between px-2">
              <div>
                <div class="text-2xl font-black text-white tracking-tight">${t.dep}</div>
                <div class="text-xs text-slate-400">${srcName}</div>
              </div>
              <div class="flex-1 mx-6 flex items-center justify-center">
                <div class="w-full border-t border-dashed border-slate-700 relative flex items-center justify-center">
                  <i class="fa-solid fa-train text-slate-600 bg-slate-800 px-2 text-xs absolute"></i>
                </div>
              </div>
              <div class="text-right">
                <div class="text-2xl font-black text-white tracking-tight">${t.arr}</div>
                <div class="text-xs text-slate-400">${dstName}</div>
              </div>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-3 gap-3 pt-2">
              ${wagonsHtml}
            </div>
          </div>
        `;
      }).join('');
    }

    connectSSE();

    // ── EXTRAS FİYAT HESABI ────────────────────────────────────────────────────
    // Extras fiyatlari (RSC'den geldi, sabit tablo olarak gömülü):
    const EXTRAS_PRICES = {
      bedding:          5,
      one_time_bedding: 13,
      media_wifi:       5,
      hygienic:         9,
    };

    function updateExtrasPrice() {
      const beddingVal = (document.querySelector('input[name="beddingType"]:checked') || {value:'bedding'}).value;
      const wifiOn     = document.getElementById('bookWifi')?.checked ?? true;
      const hygOn      = document.getElementById('bookHygiene')?.checked ?? false;

      const beddingAmt = EXTRAS_PRICES[beddingVal] ?? 5;
      const wifiAmt    = wifiOn  ? EXTRAS_PRICES.media_wifi : 0;
      const hygAmt     = hygOn   ? EXTRAS_PRICES.hygienic   : 0;
      const total      = beddingAmt + wifiAmt + hygAmt;

      const lbl = document.getElementById('extrasTotalLabel');
      if (lbl) lbl.textContent = '+' + total + ' TMT';

      // Wifi/hijyen fiyat etiketleri (isaretli oldugunda renk degistir)
      const wifiLbl = document.getElementById('wifiPrice');
      if (wifiLbl) wifiLbl.style.opacity = wifiOn ? '1' : '0.35';
      const hygLbl = document.getElementById('hygienePrice');
      if (hygLbl)  hygLbl.style.opacity  = hygOn  ? '1' : '0.35';
    }

    // Radio butona tiklaninca da guncelle
    document.querySelectorAll('input[name="beddingType"]').forEach(r =>
      r.addEventListener('change', updateExtrasPrice)
    );
    // Ilk yuklemede hesapla
    updateExtrasPrice();

    // ── BİLETLERİM ─────────────────────────────────────────────────────────────
    function openTicketsModal() {
      document.getElementById('ticketsModal').classList.remove('hidden');
      loadMyTickets();
    }
    function closeTicketsModal() {
      document.getElementById('ticketsModal').classList.add('hidden');
    }

    async function loadMyTickets() {
      const loading = document.getElementById('ticketsLoading');
      const list    = document.getElementById('ticketsList');
      const empty   = document.getElementById('ticketsEmpty');
      const count   = document.getElementById('ticketsCount');
      loading.classList.remove('hidden');
      list.innerHTML = '';
      empty.classList.add('hidden');
      count.textContent = '';
      try {
        const res = await fetch('/api/tickets?limit=50');
        if (res.status === 401) {
          list.innerHTML = '<p class="text-center text-red-400 text-sm py-6"><i class="fa-solid fa-lock mr-2"></i>Oturum açık değil. Lütfen önce giriş yapın.</p>';
          return;
        }
        const data = await res.json();
        const tickets = data.tickets || [];
        count.textContent = tickets.length + ' bilet bulundu';
        if (tickets.length === 0) {
          empty.classList.remove('hidden');
        } else {
          list.innerHTML = tickets.map(t => {
            const statusColor = {
              'paid': 'text-emerald-400', 'confirmed': 'text-emerald-400',
              'pending': 'text-amber-400', 'cancelled': 'text-red-400',
            }[t.status] || 'text-slate-400';
            const statusIcon = {
              'paid': 'fa-circle-check', 'confirmed': 'fa-circle-check',
              'pending': 'fa-clock', 'cancelled': 'fa-circle-xmark',
            }[t.status] || 'fa-circle';
            return `
              <div class="bg-slate-900/60 border border-slate-700/60 rounded-xl p-4 space-y-2">
                <div class="flex items-center justify-between gap-2">
                  <span class="font-mono text-sm font-bold text-white tracking-wider">${t.bookingNumber || '-'}</span>
                  <span class="${statusColor} text-xs flex items-center gap-1">
                    <i class="fa-solid ${statusIcon}"></i> ${t.status || 'bilinmiyor'}
                  </span>
                </div>
                <div class="flex items-center gap-2 text-sm text-slate-200">
                  <i class="fa-solid fa-train text-emerald-400 text-xs"></i>
                  <span class="font-medium">${t.departure}</span>
                  <i class="fa-solid fa-arrow-right text-slate-500 text-xs"></i>
                  <span class="font-medium">${t.arrival}</span>
                </div>
                <div class="flex flex-wrap gap-3 text-xs text-slate-400">
                  ${t.departureDate ? `<span><i class="fa-solid fa-calendar-days mr-1 text-slate-500"></i>${t.departureDate}</span>` : ''}
                  ${t.trainNumber  ? `<span><i class="fa-solid fa-hashtag mr-1 text-slate-500"></i>Tren: ${t.trainNumber}</span>` : ''}
                  ${t.wagon        ? `<span><i class="fa-solid fa-train-tram mr-1 text-slate-500"></i>Vagon: ${t.wagon}</span>` : ''}
                  ${t.seat         ? `<span><i class="fa-solid fa-chair mr-1 text-slate-500"></i>Koltuk: ${t.seat}</span>` : ''}
                  ${t.price        ? `<span><i class="fa-solid fa-money-bill mr-1 text-slate-500"></i>${t.price} ${t.currency}</span>` : ''}
                </div>
                ${t.passenger ? `<div class="text-xs text-slate-500"><i class="fa-solid fa-user mr-1"></i>${t.passenger}</div>` : ''}
              </div>`;
          }).join('');
        }
      } catch (e) {
        list.innerHTML = '<p class="text-center text-red-400 text-sm py-6">Biletler yüklenemedi: ' + e.message + '</p>';
      } finally {
        loading.classList.add('hidden');
      }
    }
  </script>
</body>
</html>
"""

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app:app", host="127.0.0.1", port=8000, reload=True)
