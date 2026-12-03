import 'package:meta/meta.dart';

/// Official station catalog supported by the Demirýol backend & `railway.gov.tm`.
@immutable
final class StationOption {
  const StationOption({
    required this.id,
    required this.name,
    this.titleRu = '',
    this.titleEn = '',
  });

  factory StationOption.fromJson(Map<String, Object?> json) {
    final id = (json['id'] ?? '').toString().trim();
    final rawTitle =
        (json['title'] ?? json['title_tm'] ?? json['name'] ?? '').toString().trim();
    return StationOption(
      id: id,
      name: rawTitle.isNotEmpty ? rawTitle : id,
      titleRu: (json['title_ru'] ?? json['titleRu'] ?? '').toString().trim(),
      titleEn: (json['title_en'] ?? json['titleEn'] ?? '').toString().trim(),
    );
  }

  final String id;
  final String name;
  final String titleRu;
  final String titleEn;

  String get title => name;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': name,
        'title_ru': titleRu,
        'title_en': titleEn,
      };
}

/// Priority stations surfaced first in dropdowns & pickers:
/// Aşgabat (17), Türkmenabat (49), Mary (32), Daşoguz (27), Türkmenbaşy (4).
const List<String> priorityStationIds = ['17', '49', '32', '27', '4'];

bool isPriorityStationId(String id) => priorityStationIds.contains(id);

