# Start TV

[![CI](https://github.com/Aleks-g3/tv-launcher/actions/workflows/ci.yml/badge.svg)](https://github.com/Aleks-g3/tv-launcher/actions/workflows/ci.yml)

Prosty launcher-agregator dla Android TV / Google TV (m.in. Chromecast z Google TV), napisany w Kotlinie.
Ekran składa się z dwóch dużych kafelków obsługiwanych wyłącznie pilotem (D-Pad + OK). Opcjonalna
usługa dostępności pozwala dodatkowo przywołać launcher klawiszem **MENU** z dowolnej aplikacji
(pilot sparowany z urządzeniem, nie klawisze przekazywane po HDMI-CEC):

| Kafelek | Tytuł | Podtytuł | Akcja |
| --- | --- | --- | --- |
| 1 | MAGENTA TV | Sport i Republika | uruchamia aplikację `com.pl.tmobile.magentatv`, a gdy jej nie ma — otwiera Google Play |
| 2 | wPOLSCE24 | Darmowy Stream | otwiera transmisję na żywo `https://www.youtube.com/@TelewizjawPolsce24/live` w aplikacji `com.google.android.youtube.tv`, z fallbackiem do dowolnej aplikacji obsługującej link |

## Zrzuty ekranu

| MAGENTA TV (focus) | wPOLSCE24 (focus) |
| --- | --- |
| ![Kafelek MAGENTA TV w stanie focusu](docs/starttv-magenta.webp) | ![Kafelek wPOLSCE24 w stanie focusu](docs/starttv-wpolsce.webp) |

Zrzuty z emulatora Android 16 (API 36) w rozdzielczości 1920×1080.

## Wymagania

- JDK 17
- Android SDK z platformą **API 36** (compileSdk/targetSdk 36, minSdk 23)
- Gradle pobierany automatycznie przez wrapper (9.9.3) i AGP 9.5.3 z wbudowanym Kotlinem

`local.properties` (ścieżka do SDK) jest plikiem lokalnym i nie trafia do repozytorium:

```properties
sdk.dir=C\:\\Users\\<użytkownik>\\AppData\\Local\\Android\\Sdk
```

## Budowanie

```bash
./gradlew assembleDebug
```

Windows (PowerShell):

```powershell
$env:JAVA_HOME="C:\Program Files\Java\jdk-17"
.\gradlew.bat assembleDebug
```

APK: `app/build/outputs/apk/debug/app-debug.apk`

Pozostałe przydatne zadania:

```bash
./gradlew lintDebug      # analiza statyczna
./gradlew assembleRelease
```

`assembleRelease` wymaga skonfigurowania własnego keystore (`signingConfigs`) — w obecnej konfiguracji minifikacja jest wyłączona, a build release nie jest podpisany.

## Testy

```bash
./gradlew testDebugUnitTest
```

9 testów JUnit + Robolectric:

- budowanie intentów — YouTube TV, zwykły stream, `market://`, Play Store,
- kliknięcia kafelków — uruchomienie zainstalowanej aplikacji oraz fallback do sklepu,
- blokada przycisku **Back**,
- flaga `isInForeground` sterowana cyklem życia aktywności.

Logika intentów jest w `LauncherIntents`, poza `MainActivity`, dzięki czemu jest testowalna bez uruchamiania UI.

## CI

`.github/workflows/ci.yml` uruchamia na JDK 17: `lintDebug`, `testDebugUnitTest` i `assembleDebug`, a gotowy APK publikuje jako artifact `app-debug`.

## Instalacja na Chromecast z Google TV

W telewizorze: **Ustawienia → System → Informacje** → 7× w „Android TV OS build”, następnie
**Ustawienia → System → Opcje programisty → Debugowanie USB** (lub **Debugowanie przez sieć** na
Androidzie 11+). PC i TV muszą być w tej samej sieci.

### Skrypt instalacyjny (Windows)

```powershell
.\scripts\install.ps1 -Build
```

Bez `-TvIp` skrypt sam wyszukuje telewizor w sieci lokalnej: skanuje porty Cast (`8009`)
i ADB (`5555`) w podsieciach interfejsów z bramą domyślną, a nazwę urządzenia pobiera
z `http://<IP>:8008/setup/eureka_info`. Gdy znajdzie kilka urządzeń, wypisuje numerowaną
listę i prosi o wybór. Port ADB bierze z `adb mdns services`, jeśli urządzenie działa w trybie
„Debugowanie przez sieć”, inaczej używa `-Port` (domyślnie `5555`). Następnie instaluje APK
i uruchamia aplikację. Adres można też podać jawnie:

```powershell
.\scripts\install.ps1 -TvIp 192.168.1.50 -Build
```

| Parametr | Opis |
| --- | --- |
| `-TvIp` | adres IP telewizora; pominięcie włącza automatyczne wyszukiwanie w sieci |
| `-Port` | port ADB używany, gdy urządzenie nie ogłasza się przez mDNS, domyślnie `5555` |
| `-Build` | uruchamia `assembleDebug` przed instalacją |
| `-ApkPath` | wskazuje własny plik APK |

Wymaga `adb` w `PATH` albo zmiennej `ANDROID_SDK_ROOT`; przy pierwszym połączeniu zaakceptuj
okno „Zezwalaj na debugowanie USB” na ekranie TV. Wyszukiwanie w sieci działa, gdy PC i TV
są w tej samej podsieci.

### Debugowanie przez sieć (Android 11+)

Chromecast z Google TV nie wystawia portu `5555`, gdy włączone jest „Debugowanie przez sieć”.
Skrypt odczytuje wtedy aktualny port z `adb mdns services` (`_adb-tls-connect._tcp`), więc nie
trzeba go znać. Przed pierwszym połączeniem urządzenie trzeba sparować:

1. TV: **Opcje programisty → Debugowanie przez sieć → Paruj urządzenie za pomocą kodu parowania**.
2. PC: `adb pair <IP>:<port> <kod>` — port parowania pokazuje ekran TV (widoczny też w
   `adb mdns services` jako `_adb-tls-pairing._tcp`).
3. `.\scripts\install.ps1` — łączy się już bez kodu.

Parowanie jest jednorazowe; po restarcie TV zmienia się tylko port połączenia, który skrypt
wykrywa sam.

### Ręcznie przez ADB

```bash
adb connect <IP_TV>:5555
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n pl.aleks.starttv/.MainActivity
```

Aplikacja pojawia się na ekranie głównym Google TV dzięki kategorii `LEANBACK_LAUNCHER`
i banerowi telewizyjnemu `res/drawable-xhdpi/tv_banner.png` (320 × 180 px, wymóg launchera).

### Ekran główny (HOME)

Start TV deklaruje też kategorię `HOME`, więc może zastąpić ekran główny Google TV. Dzięki temu **HOME**
na pilocie wraca na kafelki z dowolnej aplikacji (także z MAGENTA TV i YouTube) — filtrem klawiszy tego nie
osiągniesz, bo klawisze z pilota TV po HDMI-CEC omijają usługi dostępności.

Konfiguracja (jednorazowo, po wgraniu APK):

```powershell
adb shell cmd role add-role-holder android.app.role.HOME pl.aleks.starttv
adb shell pm disable-user --user 0 com.google.android.apps.tv.launcherx
adb shell pm disable-user --user 0 com.google.android.tungsten.setupwraith
```

Wybór HOME rozstrzyga priorytet kandydatów systemowych (`android:priority` w filtrze aplikacji platforma ignoruje
i raportuje 0): launcher Google TV ma priorytet 2, a kreator konfiguracji (`setupwraith`) 1. Dopiero gdy oba są
wyłączone, decyduje rola `android.app.role.HOME` — bez niej remis ze Start TV (oba priorytet 0) wygrywa MAGENTA TV,
która też deklaruje `HOME`. Samo `cmd package set-home-activity` nie wystarcza.

Koszt: znika ekran główny Google TV z rekomendacjami i wyszukiwaniem. Powrót do stanu wyjściowego:

```powershell
adb shell pm enable com.google.android.apps.tv.launcherx
adb shell pm enable com.google.android.tungsten.setupwraith
```

Bez ADB ten sam efekt daje włączenie wyłączonych aplikacji w **Ustawienia → Aplikacje → Zobacz wszystkie
aplikacje**. Gdyby Start TV zniknęło z urządzenia, HOME prowadzi do zapasowego ekranu z Ustawieniami, więc
zawsze da się to odwrócić.

## Struktura

```
app/
├── build.gradle.kts
└── src/main/
    ├── AndroidManifest.xml
    ├── java/pl/aleks/starttv/
    │   ├── MainActivity.kt              # kafelki, fokus, uruchamianie aplikacji
    │   └── MenuKeyAccessibilityService.kt # opcjonalny globalny klawisz MENU
    └── res/
        ├── drawable/
        │   ├── ic_launcher.xml          # ikona aplikacji (wektor)
        │   ├── tile_magenta_tv.xml      # tło kafelka 1 (#E20074 -> #B0005B)
        │   ├── tile_wpolsce24.xml       # tło kafelka 2 (#1F3A60 -> #15294A)
        │   └── tile_selector.xml        # StateListDrawable: focus / pressed / default
        ├── drawable-xhdpi/tv_banner.png # baner TV 320x180
        ├── layout/activity_main.xml
        ├── values/                      # colors, dimens, strings, themes
        ├── xml/accessibility_menu_key.xml # konfiguracja usługi filtrującej klawisze
        └── xml/data_extraction_rules.xml
scripts/
└── install.ps1                          # wyszukiwanie TV w sieci i instalacja APK przez ADB
```

## Implementacja

- **Układ** — poziomy `LinearLayout` z tłem `#121212`, keyline 48 dp (bezpieczny obszar overscanu) i dwoma kafelkami `layout_weight="1"`.
  Do paddingu dodawane są insety systemowe, więc układ nie nachodzi na paski systemowe na urządzeniach innych niż TV.
- **Fokus D-Pada** — oba kafelki mają `focusable`/`focusableInTouchMode`, jawną nawigację `nextFocusLeft`/`nextFocusRight`
  (lewo/prawo przełącza kafelki w pętli, bez martwych punktów) oraz wyłączone domyślne podświetlenie systemowe.
  Kafelek 1 dostaje focus po dołączeniu do hierarchii widoków (`doOnAttach { requestFocus() }`), a `onResume` przywraca go po powrocie z innej aplikacji.
- **Wskaźnik fokusu** — `tile_selector.xml` (używany jako `android:foreground`) rysuje białą ramkę 6 dp
  i delikatne rozjaśnienie tła; stan `focused + pressed` przyciemnia kafelek, żeby wciśnięcie OK było widoczne
  podczas zimnego startu aplikacji docelowej.
- **Ekran główny (HOME)** — manifest deklaruje kategorię `HOME` (z `directBootAware`, `launchMode="singleTask"` i `stateNotNeeded`), więc aplikacja może pełnić rolę ekranu głównego. `MainActivity` przechwytuje BACK przez `OnBackPressedCallback`, żeby ekran główny nie kończył się i nie mrugał.
- **Globalne MENU** — `MenuKeyAccessibilityService` deklaruje `canRequestFilterKeyEvents` i `flagRequestFilterKeyEvents`,
  więc dostaje `KEYCODE_MENU` **przed** aplikacjami: konsumuje go i uruchamia `MainActivity`
  (`FLAG_ACTIVITY_NEW_TASK or FLAG_ACTIVITY_SINGLE_TOP`). Start aktywności z tła jest dozwolony, bo usługa jest
  wiązana przez system; `MainActivity.isInForeground` pilnuje, by klawisz nie był przechwytywany na ekranie launchera.
- **Dostępność** — kafelki mają `contentDescription` („MAGENTA TV – Sport i Republika”, „wPOLSCE24 – Darmowy Stream”),
  a teksty potomne są wyłączone z drzewa dostępności, aby TalkBack nie czytał ich dwukrotnie.
- **Widoczność pakietów (Android 11+)** — `MainActivity` używa `getLaunchIntentForPackage` i `setPackage`,
  dlatego manifest zawiera sekcję `<queries>` z `com.pl.tmobile.magentatv` i `com.google.android.youtube.tv`.
  Bez niej oba wywołania zwracałyby `null`/`ActivityNotFoundException` na Google TV.
- **Ścieżki awaryjne** — każdy `startActivity` jest zabezpieczony `try-catch (ActivityNotFoundException)`;
  brak MagentaTV → `Toast` + `market://details?id=com.pl.tmobile.magentatv`
  z fallbackiem na kartę aplikacji w Google Play;
  brak YouTube TV → ten sam link bez wymuszania pakietu.

## Globalny klawisz MENU (opcjonalnie)

Aby **MENU** przywoływał launcher także wtedy, gdy na ekranie działa inna aplikacja (np. MAGENTA TV),
włącz usługę dostępności:

1. TV: **Ustawienia → System → Dostępność → Start TV** i włącz usługę.
2. MENU w dowolnej aplikacji przenosi do launchera z kafelkami.

Bez włączonej usługi launcher działa normalnie — MENU na jego ekranie nie ma wtedy żadnej funkcji.

Działa tylko z pilotem sparowanym bezpośrednio z urządzeniem (Bluetooth/IR — np. pilot Chromecast z Google TV).
Klawisze przekazywane po **HDMI-CEC** (pilot telewizora sterujący Chromecastem przez Anynet+/CEC) system
wstrzykuje przez `InputManager`, z pominięciem filtra dostępności, więc usługa ich nie widzi: na Chromecast HD
z pilotem Samsunga skrót MENU nie zadziała, mimo że ◀/▶/OK normalnie sterują kafelkami.

Ograniczenia:

- w systemie tylko jedna usługa może filtrować klawisze; jeśli TalkBack też to robi, MENU może nie docierać;
- przechwycone MENU nie trafia do aplikacji, która była na ekranie, a samo przejście do launchera wstrzymuje ją
  (stream w MAGENTA TV zostanie zatrzymany);
- weryfikacja MENU wymaga fizycznego pilota z tym klawiszem — `adb shell input keyevent 82` wstrzykuje zdarzenia
  tą samą drogą co CEC, więc nie testuje usługi.

## Checklista weryfikacji

Ręczne sprawdzenie na telewizorze (ekran główny, globalne MENU, sterowanie kafelkami, fokus): [CHECKLIST.md](CHECKLIST.md).

## Uwagi

- Identyfikator pakietu MagentaTV to `com.pl.tmobile.magentatv` (T-Mobile Polska S.A.) — wersja `pl.tmobile.magentatv`
  nie istnieje w Google Play, więc poprawiony identyfikator jest używany zarówno w kodzie, jak i w `<queries>`.
  Aplikacja jest oficjalnie dostępna również na telewizorach i przystawkach z Android TV.
- Fallback sklepu prowadzi bezpośrednio do karty aplikacji:
  `https://play.google.com/store/apps/details?id=com.pl.tmobile.magentatv`.
- Kafelek 2 otwiera transmisję na żywo kanału (`/@TelewizjawPolsce24/live`); gdy kanał nie nadaje,
  YouTube pokaże jego stronę. Adres transmisji można podmienić w stałej `WPOLSCE24_STREAM_URL`.
- Aplikacja nie deklaruje uprawnienia `INTERNET` — wszystkie treści otwierane są w zewnętrznych aplikacjach.
- Kanały w MAGENTA TV zmienia się **cyframi** z pilota (klawiatura numeryczna / „123”): aplikacja pokazuje
  wpisany numer i przełącza kanał. Klawisze **CH+/CH−** pilota telewizora obsługują tuner TV — przełączają
  źródło na „TV” i nie są przekazywane po HDMI-CEC, więc nie da się nimi zappingować w aplikacji.
- Sterowanie kanałami głosem nie jest zaimplementowane: na testowanym Chromecast HD Asystent rozpoznaje mowę
  (`FINAL_RESULT` w logach), ale nie wykonuje poleceń — `provider.OPEN` kończy się `RESULT_FULFILLED_APP_CONTROL`
  bez uruchomienia aplikacji, także przy włączonym launcherze Google TV. Do tego MAGENTA TV nie udostępnia
  żadnego API kanałów (tylko cyfry, zamknięty provider wyszukiwania za uprawnieniem `GLOBAL_SEARCH` i deep linki
  sterowane z CMS).
- Usługa dostępności nie czyta treści innych aplikacji: nie deklaruje `canRetrieveWindowContent`, a z klawiszy
  interesuje ją wyłącznie `KEYCODE_MENU`. System pozwala ją włączyć ręcznie i tylko wtedy działa.
