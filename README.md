# osTicketAnalyzer

Panel z wynikami i statystykami zgłoszeń z **osTicketa** — dane liczy backend w PHP,
przeglądarka dostaje tylko gotowe wyniki (JSON) i rysuje z nich tabele oraz wykresy.

> **Bezpieczeństwo:** przeglądarka **nigdy** nie łączy się z bazą. Login i hasło do bazy
> siedzą wyłącznie w pliku `config.php`, który jest w `.gitignore` i **nie trafia na GitHub**.

## Jak to działa

```
Przeglądarka  ──(HTTPS, JSON)──►  api.php (PHP)  ──►  MariaDB (osTicket, localhost)
 wykresy/tabele                   liczy statystyki      hasło tylko po stronie serwera
```

Ponieważ baza na lh.pl jest na `localhost` (socket UNIX), **backend musi stać na tym
samym serwerze** co osTicket — i tam też wgrywamy ten projekt.

## Wymagania

- PHP 7.2+ z rozszerzeniem **mysqli** (na lh.pl jest PHP 7.4)
- Dostęp do bazy osTicketa (użytkownik z prawem `SELECT`)
- Apache (obsługa `.htaccess`)

## Instalacja na lh.pl (krok po kroku)

1. **Wgraj pliki** do katalogu WWW (np. `public_html/statystyki/`) — przez `git clone`
   albo FTP.

2. **Utwórz `config.php`** na serwerze (skopiuj z szablonu):

   ```bash
   cp config.example.php config.php
   ```

   i uzupełnij dane bazy (`name`, `user`, `pass`, ewentualnie `prefix`).
   Plik `config.php` jest ignorowany przez gita — zostaje tylko na serwerze.

3. **Ustaw hasło do panelu** (żeby raport nie był publiczny). Wygeneruj hash:

   ```bash
   php -r "echo password_hash('twoje-haslo', PASSWORD_DEFAULT), PHP_EOL;"
   ```

   Wklej wynik do `config.php` w `auth.password_hash`.

4. **Sprawdź instalację** — otwórz w przeglądarce `.../diagnostics.php`.
   Strona zweryfikuje połączenie, prefiks tabel, wersję osTicketa oraz wypisze
   dostępne priorytety i statusy. Gdyby prefiks był inny niż `ost_`, powie jaki ustawić.

5. **Wejdź na `index.php`** — dashboard z raportami.

## Dwa tryby podawania danych do bazy (`db.mode`)

| Tryb | Kiedy | Skąd dane do bazy |
|---|---|---|
| `prompt` | **test** | wpisujesz w **okienku w przeglądarce**; trzymane tylko w `sessionStorage`, wysyłane do backendu przez HTTPS przy każdym zapytaniu, **nic nie jest zapisywane** na serwerze ani w repo |
| `config` | **produkcja** | z `config.php` na serwerze (nikt nie wpisuje haseł ręcznie) |

> ⚠️ **Ważne — gdzie to uruchomić:** przeglądarka nie potrafi połączyć się z MySQL,
> a baza osTicketa na lh.pl stoi na `localhost`. Dlatego **backend (PHP) musi działać na
> lh.pl** — również w trybie testowym. GitHub trzyma kod, ale nie wykona zapytań do bazy.
> Test = wgraj projekt na tymczasową poddomenę lh.pl z `db.mode = 'prompt'`.

**Test krok po kroku:**
1. Wgraj pliki na poddomenę lh.pl (np. `test.twojadomena/`).
2. `cp config.example.php config.php`, ustaw `'mode' => 'prompt'` (pola `name/user/pass`
   mogą zostać puste — podasz je w okienku). Używaj tylko na **HTTPS**.
3. Wejdź na `index.php` — pojawi się okienko na dane bazy. Kliknij „Połącz i sprawdź":
   od razu zobaczysz, czy się łączy i jaką wykryto wersję/prefiks.
4. Gdy wszystko działa → zmień `'mode' => 'config'`, wpisz dane do `config.php` na stałe
   i ustaw hasło panelu. Tryb testowy przestaje pytać o dane.

## Co pokazuje panel

- **Raport główny (dla kierownika):** zamknięte zgłoszenia o wybranym priorytecie
  (domyślnie *High*) z datą i godziną zgłoszenia, datą i godziną **pierwszej odpowiedzi**
  oraz policzonym **czasem do pierwszej odpowiedzi**. Eksport do CSV (otwiera się w Excelu).