/// Sorts stations placing the 5 priority hubs first in canonical order,
/// followed by all remaining stations alphabetically.
List<StationOption> sortStationsWithPriority(List<StationOption> stations) {
  final priorityMap = <String, int>{
    for (var i = 0; i < priorityStationIds.length; i++)
      priorityStationIds[i]: i,
  };
  final byId = <String, StationOption>{};
  for (final s in stations) {
    if (s.id.isNotEmpty) {
      byId[s.id] = s;
    }
  }
  final deduped = byId.values.toList();
  deduped.sort((a, b) {
    final pa = priorityMap[a.id];
    final pb = priorityMap[b.id];
    if (pa != null && pb != null) return pa.compareTo(pb);
    if (pa != null) return -1;
    if (pb != null) return 1;

    final fa = foldTurkmen(a.name.toLowerCase());
    final fb = foldTurkmen(b.name.toLowerCase());
    final cmp = fa.compareTo(fb);
    if (cmp != 0) return cmp;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return List.unmodifiable(deduped);
}

/// All 142 stations synced from `railway.gov.tm`.
const List<StationOption> officialStations = [
  StationOption(id: '4', name: 'Türkmenbaşy', titleRu: 'Туркменбашы', titleEn: 'Turkmenbashy'),
  StationOption(id: '5', name: 'Guşa', titleRu: 'Гуша', titleEn: 'Gusha'),
  StationOption(id: '6', name: 'Belek', titleRu: 'Белек', titleEn: 'Belek'),
  StationOption(id: '7', name: 'Jebel', titleRu: 'Джебель', titleEn: 'Jebel'),
  StationOption(id: '8', name: 'Balkanabat', titleRu: 'Балканабат', titleEn: 'Balkanabat'),
  StationOption(id: '9', name: 'Akjaguýma', titleRu: 'Акжагюма', titleEn: 'Akjaguyma'),
  StationOption(id: '10', name: 'Bereket', titleRu: 'Берекет', titleEn: 'Bereket'),
  StationOption(id: '11', name: 'Uzynsuw', titleRu: 'Узынсув', titleEn: 'Uzynsuw'),
  StationOption(id: '12', name: 'Gyzylarbat', titleRu: 'Кизиларбат', titleEn: 'Gyzylarbat'),
  StationOption(id: '13', name: 'Bamy', titleRu: 'Бамы', titleEn: 'Bamy'),
  StationOption(id: '14', name: 'Arçman', titleRu: 'Арчман', titleEn: 'Archman'),
  StationOption(id: '15', name: 'Bäherden', titleRu: 'Бахерден', titleEn: 'Baherden'),
  StationOption(id: '16', name: 'Gökdepe', titleRu: 'Гёкдепе', titleEn: 'Gokdepe'),
  StationOption(id: '17', name: 'Aşgabat', titleRu: 'Ашхабад', titleEn: 'Ashgabat'),
  StationOption(id: '18', name: 'Änew', titleRu: 'Аннау', titleEn: 'Anew'),
  StationOption(id: '19', name: 'Gäwers', titleRu: 'Гяверс', titleEn: 'Gawers'),
  StationOption(id: '20', name: 'Ýaşlyk', titleRu: 'Яшлык', titleEn: 'Yashlyk'),
  StationOption(id: '21', name: 'Artyk', titleRu: 'Артык', titleEn: 'Artyk'),
  StationOption(id: '22', name: 'Gowşut', titleRu: 'Говшут', titleEn: 'Gowshut'),
  StationOption(id: '23', name: 'Kaka', titleRu: 'Кака', titleEn: 'Kaka'),
  StationOption(id: '24', name: 'Duşak', titleRu: 'Душак', titleEn: 'Dushak'),
  StationOption(id: '25', name: 'Köneürgenç', titleRu: 'Кюнеургенч', titleEn: 'Koneurgench'),
  StationOption(id: '26', name: 'Lawak', titleRu: 'Лавак', titleEn: 'Lawak'),
  StationOption(id: '27', name: 'Daşoguz', titleRu: 'Дашогуз', titleEn: 'Dashoguz'),
  StationOption(id: '28', name: 'Görogly', titleRu: 'Гёроглы', titleEn: 'Gorogly'),
  StationOption(id: '29', name: 'Tejen', titleRu: 'Теджен', titleEn: 'Tejen'),
  StationOption(id: '30', name: 'Altyn sährä', titleRu: 'Алтын сяхра', titleEn: 'Altyn sahra'),
  StationOption(id: '31', name: 'Garybata', titleRu: 'Гарыбата', titleEn: 'Garybata'),
  StationOption(id: '32', name: 'Mary', titleRu: 'Мары', titleEn: 'Mary'),
  StationOption(id: '33', name: 'Semenik', titleRu: 'Семеник', titleEn: 'Semenik'),
  StationOption(id: '34', name: 'Talhatanbaba', titleRu: 'Талхатанбаба', titleEn: 'Talhatanbaba'),
  StationOption(id: '35', name: 'Ýolöten', titleRu: 'Иолотань', titleEn: 'Yoloten'),
  StationOption(id: '36', name: 'Soltanbent', titleRu: 'Солтанбент', titleEn: 'Soltanbent'),
  StationOption(id: '37', name: 'Ymambaba', titleRu: 'Ымамбаба', titleEn: 'Ymambaba'),
  StationOption(id: '38', name: 'Sandykgaçy', titleRu: 'Сандыкгачы', titleEn: 'Sandykgachy'),
  StationOption(id: '39', name: 'Saryýazy', titleRu: 'Сарыязы', titleEn: 'Saryyazy'),
  StationOption(id: '40', name: 'Daşköpri', titleRu: 'Дашкопри', titleEn: 'Dashkopri'),
  StationOption(id: '41', name: 'Tagtabazar', titleRu: 'Тагтабазар', titleEn: 'Tagtabazar'),
  StationOption(id: '42', name: 'Galaýmor', titleRu: 'Галаймор', titleEn: 'Galaymor'),
  StationOption(id: '43', name: 'Çemenibit', titleRu: 'Чеменибит', titleEn: 'Chemenibit'),
  StationOption(id: '44', name: 'Serhetabat', titleRu: 'Серхетабад', titleEn: 'Serhetabat'),
  StationOption(id: '45', name: 'Baýramaly', titleRu: 'Байрамалы', titleEn: 'Bayramaly'),
  StationOption(id: '46', name: 'Zähmet', titleRu: 'Захмет', titleEn: 'Zahmet'),
  StationOption(id: '47', name: 'Üçaji', titleRu: 'Учаджы', titleEn: 'Uchaji'),
  StationOption(id: '48', name: 'Repetek', titleRu: 'Репетек', titleEn: 'Repetek'),
  StationOption(id: '49', name: 'Türkmenabat', titleRu: 'Туркменабад', titleEn: 'Turkmenabat'),
  StationOption(id: '50', name: 'Farap', titleRu: 'Фараб', titleEn: 'Farap'),
  StationOption(id: '51', name: 'Boýnyuzyn', titleRu: 'Бойныузын', titleEn: 'Boynyuzyn'),
  StationOption(id: '52', name: 'Dänew', titleRu: 'Дейнау', titleEn: 'Danew'),
  StationOption(id: '53', name: 'Galkynyş', titleRu: 'Галкыныш', titleEn: 'Galkynysh'),
  StationOption(id: '54', name: 'Seýdi', titleRu: 'Сейди', titleEn: 'Seydi'),
  StationOption(id: '55', name: 'Gabakly', titleRu: 'Габаклы', titleEn: 'Gabakly'),
  StationOption(id: '57', name: 'Gazojak', titleRu: 'Газоджак', titleEn: 'Gazojak'),
  StationOption(id: '58', name: 'Zerger', titleRu: 'Зергер', titleEn: 'Zerger'),
  StationOption(id: '59', name: 'Saýat', titleRu: 'Саят', titleEn: 'Sayat'),
  StationOption(id: '60', name: 'Garabekewül', titleRu: 'Гарабекаул', titleEn: 'Garabekewul'),
  StationOption(id: '61', name: 'Pelwert', titleRu: 'Пелверт', titleEn: 'Pelwert'),
  StationOption(id: '62', name: 'Halaç', titleRu: 'Халач', titleEn: 'Halach'),
  StationOption(id: '63', name: 'Atamyrat', titleRu: 'Атамырат', titleEn: 'Atamyrat'),
  StationOption(id: '64', name: 'Amyderýa', titleRu: 'Амударья', titleEn: 'Amyderya'),
  StationOption(id: '65', name: 'Mukry', titleRu: 'Мукры', titleEn: 'Mukry'),
  StationOption(id: '66', name: 'Köýtendag', titleRu: 'Койтендаг', titleEn: 'Koytendag'),
  StationOption(id: '67', name: 'Kelif', titleRu: 'Келиф', titleEn: 'Kelif'),
  StationOption(id: '68', name: 'Etrek', titleRu: 'Этрек', titleEn: 'Etrek'),
  StationOption(id: '69', name: 'Dörtguýy', titleRu: 'Дортгуйы', titleEn: 'Dortguyy'),
  StationOption(id: '70', name: 'Kerki', titleRu: 'Керки', titleEn: 'Kerki'),
  StationOption(id: '71', name: 'Içoguz', titleRu: 'Ичогуз', titleEn: 'Ichoguz'),
  StationOption(id: '72', name: 'Ruhnama', titleRu: 'Рухнама', titleEn: 'Ruhnama'),
  StationOption(id: '73', name: 'Andalyp', titleRu: 'Андалып', titleEn: 'Andalyp'),
  StationOption(id: '74', name: 'Oguzabat', titleRu: 'Огузабат', titleEn: 'Oguzabat'),
  StationOption(id: '75', name: 'Şaumýan', titleRu: 'Шаумян', titleEn: 'Shaumyan'),
  StationOption(id: '76', name: 'Isgender', titleRu: 'Искендер', titleEn: 'Isgender'),
  StationOption(id: '77', name: 'Kelete', titleRu: 'Келете', titleEn: 'Kelete'),
  StationOption(id: '78', name: 'Goç', titleRu: 'Гоч', titleEn: 'Goch'),
  StationOption(id: '79', name: 'Janahyr', titleRu: 'Джанахыр', titleEn: 'Janahyr'),
  StationOption(id: '80', name: 'Arkaç', titleRu: 'Аркач', titleEn: 'Arkach'),
  StationOption(id: '81', name: 'Aýdyň', titleRu: 'Айдын', titleEn: 'Aydyn'),
  StationOption(id: '82', name: 'Garatengir', titleRu: 'Гаратенгир', titleEn: 'Garatengir'),
  StationOption(id: '83', name: 'Ýangaja', titleRu: 'Янгаджа', titleEn: 'Yangaja'),
  StationOption(id: '84', name: 'Kerwen', titleRu: 'Кервен', titleEn: 'Kerwen'),
  StationOption(id: '85', name: 'Ýerbent', titleRu: 'Ербент', titleEn: 'Yerbent'),
  StationOption(id: '86', name: 'Düýeli', titleRu: 'Дюели', titleEn: 'Duyeli'),
  StationOption(id: '87', name: 'Gurbangala', titleRu: 'Гурбангала', titleEn: 'Gurbangala'),
  StationOption(id: '88', name: 'Çigajy', titleRu: 'Чигаджы', titleEn: 'Chigajy'),
  StationOption(id: '89', name: 'Peski', titleRu: 'Пески', titleEn: 'Peski'),
  StationOption(id: '90', name: 'Garawulguýy', titleRu: 'Гаравулгуйы', titleEn: 'Garawulguyy'),
  StationOption(id: '91', name: 'Balhana', titleRu: 'Балхана', titleEn: 'Balhana'),
  StationOption(id: '92', name: 'Halkabat', titleRu: 'Халкабат', titleEn: 'Halkabat'),
  StationOption(id: '93', name: 'Kükürtli', titleRu: 'Кукуртли', titleEn: 'Kukurtli'),
  StationOption(id: '94', name: 'Darganata', titleRu: 'Дарганата', titleEn: 'Darganata'),
  StationOption(id: '95', name: 'Lebap', titleRu: 'Лебап', titleEn: 'Lebap'),
  StationOption(id: '96', name: 'Sazakin', titleRu: 'Сазакин', titleEn: 'Sazakin'),
  StationOption(id: '97', name: 'Aksuw', titleRu: 'Аксув', titleEn: 'Aksuw'),
  StationOption(id: '98', name: 'Babadurmaz', titleRu: 'Бабадурмаз', titleEn: 'Babadurmaz'),
  StationOption(id: '99', name: 'Armansagat', titleRu: 'Армансагат', titleEn: 'Armansagat'),
  StationOption(id: '100', name: 'Takyr', titleRu: 'Такыр', titleEn: 'Takyr'),
  StationOption(id: '101', name: 'Göksüýri', titleRu: 'Гёксюри', titleEn: 'Goksuyri'),
  StationOption(id: '102', name: 'Däneata', titleRu: 'Дянеата', titleEn: 'Daneata'),
  StationOption(id: '103', name: 'Döwletýar', titleRu: 'Довлетяр', titleEn: 'Dowletyar'),
  StationOption(id: '104', name: 'Bugdaýly', titleRu: 'Бугдайлы', titleEn: 'Bugdayly'),
  StationOption(id: '105', name: 'Balguýy', titleRu: 'Балгуйы', titleEn: 'Balguyy'),
  StationOption(id: '106', name: 'Madow', titleRu: 'Мадов', titleEn: 'Madow'),
  StationOption(id: '107', name: 'Akjadepe', titleRu: 'Акжадепе', titleEn: 'Akjadepe'),
  StationOption(id: '108', name: 'Maýski', titleRu: 'Майский', titleEn: 'Mayski'),
  StationOption(id: '109', name: 'Sähra', titleRu: 'Сахра', titleEn: 'Sahra'),
  StationOption(id: '110', name: 'Altyn köl', titleRu: 'Алтын кёл', titleEn: 'Altyn kol'),
  StationOption(id: '111', name: 'Tahiýataş', titleRu: 'Тахияташ', titleEn: 'Tahiyatash'),
  StationOption(id: '112', name: 'Akmaýanyň ýoly', titleRu: 'Акмаянын елы', titleEn: 'Akmayanyn yoly'),
  StationOption(id: '113', name: 'Şamülki', titleRu: 'Шамулки', titleEn: 'Shamulki'),
  StationOption(id: '114', name: 'Şasenem', titleRu: 'Шасенем', titleEn: 'Shasenem'),
  StationOption(id: '115', name: 'Altyn asyr', titleRu: 'Алтын асыр', titleEn: 'Altyn asyr'),
  StationOption(id: '116', name: 'Sarahs', titleRu: 'Сарахс', titleEn: 'Sarahs'),
  StationOption(id: '117', name: 'Ata', titleRu: 'Ата', titleEn: 'Ata'),
  StationOption(id: '118', name: 'Oguzhan', titleRu: 'Огузхан', titleEn: 'Oguzhan'),
  StationOption(id: '119', name: 'Gulanly', titleRu: 'Гуланлы', titleEn: 'Gulanly'),
  StationOption(id: '120', name: 'Ak ýol', titleRu: 'Ак ел', titleEn: 'Ak yol'),
  StationOption(id: '121', name: 'Arzuw', titleRu: 'Арзув', titleEn: 'Arzuw'),
  StationOption(id: '122', name: 'Ýasga', titleRu: 'Ясга', titleEn: 'Yasga'),
  StationOption(id: '123', name: 'Burgun', titleRu: 'Бургун', titleEn: 'Burgun'),
  StationOption(id: '124', name: 'Uzboý', titleRu: 'Узбой', titleEn: 'Uzboy'),
  StationOption(id: '125', name: 'Gökdere', titleRu: 'Гокдере', titleEn: 'Gokdere'),
  StationOption(id: '126', name: 'Gyzylgaýa', titleRu: 'Гызылгая', titleEn: 'Gyzylgaya'),
  StationOption(id: '127', name: 'Awlamyş', titleRu: 'Авламыш', titleEn: 'Awlamysh'),
  StationOption(id: '128', name: 'Ärsarybaba', titleRu: 'Арсарыбаба', titleEn: 'Arsarybaba'),
  StationOption(id: '129', name: 'Berkararlyk', titleRu: 'Беркарарлык', titleEn: 'Berkararlyk'),
  StationOption(id: '130', name: 'Hazar', titleRu: 'Хазар', titleEn: 'Hazar'),
  StationOption(id: '131', name: 'Kuwwat', titleRu: 'Кувват', titleEn: 'Kuwwat'),
  StationOption(id: '132', name: 'Parahat', titleRu: 'Парахат', titleEn: 'Parahat'),
  StationOption(id: '133', name: 'Polatly', titleRu: 'Полатлы', titleEn: 'Polatly'),
  StationOption(id: '134', name: 'Şanly', titleRu: 'Шанлы', titleEn: 'Shanly'),
  StationOption(id: '135', name: 'Serhetýaka', titleRu: 'Серхетяка', titleEn: 'Serhetyaka'),
  StationOption(id: '136', name: 'Zarpçy', titleRu: 'Зарпчы', titleEn: 'Zarpchy'),
  StationOption(id: '137', name: 'Maslahat', titleRu: 'Маслахат', titleEn: 'Maslahat'),
  StationOption(id: '138', name: 'Kerkiçi', titleRu: 'Керкичи', titleEn: 'Kerkichi'),
  StationOption(id: '139', name: 'Daşrabat', titleRu: 'Дашрабат', titleEn: 'Dashrabat'),
  StationOption(id: '140', name: 'Akýaýla', titleRu: 'Акяйла', titleEn: 'Akyayla'),
  StationOption(id: '141', name: 'Ymamnazar', titleRu: 'Имамназар', titleEn: 'Ymamnazar'),
  StationOption(id: '142', name: 'Tellimerjen', titleRu: 'Талимерджен', titleEn: 'Tellimerjen'),
  StationOption(id: '143', name: 'Burguçy', titleRu: 'Бургучы', titleEn: 'Burguchy'),
  StationOption(id: '144', name: 'Azatlyk', titleRu: 'Азатлык', titleEn: 'Azatlyk'),
  StationOption(id: '145', name: 'RZD. 156', titleRu: 'РЗД. 156', titleEn: 'RZD. 156'),
  StationOption(id: '146', name: 'Owadandepe', titleRu: 'Овадандепе', titleEn: 'Owadandepe'),
];

List<StationOption> _activeStations = sortStationsWithPriority(officialStations);

/// Current runtime station list sorted with priority hubs first and all others
/// alphabetically.
List<StationOption> get activeStations => _activeStations;

/// Replaces the runtime station catalog with [stations] when non-empty.
void updateActiveStations(List<StationOption> stations) {
  if (stations.isEmpty) return;
  _activeStations = sortStationsWithPriority(stations);
}

/// Returns the display name for a station [id], falling back to [id] if unknown.
String stationNameForId(String id) {
  for (final station in _activeStations) {
    if (station.id == id) return station.name;
  }
  return id;
}

/// Returns whether [station] matches a search [query] across Turkmen, Russian,
/// English names or station ID (diacritic-insensitive).
bool stationMatchesQuery(StationOption station, String query) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return true;
  if (station.id == trimmed) return true;

  final foldedQuery = foldTurkmen(trimmed.toLowerCase());
  final fields = [
    station.name,
    station.titleEn,
    station.titleRu,
    station.id,
  ];
  return fields.any(
    (field) =>
        field.isNotEmpty &&
        foldTurkmen(field.toLowerCase()).contains(foldedQuery),
  );
}

/// Resolves a user-entered station name or numeric ID to its backend station ID.
/// Returns `null` when [input] cannot be mapped to a known station.
String? resolveStationId(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  for (final station in _activeStations) {
    if (station.id == trimmed) return station.id;
  }

  final folded = foldTurkmen(trimmed.toLowerCase());
  for (final station in _activeStations) {
    final candidates = [
      station.name,
      station.titleEn,
      station.titleRu,
    ];
    for (final c in candidates) {
      if (c.isEmpty) continue;
      final stationFolded = foldTurkmen(c.toLowerCase());
      if (stationFolded == folded || stationFolded.startsWith(folded)) {
        return station.id;
      }
    }
  }
  return null;
}

/// Normalizes Turkmen diacritics for case- and accent-insensitive matching.
String foldTurkmen(String value) => value
    .replaceAll('ş', 's')
    .replaceAll('ý', 'y')
    .replaceAll('ň', 'n')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ä', 'a')
    .replaceAll('ž', 'z')
    .replaceAll('ç', 'c');

/// Normalizes a phone string into the 8-digit local Turkmen number expected by
/// `/api/auth/send-phone` and `/api/auth/verify-otp`. Returns `null` if invalid.
String? normalizeTurkmenPhone(String raw) {
  final digitsOnly = raw.replaceAll(RegExp(r'\D'), '');
  if (digitsOnly.length == 8) return digitsOnly;
  if (digitsOnly.length == 11 && digitsOnly.startsWith('993')) {
    return digitsOnly.substring(3);
  }
  return null;
}

/// Formats an 8-digit phone number for display as `+993 XX XX XX XX`.
String formatTurkmenPhoneDisplay(String phone8) {
  final normalized = normalizeTurkmenPhone(phone8) ?? phone8;
  if (normalized.length != 8) return '+993 $normalized';
  return '+993 ${normalized.substring(0, 2)} ${normalized.substring(2, 4)} '
      '${normalized.substring(4, 6)} ${normalized.substring(6, 8)}';
}

/// Formats a [DateTime] into `YYYY-MM-DD` required by all API endpoints.
String formatApiDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parses `YYYY-MM-DD` safely, returning `null` on invalid format.
DateTime? tryParseApiDate(String raw) {
  final trimmed = raw.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) return null;
  return DateTime.tryParse(trimmed);
}

/// Formats `YYYY-MM-DD` for compact Turkmen UI display (e.g. `01 Dek`).
String formatDisplayDateShort(String apiDate) {
  final parsed = tryParseApiDate(apiDate);
  if (parsed == null) return apiDate;
  const months = [
    'Ýan',
    'Few',
    'Mar',
    'Apr',
    'Maý',
    'Iýun',
    'Iýul',
    'Awg',
    'Sen',
    'Okt',
    'Noý',
    'Dek',
  ];
  return '${parsed.day.toString().padLeft(2, '0')} ${months[parsed.month - 1]}';
}
