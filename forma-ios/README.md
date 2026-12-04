# Forma na iPhone'a

Natywna aplikacja iOS z Formą: plan treningowy, dieta, sen, zakupy i lodówka. W porównaniu ze stroną ma dodatkowo:

- **Apple Zdrowie:** kroki z dzisiaj, sen z ostatnich nocy, waga (odczyt i zapis)
- **Przypomnienia:** posiłki, ostatnia kawa, „za godzinę do łóżka”, „czas spać”
- **Skaner kodów kreskowych** na żywo z aparatu (baza Open Food Facts)
- **Dane zapisane w telefonie**, w pliku aplikacji

Potrzebujesz: Maca z **Xcode 16 lub nowszym** (za darmo z App Store), kabla do iPhone'a i Apple ID.

---

## Sposób A: Xcode (najprościej i najpewniej z Apple Zdrowie)

1. Pobierz projekt: **wik60.github.io/forma/Forma-iOS.zip** i rozpakuj.
2. Otwórz `Forma.xcodeproj` w Xcode.
3. Kliknij **Forma** (niebieska ikona po lewej), potem zakładkę **Signing & Capabilities**.
   - **Team:** wybierz swoje Apple ID (*Personal Team*). Jeśli go nie ma, wybierz **Add an Account…** i zaloguj się.
   - Jeśli pojawi się błąd o Bundle Identifier, zmień `com.wik60.forma` na coś unikalnego, np. `com.wiktor.forma2`.
4. Na iPhonie: **Ustawienia → Prywatność i ochrona → Tryb dewelopera → włącz** (telefon się zrestartuje).
5. Podłącz iPhone'a kablem, wybierz go na górze Xcode i kliknij **▶︎**.
6. Pierwszy raz: **Ustawienia → Ogólne → VPN i zarządzanie urządzeniem → Twoje Apple ID → Ufaj**.
7. Otwórz Formę, wejdź w **Profil**, potem kliknij **Połącz z Apple Zdrowie** i **Włącz przypomnienia**.

Z darmowym kontem aplikacja działa **7 dni**. Potem podłącz telefon i znowu kliknij ▶︎. Dane zostają.

## Sposób B: SideStore (odświeżanie bez komputera)

1. Zainstaluj SideStore według oficjalnej instrukcji: **https://docs.sidestore.io**
   - Na Macu użyjesz **iloader**, na iPhonie aplikacji **LocalDevVPN**.
2. Na Macu, w rozpakowanym folderze, otwórz Terminal i wpisz:
   ```
   bash make_ipa.sh
   ```
   Powstanie plik **Forma.ipa**.
3. Wyślij `Forma.ipa` na iPhone'a (AirDrop albo iCloud Drive).
4. W SideStore wejdź w **My Apps → +** i wybierz `Forma.ipa`. Włączony LocalDevVPN jest wymagany.
5. SideStore sam odświeża aplikację co kilka dni przez Wi‑Fi, wystarczy że LocalDevVPN jest włączony.

**Uwaga o Apple Zdrowie w SideStore:** przy darmowym koncie SideStore może nie przenieść uprawnienia HealthKit. Wtedy przycisk „Połącz z Apple Zdrowie” zwróci błąd, a cała reszta (plan, dieta, sen, przypomnienia, skaner) działa normalnie. Jeśli Zdrowie jest dla Ciebie ważne, używaj sposobu A.

---

## Aktualizacja aplikacji

Strona aplikacji to plik `Forma/index.html`. Gdy dostaniesz nową wersję Formy, podmień ten plik i zbuduj jeszcze raz (▶︎ albo `./make_ipa.sh`). Skrypt sam kopiuje najnowszy `../forma/index.html`, jeśli projekt leży w repo `wik60.github.io`.

## Gdy coś nie działa

- **„Failed to register bundle identifier”:** zmień Bundle Identifier (krok A3).
- **„Untrusted Developer”:** zaufaj Apple ID (krok A6).
- **„Developer Mode required”:** włącz tryb dewelopera (krok A4).
- **Limit 3 aplikacji:** darmowe Apple ID pozwala na 3 wgrane aplikacje naraz (SideStore też się liczy).