- **Wolumen zgłoszeń — utworzone vs zamknięte**: dwa osobne grupowania po dniu
  (utworzone wg `t.created`, zamknięte wg `t.closed`, każde po swojej dacie), więc
  ticket zgłoszony jednego dnia, a zamknięty tygodnie później, nie zaburza wykresu.
- Rozkład zgłoszeń wg priorytetu
- Kto obsługuje najwięcej ticketów (pracownicy) — top 12, wysokość wykresu skaluje
  się z liczbą pozycji, żeby żadna etykieta się nie chowała
- Kto zgłasza najwięcej ticketów — top 12, jak wyżej
- **Pracownicy wg działów** — rozbicie na działy z oznaczeniem, czy konto pracownika
  jest **aktywne czy nieaktywne** (`ost_staff.isactive`)
- **Globalny filtr priorytetów** (pasek filtrów u góry): rozwijana lista z
  checkboxami, domyślnie wszystkie priorytety zaznaczone. Filtruje raport główny,
  oceny (w tym rozbicie wg wymiaru) i kontrolę jakości.
- **Analityka zamkniętych ticketów** — kafelki KPI (liczba zamkniętych, średni czas
  rozwiązania, średni czas 1. odpowiedzi), rozkład wg priorytetu, średni czas
  rozwiązania wg priorytetu, zamknięte w czasie oraz zamknięte wg działu. Ta sekcja
  filtruje po **dacie zamknięcia** ticketu, reszta panelu po dacie zgłoszenia.
- **Ranking pracowników — priorytetowe zgłoszenia** (zakładka *Priorytety*): dla
  każdego agenta liczy **jednocześnie** średni czas do pierwszej odpowiedzi i średni
  czas do faktycznego zamknięcia ticketa (żeby „odpisał i zniknął" nie dawało dobrego
  wyniku). Najgorszy agent jest oznaczony czerwoną plakietką, wiersze wyraźnie powyżej
  mediany — żółtą. Klik w wiersz albo w przycisk „najgorszy przypadek" rozwija pełną
  listę ticketów danego agenta z podświetleniem tego, który najbardziej zawyżył
  średnią — więc od razu widać, czy to systemowy problem, czy pojedynczy odstający
  ticket. Filtr priorytetów i działów przez rozwijane listy z checkboxami.
- **Mapa cieplna czasów** (zakładka *Pracownicy*): tabela pracownik/użytkownik/
  zespół/oddział × priorytet (Low/Medium/High/Emergency), z przełącznikiem
  **Pierwsza odpowiedź / Otwarcie → Zamknięcie**. Kolor komórki pokazuje pozycję
  danej wartości względem innych w tej samej kolumnie priorytetu (zielony =
  szybciej, czerwony = wolniej) — dzięki porównaniu w obrębie kolumny, a nie
  globalnie, priorytety o naturalnie różnej skali czasu (np. Low vs Emergency)
  nie zniekształcają obrazu.
- **Średnia ocena wg wymiaru** (zakładka *Oceny*): to samo rozbicie
  pracownik/zespół/dział, ale dla ocen (gwiazdek) zamiast czasów — pokazuje średnią
  ocenę, liczbę i procent ocenionych ticketów oraz liczbę zamkniętych, posortowane
  od najniższej średniej.

Wszystko z filtrem zakresu dat. Kolory trzymają się jednego systemu wokół brandowej
zieleni `#44BE78`; priorytety kolorowane wg wagi (niski→zielony … krytyczny→czerwony).
Pulpit jest podzielony na zakładki: Przegląd / Priorytety / Pracownicy / Oceny / Diagnostyka.

## Skąd biorą się dane (tabele osTicketa)

| Co | Źródło |
|---|---|
| Zgłoszenie / zamknięcie | `ost_ticket.created` / `ost_ticket.closed` |
| „Zamknięty w okresie" | `ost_ticket.closed IS NOT NULL` w zakresie dat — **niezależnie od aktualnego statusu** (patrz „Uwagi" niżej) |
| Priorytet | `ost_ticket__cdata.priority` → `ost_ticket_priority` |
| Pierwsza odpowiedź | najwcześniejszy wpis agenta (`type='R'`) w `ost_thread_entry` |
| Zgłaszający / agent | `ost_user` / `ost_staff` |

## Uwagi

