# Alert Szkolny – od czego zacząć

Paczka zawiera **kod aplikacji i pustą bazę danych** (`baza/schemat.sql`). Nie ma w niej żadnych danych uczniów,
kont, haseł ani kluczy – każda instalacja tworzy własne. Po instalacji szkoła tylko wgrywa swoje dane
(import z Excela/CSV z dziennika elektronicznego).

## Wymagania hostingu – ważne

- **Serwer z Node.js 22 lub nowszym** – VPS albo hosting z obsługą aplikacji Node.js.
  **Zwykły hosting stron WWW (PHP, FTP) nie wystarczy.**
- **PostgreSQL 14 lub nowszy** (najlepiej 16). MySQL nie jest obsługiwany.
- **Adres z HTTPS**, np. `alert.twojaszkola.pl` (bez HTTPS na telefonach nie działa praca bez zasięgu).
- Serwer **poza budynkiem szkoły**, w Polsce/UE, z umową powierzenia danych (RODO).
- Konto w bramce SMS należące do szkoły: SMSAPI, SMS-fly albo SerwerSMS.

Przykład: VPS 2 GB RAM, Ubuntu 24.04. Pełna instrukcja krok po kroku: **[docs/WDROZENIE.md](docs/WDROZENIE.md)**.

## Instalacja w skrócie

```bash
# 1. Pusta baza PostgreSQL (nazwa i hasło dowolne), potem struktura tabel:
psql -d alert -f baza/schemat.sql

# 2. Zależności i konfiguracja
npm ci
npm run setup                          # tworzy .env z nowymi kluczami szyfrowania
#    w .env uzupełnij: DATABASE_URL, APP_URL (adres https), NODE_ENV=production, dane bramki SMS

# 3. Tylko jeśli w kroku 1 NIE wgrano baza/schemat.sql – tabele tworzy wtedy samo polecenie:
npm run db:deploy

# 4. Budowanie i start (usługa systemd i Caddy dla HTTPS: katalog deploy/)
npm run build
npm start

# 5. Pierwsze konto administratora (wypisze hasło tymczasowe)
npm run admin:create -- jan.kowalski@szkola.pl "Jan Kowalski"
```

Przy pierwszym starcie aplikacja sama dodaje szablony SMS i rodzaje zdarzeń.

**Kopia klucza:** plik `.env` zawiera klucze szyfrowania numerów telefonów. Bez nich numerów nie da się odczytać –
zachowaj kopię `.env` w bezpiecznym miejscu, oddzielnie od kopii bazy. Nigdy nie wysyłaj go e-mailem.

## Potem w aplikacji (szkoła)

1. Administrator loguje się, ustawia weryfikację dwuetapową, nowe hasło i PIN alarmowy („Moje konto”).
2. **Dane szkoły** – nazwa do SMS, telefon kontaktowy, nadawca SMS.
3. **Import danych** – uczniowie z telefonami rodziców, nauczyciele (wzory w `sample-data/`).
4. **Punkty zbiórki** i przypisanie ich do **Klas**.
5. **Użytkownicy** – konta dyrekcji i nauczycieli.
6. **Test SMS**, potem ćwiczenia (bez SMS-ów do rodziców) – [docs/PILOTAZ.md](docs/PILOTAZ.md).

Opis funkcji: [README.md](README.md) · RODO: [docs/RODO.md](docs/RODO.md)
