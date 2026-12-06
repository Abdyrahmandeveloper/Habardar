# Play Store / App Store listing draft

Fill in `[CONTACT_EMAIL]` in `assets/legal/*.md` and here before submitting, and
publish the legal texts at a public URL (the same Markdown files can be hosted
as static pages).

## Identity

- App name: **Demirýol**
- Package: `tm.demiryol.app`
- Category: Travel & Local
- Contains ads: no
- In-app purchases: no

## Short description (80 chars)

- TM: `Demirýol biletlerini gözläň, orun gözegçiligi we bilet alarmy.`
- RU: `Поиск билетов, отслеживание мест и оповещение о билетах.`
- EN: `Search railway tickets, watch seats and get a loud ticket alarm.`

## Full description

**Türkmençe**

Demirýol — Türkmenistanyň demir ýol biletlerini gözlemek üçin programma.
Ugra we senäni saýlaň, otlylary we boş orunlary görüň, islän wagon synpyňyzy
süzüň. Bilet çykmadyk bolsa, gözegçiligi açyň: programma barlap durar we bilet
peýda bolan badyna sesli, titrewük bildiriş iberer. Saklanan ýolagçylar bilen
brony çalt dolduryň we biletleriňizi şol bir ýerde saklaň.

Bilet satyşy we töleg `railway.gov.tm` saýtynda bolýar. Bu programma resmi däl.

**Русский**

Demirýol — приложение для поиска железнодорожных билетов Туркменистана.
Выберите маршрут и дату, посмотрите поезда и свободные места, отфильтруйте
тип вагона. Если билетов нет, включите отслеживание: приложение будет
проверять наличие и сразу пришлёт громкое уведомление с вибрацией. Сохранённые
пассажиры ускоряют бронирование, а билеты хранятся в одном месте.

Продажа и оплата билетов — на `railway.gov.tm`. Приложение неофициальное.

**English**

Demirýol is a companion app for Turkmenistan railway tickets. Pick a route and
date, browse trains and free seats, and filter by coach class. When nothing is
available, start a tracker: the app keeps checking and fires a loud, vibrating
notification the moment seats appear. Saved passengers speed up checkout and
your bookings stay in one place.

Tickets are sold and paid for on `railway.gov.tm`. This app is unofficial.

## Data safety answers (Play Console)

| Question | Answer |
| --- | --- |
| Does the app collect or share user data? | Data is processed on-device and sent to `railway.gov.tm` only to fulfil the user's request. No data is sent to the developer's servers. |
| Personal info | Name, date of birth, gender, government ID/passport number, phone number — collected for booking, encrypted at rest on device, not shared with third parties. |
| Financial info | Not collected by the app (payment happens in the browser on `railway.gov.tm`). |
| Data deletion | Available in-app: Profile → Delete data (`assets/legal/data_deletion.md`). |
| Data encrypted in transit | Yes (HTTPS). |

## Screenshot checklist

1. Home screen with the ticket alarm card filled in.
2. Trains list with free-seat counts.
3. Seat map with two seats selected.
4. Ticket alarm notification on the lock screen.
5. Tickets tab with the QR sheet open.

## Content rating / notes

- No ads, no user-generated content, no location tracking.
- Declare the app as an **unofficial client** in the description (already done
  above) and keep the legal pages publicly reachable.