- **Konta techniczne wykluczone ze statystyk.** Zgłoszenia od adresów-automatów
  (noreply, systemy logowania/rejestracji itp.) nie są prawdziwymi zgłoszeniami
  klientów i potrafią zaburzać statystyki (np. robot zamykający tickety
  błyskawicznie zaniżyłby średni czas obsługi). Lista adresów jest w
  `config.php` → `accounts.excluded_submitter_emails` (domyślnie już ustawiona
  na pięć kont: `noreply@`, `noreply2@`, `logi.it@`, `rejestracja.it@`,
  `robot@meritoros.pl` — dopisz kolejne, jeśli znajdziecie więcej). Filtr
  działa na WSZYSTKICH raportach w panelu (wolumen, analityka, mapa cieplna,
  ranking, oceny, kontrola jakości) — zgłoszenia z tych adresów po prostu
  nigdzie się nie liczą. Wymaga tabeli `ost_user_email` (standardowy schemat
  osTicketa) do dopasowania adresu e-mail do zgłaszającego — jeśli jej nie
  wykryjemy, filtr nic nie robi zamiast błędu (sprawdź w Diagnostyce, sekcja
  „Konta techniczne"). Dotyczy tylko tego panelu — nie wpływa na natywne
  raporty osTicketa ani na samego osTicketa.
- **Ikona 🔁 — "sprawdź historię w osTickecie".** Oddzielna od ⏳. Pojawia się
  przy czasie rozwiązania (raport główny, Ranking priorytetowy i jego
  rozwinięcie, szczegóły ocen), gdy pierwsza odpowiedź była szybka (≤1h), ale
  do faktycznego zamknięcia minęło potem ≥24h — typowy wzorzec "ticket wrócił
  po kilku dniach z wewnętrzną notatką" (np. dopisanie do fakturowania), a nie
  prawdziwie długiej obsługi. W przeciwieństwie do ⏳ to tylko podpowiedź —
  NIE wyklucza ticketa z żadnej średniej (próg ⏳/14 dni to zupełnie inny,
  poważniejszy przypadek: ticket sprzed lat wskrzeszony nową, niezwiązaną
  sprawą). Liczy się wyłącznie z dat, które już mamy (`reports_possible_reopen_expr()`
  w `lib/reports.php`) — nie wymaga wykrywania zdarzeń "ponowne otwarcie"
  w bazie, które bywa niedostępne.
- **Spójność między zakładkami Priorytety i Pracownicy.** Te zakładki potrafiły
  pokazywać różne liczby dla tego samego pracownika/zakresu dat mimo pozornie
  identycznych filtrów — przyczyny i poprawki:
  - **Działy**: mapa cieplna domyślnie zawężała się po cichu do
    `app.default_department`, Ranking priorytetowy zawsze pokazywał wszystkie
    działy. Ujednolicone — oba domyślnie pokazują **wszystkie działy**.
  - **"Tylko aktywne konta"**: różne domyślne wartości checkboksa w obu
    zakładkach. Ujednolicone — oba domyślnie pokazują **wszystkie konta**.
  - **"Kto obsługuje/zgłasza najwięcej"** (Pracownicy) liczyło zawsze po dacie
    zgłoszenia, ignorując przełącznik „Statystyki liczone wg daty". Teraz
    respektuje ten sam przełącznik co reszta panelu.
  - **Śr. czas 1. odpowiedzi w Rankingu priorytetowym** liczył się tylko
    z ticketów zamkniętych w zakresie dat (bo cały wiersz ticketa pochodził
    z zapytania ograniczonego do zamkniętych) — inna populacja niż w mapie
    cieplnej, gdzie ta miara liczy się z ticketów, które dostały odpowiedź
    w zakresie, niezależnie od tego czy są już zamknięte. Ranking liczy to
    teraz tą samą metodą co mapa cieplna (`report_priority_first_response_tickets()`
    w `lib/reports.php`) — osobne zapytanie zakotwiczone na dacie odpowiedzi,
    niezależne od zapytania liczącego czas rozwiązania.
  - Pozostała, celowa różnica: Ranking domyślnie zawęża się do priorytetów
    "Wysoki"-podobnych (to jego sens — "priorytetowe zgłoszenia"), mapa
    cieplna pokazuje wszystkie priorytety jako osobne kolumny. To nie błąd.
- **Przełącznik „Statystyki liczone wg daty"** (pasek filtrów u góry, obok
  priorytetów): **Zamknięcia** (domyślnie) vs **Zgłoszenia**. Dotyczy raportu
  głównego i „Analityki zamkniętych ticketów" (nie dotyczy mapy cieplnej, ocen
  ani kontroli jakości — tam zakotwiczenie zostaje bez zmian). W trybie
  „Zgłoszenia" ticket liczy się do okresu, w którym POWSTAŁ, niezależnie od
  tego, czy jest już zamknięty — więc widać też tickety wciąż czekające na
  zamknięcie (nowa karta „Nadal otwartych"), a nie tylko te, które zdążyły się
  już zamknąć. Przykład zgłoszony przez kierownika: 20 ticketów założonych
  w sierpniu i zamkniętych dopiero we wrześniu — w trybie „Zamknięcia" liczą
  się do września (bo wtedy faktycznie się zamknęły), w trybie „Zgłoszenia"
  liczą się do sierpnia (bo wtedy powstały), a jeśli coś jeszcze nie zamknięte,
  widać to wprost jako „nadal otwarty" zamiast znikać z zestawienia.
- **Definicja „zamknięty w okresie" — dlaczego liczby są stabilne w czasie.**
  Wszystkie raporty „zamkniętych" ticketów (analityka, mapa cieplna, oceny, ranking
  priorytetowy, raport główny) liczą ticket jako zamknięty w danym dniu/okresie na
  podstawie samego `ost_ticket.closed`, **bez** wymogu, żeby ticket był TERAZ w
  statusie zamknięty. Wcześniej wymagaliśmy też aktualnego statusu — to dawało dwa
  realne błędy zgłoszone przez kierownika: (1) liczby niższe niż natywny raport
  „Aktywność zgłoszeń" w osTickecie, bo ticket zamknięty w danym okresie, a POTEM
  ponownie otwarty przez klienta, znikał z naszych raportów mimo że faktycznie
  został zamknięty w tym okresie; (2) mapa cieplna dawała różne wyniki dla tego
  samego zakresu dat sprawdzanego w różne dni — bo między jednym sprawdzeniem
  a drugim jakiś ticket mógł zostać ponownie otwarty i wypaść z „zamkniętych".
  Po zmianie: to, co było zamknięte w danym okresie, zostaje zamknięte w tym
  okresie na zawsze — wynik dla ustalonego zakresu dat jest identyczny bez względu
  na to, kiedy go sprawdzasz. **Uwaga:** to podnosi liczby względem poprzedniej
  wersji (doliczają się tickety później ponownie otwarte) — to oczekiwana zmiana,
  nie błąd. Dokładne dopasowanie do natywnego raportu osTicketa nie jest
  gwarantowane (nie znamy jego wewnętrznej definicji „zamknięcia" z zewnątrz), ale
  powinno być znacznie bliższe niż wcześniej.
- **Tickety „wznowione po długiej przerwie" nie psują uśrednień czasu.** Ticket
  sprzed lat, do którego klient wraca z nową, niezwiązaną sprawą (klasyczny
  przykład: „proszę o przedłużenie certyfikatu" na tickecie z 2024 roku) liczyłby
  się jako „otwarcie→zamknięcie" trwające LATA, gdyby po prostu odjąć datę
  zamknięcia od daty utworzenia. Każdy ticket, u którego ta różnica przekracza
  próg z `config.php` → `reports.max_resolution_days` (domyślnie **14 dni** —
  decyzja zespołu: ticket wznowiony po dłuższej przerwie niż dwa tygodnie to
  już raczej inna sprawa niż ciąg dalszy tej samej obsługi),
  jest wykluczany z uśrednień/sum **czasu rozwiązania** (analityka zamkniętych,
  mapa cieplna, ranking priorytetowy, raport główny) — ale nadal liczy się jako
  zamknięty (nie znika z żadnych liczników ticketów). Na surowych listach
  (raport główny, rozwinięcie agenta, kontrola jakości) taki ticket nadal jest
  widoczny, tylko oznaczony ikoną ⏳ z podpowiedzią, dlaczego jego czas jest
  pominięty w średniej.
- **Czas 1. odpowiedzi filtrowany po odstępie SAMEJ odpowiedzi, nie po dacie
  zamknięcia.** To osobny próg od czasu rozwiązania. Ze średniej 1. odpowiedzi
  pomijamy tylko tickety, w których **pierwsza odpowiedź padła dopiero po
  >14 dniach od zgłoszenia** (prawdziwy artefakt „wskrzeszenia" — np. reaktywacja
  ticketa sprzed lat). Ticket, który dostał szybką odpowiedź, ale zamknął się
  dopiero po tygodniach (norma dla priorytetu **Normal**: sprawa czeka na
  klienta/projekt), liczy się do średniej 1. odpowiedzi normalnie.
  > Wcześniejszy błąd: czas 1. odpowiedzi był wykluczany tym samym progiem co
  > rozwiązanie, czyli po dacie `created → closed`. Skutek: u agenta/działu,
  > u którego wszystkie tickety danego priorytetu zamykają się po >14 dniach,
  > średnia 1. odpowiedzi znikała całkowicie (pusta komórka „—" w Rankingu
  > priorytetowym — tylko dla „Normal", bo „Low"/„High" zamykają się szybciej).
  > Zgłoszony przypadek: Paweł R., dział IT/RPA, maj. Przykład z 2024 r.
  > (certyfikat wznowiony po 2 latach) miał pierwszą odpowiedź liczoną w minutach
  > — problemem było tylko „otwarcie→zamknięcie", więc czas 1. odpowiedzi nie
  > powinien być nim dotknięty. Patrz `reports_first_response_seconds_agg_expr()`
  > i `reports_first_response_outlier_expr()` w `lib/reports.php`.
- **Czas pierwszej odpowiedzi liczy się do miesiąca, w którym padła ODPOWIEDŹ,
  nie do miesiąca zamknięcia ticketa.** Przykład zgłoszony przez kierownika:
  ticket założony w sierpniu, pierwsza odpowiedź też w sierpniu, ale ticket
  zamknięty dopiero we wrześniu — wcześniej cały ticket (razem z czasem 1.
  odpowiedzi) trafiał do statystyk września, bo wszystko liczyliśmy po dacie
  zamknięcia. Teraz „średni czas 1. odpowiedzi" (podsumowanie, wykresy wg
  priorytetu, mapa cieplna) filtruje zakres dat po **dacie samej odpowiedzi**,
  a „średni czas rozwiązania" nadal po **dacie zamknięcia** — to dwie osobne,
  świadomie różne miary dla tego samego ticketa.
- **Czas pierwszej odpowiedzi** liczony jest jako pierwsza odpowiedź agenta (człowieka)
  w wątku. Automatyczne auto-odpowiedzi są pomijane (`staff_id > 0`). To założenie łatwo
  zmienić w `lib/reports.php`.
- Wykresy używają biblioteki **Chart.js** ładowanej z CDN. Jeśli chcesz działać całkowicie
  offline/bez CDN, można ją zwendorować lokalnie — do zrobienia w przyszłości.
- Projekt jest pomyślany rozwojowo — kolejne raporty dodaje się jako funkcję w
  `lib/reports.php` i `case` w `api.php`.
- **Responsywność:** panel działa na telefonach, tabletach, laptopach i dużych
  monitorach (Full HD i więcej). Poniżej 900px sidebar zwija się w poziomy pasek
  zakładek (przewijany), poniżej 640px filtry i kontrolki układają się w kolumnie,
  a szerokie tabele zawsze mają własny poziomy scroll (`.table-scroll`) — nigdy
  nie rozciągają całej strony. Wykresy (Chart.js) skalują się do kontenera o stałej
  wysokości (`.chart-box`), więc nie rozciągają się ani nie ściskają przy zmianie
  szerokości ekranu. Na ekranach ≥1600px treść wykorzystuje więcej dostępnej
  szerokości zamiast zostawiać puste marginesy.
- **Kontrola jakości — „szybka odpowiedź, późne zamknięcie"** (zakładka *Kontrola*):
  odsiewa tickety w klasycznym wzorcu „podsyłam i zamykam" → klient wraca po
  tygodniach/miesiącach, bo np. zapomniał pobrać plik. Suwak ustawia próg „szybkiej"
  pierwszej odpowiedzi (np. 15 min); pokazywane są tickety, gdzie odpowiedź była
  szybsza niż próg, ale faktyczne zamknięcie przyszło zauważalnie później —
  posortowane od największej rozbieżności. Działa wyłącznie na danych, które i tak
  już liczymy (czas do 1. odpowiedzi i czas do zamknięcia), więc nie zależy od
  niepewnego schematu. Jeśli baza rejestruje historię ponownych otwarć
  (`ost_thread_event`, nowsze osTickety), dokłada realne potwierdzenie „ile razy
  ticket wrócił do statusu otwarty" — wykrywane automatycznie, bez zgadywania
  nazw kolumn (patrz diagnostyka).

## Struktura projektu

```
config.example.php   # szablon konfiguracji (config.php tworzysz na serwerze)
index.php            # dashboard (HTML + wykresy)
api.php              # API JSON (liczy raporty)
diagnostics.php      # sprawdzenie połączenia i schematu bazy
login.php / logout.php
lib/                 # backend: db, schema, auth, reports, bootstrap
assets/              # app.js, styles.css
.htaccess            # ochrona plików wrażliwych
```
