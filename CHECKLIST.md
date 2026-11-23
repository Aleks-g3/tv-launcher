# Checklista — Start TV przed testem na TV

Budowanie i wgranie: `.\scripts\install.ps1 -Build`. Najpierw włącz usługę dostępności, potem sprawdzaj
klawisze. Test bez pilota: sekcja 7.

Sekcję 2 (MENU) sprawdzisz tylko pilotem sparowanym bezpośrednio z urządzeniem. `adb shell input keyevent`
oraz klawisze po HDMI-CEC (pilot telewizora) docierają do aplikacji przez `InputManager`, z pominięciem filtra
dostępności — usługa ich nie widzi.

## 1. Instalacja i start

- [ ] APK wgrywa się, a launcher startuje bez crasha (`adb shell am start -n pl.aleks.starttv/.MainActivity`).
- [ ] Po zimnym starcie widać oba kafelki od razu — bez migotania i bez pustego ekranu.
- [ ] Na ekranie głównym Google TV aplikacja ma nazwę „Start TV” i baner.

## 2. Globalne MENU (usługa dostępności)

- [ ] „Start TV” jest widoczna w **Ustawienia → System → Dostępność** i daje się włączyć.
- [ ] MENU w MAGENTA TV przenosi do launchera (focus na MAGENTA TV).
- [ ] MENU w wPOLSCE24 (YouTube TV) przenosi do launchera.
- [ ] Powrót jest szybki — ekran wraca z tła, bez zimnego startu, bez mignięcia kafelków.
- [ ] MENU na ekranie launchera nie jest przechwytywane (usługa przepuszcza klawisz, nic się nie dzieje).
- [ ] Po wyłączeniu usługi MENU nic nie robi, a launcher działa normalnie.
- [ ] Testuj pilotem sparowanym z urządzeniem (Bluetooth/IR). Pilot telewizora po HDMI-CEC nie sprawdzi tej
      sekcji: ◀/▶/OK sterują kafelkami, ale usługa nie dostaje żadnego zdarzenia.

## 3. Kafelki i uruchamianie

- [ ] OK na MAGENTA TV uruchamia `com.pl.tmobile.magentatv`.
- [ ] Gdy MAGENTA TV nie jest zainstalowana: Toast + karta aplikacji w Google Play.
- [ ] OK na wPOLSCE24 otwiera transmisję w aplikacji YouTube TV.
- [ ] Gdy YouTube TV nie ma: transmisja otwiera się w dowolnej aplikacji obsługującej link.
- [ ] Gdy nie ma żadnej aplikacji do obsługi linku: Toast zamiast crasha.

## 4. Fokus i wygląd

- [ ] Biała ramka focusu jest widoczna na kafelku 1 po starcie.
- [ ] ◀/▶ przełącza kafelki w obie strony, w pętli, bez martwych punktów.
- [ ] Stan `pressed` widać przy wciśnięciu OK (zimny start aplikacji docelowej).
- [ ] Tytuły i podtytuły są czytelne z ~3 m, nic nie jest ucięte na krawędziach (overscan).

## 5. Cykl życia i powrót

- [ ] Powrót z uruchomionej aplikacji przywraca focus na kafelku 1.
- [ ] BACK na kafelkach nic nie robi — ekran zostaje, bez migotania (`OnBackPressedCallback`).
- [ ] Overlay systemowy (szybkie ustawienia, asystent) nie gubi focusu.
- [ ] Ekran wyłączony i włączony: launcher wraca z kafelkami.
- [ ] Wymuszone zatrzymanie aplikacji, potem HOME w MAGENTA TV: launcher startuje od zera, ale z kafelkami.

## 5a. Ekran główny (HOME)

- [ ] `adb shell cmd role add-role-holder android.app.role.HOME pl.aleks.starttv` — rola przypisana.
- [ ] `pm disable-user --user 0 com.google.android.apps.tv.launcherx` i `… com.google.android.tungsten.setupwraith`
      — oba pakiety wyłączone.
- [ ] `resolve-activity` dla `MAIN`+`HOME` wskazuje `pl.aleks.starttv/.MainActivity`.
- [ ] HOME w MAGENTA TV wraca na kafelki, bez zimnego startu.
- [ ] HOME w YouTube TV wraca na kafelki.
- [ ] Po restarcie TV od razu widać kafelki.
- [ ] `pm enable` obu pakietów przywraca ekran główny Google TV.

## 6. Dostępność

- [ ] TalkBack włączony nie blokuje MENU (tylko jedna usługa może filtrować klawisze — sprawdź, która wygrywa).
- [ ] TalkBack czyta każdy kafelek raz, z opisem „MAGENTA TV – Sport i Republika”, „wPOLSCE24 – Darmowy Stream”.
- [ ] Usługa w Ustawieniach ma opis i nie prosi o dostęp do treści innych aplikacji.

## 7. Test bez pilota (ADB)

`adb shell input keyevent` wstrzykuje zdarzenia z pominięciem filtra dostępności, więc nie da się tą drogą
sprawdzić MENU — zdarzenie nigdy nie dotrze do usługi. Sekcja 2 wymaga pilota z klawiszem MENU.
Navigację, uruchamianie kafelków i powrót sprawdzisz bez pilota:

```bash
adb shell input keyevent 21   # ◀
adb shell input keyevent 22   # ▶
adb shell input keyevent 23   # OK / DPAD_CENTER
adb shell input keyevent 4    # BACK
adb shell input keyevent 3    # HOME
```

Włączenie usługi z ADB (zamiast klikanie w Ustawieniach):

```bash
adb shell settings put secure enabled_accessibility_services pl.aleks.starttv/.MenuKeyAccessibilityService
adb shell settings put secure accessibility_enabled 1
```

Podgląd, co jest włączone: `adb shell settings get secure enabled_accessibility_services`.

## Kryterium odrzucenia

- [ ] Jeśli MENU nie dociera do usługi z pilota, usługa jest bezużyteczna
      i trzeba wrócić do punktu wyjścia (albo dołożyć inny klawisz, np. `KEYCODE_SETTINGS`).

## Znane ryzyko

- Przejście do launchera wstrzymuje aplikację, z której wracasz (stream w MAGENTA TV się zatrzyma).
- Tylko jedna usługa w systemie może filtrować klawisze — przy włączonym TalkBacku MENU może nie docierać.
- Klawisze po HDMI-CEC (pilot telewizora) nie docierają do usługi dostępności w ogóle, więc na Chromecast HD
  skrót MENU nie zadziała — tę rolę przejmuje ekran główny (sekcja 5a).
- Wyłączony launcher Google TV znika razem z rekomendacjami i wyszukiwaniem; powrót wymaga `pm enable`
  (albo włączenia aplikacji **Launcher** w Ustawieniach) i restartu.
