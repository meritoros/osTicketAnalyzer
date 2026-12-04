# osTicketAnalyzer — z czego korzystamy w bazie osTicketa

Dokument dla zespołu, który odtwarza tę analitykę w innym narzędziu (Fabric).
Dwie części: (1) tabele i kolumny, które faktycznie czytamy, (2) logika
biznesowa — czyli to, co naprawdę trzeba odtworzyć wiernie, bo same nazwy
kolumn nic nie znaczą bez tych reguł. Część 2 jest ważniejsza niż część 1.

Prefiks tabel w naszej instalacji: `ost_` (konfigurowalny, standard osTicketa).
Wszystkie nazwy niżej podane bez prefiksu — doklej `ost_` z przodu.

---

## 1. Tabele i kolumny

### `ticket` — serce wszystkiego, alias `t`
| Kolumna | Użycie |
|---|---|
| `ticket_id` | klucz główny, łączenie z `ticket__cdata.ticket_id` |
| `number` | numer widoczny dla użytkownika (ten z adresu URL ticketa) |
| `created` | data/godzina zgłoszenia — punkt odniesienia dla WSZYSTKICH czasów (odpowiedź, rozwiązanie liczone *od tego momentu*) |
| `closed` | data/godzina (ostatniego) zamknięcia; `NULL` = ticket wciąż otwarty |
| `status_id` | FK → `ticket_status.id` |
| `priority_id` | FK → `ticket_priority.priority_id` — **tylko w starszych instalacjach**; nowsze trzymają priorytet w `ticket__cdata.priority` (patrz niżej, sekcja 2.I) |
| `user_id` | FK → `user.id` — zgłaszający |
| `staff_id` | FK → `staff.staff_id` — przypisany pracownik (`0`/`NULL` = nieprzypisany) |
| `dept_id` | FK → `department.id` |
| `team_id` | FK → `team.team_id` |
| `isoverdue` | opcjonalna (sprawdzamy, czy istnieje) — przeterminowanie, tylko w kohorcie porównawczej z natywnym raportem osTicketa |

### `ticket_status` — alias `s`
| Kolumna | Użycie |
|---|---|
| `id` | PK |
| `name` | nazwa statusu (wyświetlana) |
| `state` | **kluczowe**: `'open'` / `'closed'` / inne — to na tym polu, nie na `name`, opiera się cała logika "co jest otwarte/zamknięte" |

### `ticket_priority` — alias `pr`
| Kolumna | Użycie |
|---|---|
| `priority_id` | PK |
| `priority` | krótki kod (np. `high`) — używany do rozpoznania "priorytetu wysokiego" po nazwie (regex, patrz 2.I) |
| `priority_desc` | pełna nazwa wyświetlana |
| `priority_color` | kolor z osTicketa (fallback, gdy nie rozpoznamy priorytetu po nazwie) |
| `priority_urgency` | liczba — sortowanie kolumn w mapie cieplnej i domyślny wybór "wysokich" priorytetów |

### `ticket__cdata` — alias `cd` (OPCJONALNA, zależna od wersji osTicketa)
| Kolumna | Użycie |
|---|---|
| `ticket_id` | FK → `ticket.ticket_id` |
| `priority` | **w nowszych osTicketach to tu jest priorytet**, nie w `ticket.priority_id` — wykrywane automatycznie |
| `subject` | temat ticketa (do wyświetlenia) |
| *(dynamiczna kolumna oceny)* | nazwa zależy od instalacji — patrz 2.J |

### `thread` — alias `th`
| Kolumna | Użycie |
|---|---|
| `id` | PK, łączony dalej z `thread_entry.thread_id` |
| `object_id` | FK → `ticket.ticket_id`, gdy `object_type = 'T'` |
| `object_type` | filtrujemy zawsze na `'T'` (wątek ticketa, nie np. zadania) |

### `thread_entry` — alias `te`, **podstawa liczenia "pierwszej odpowiedzi"**
| Kolumna | Użycie |
|---|---|
| `thread_id` | FK → `thread.id` |
| `created` | czas wpisu |
| `type` | filtrujemy na `'R'` = odpowiedź pracownika widoczna dla klienta. Inne typy w schemacie osTicketa: `'M'` = wiadomość klienta, `'N'` = notatka wewnętrzna — **obie świadomie pomijane**, notatki wewnętrzne NIE wpływają na czas odpowiedzi |
| `staff_id` | wymagamy `> 0` — odrzuca automaty/system |

**Reguła:** `pierwsza_odpowiedź = MIN(created)` ze wszystkich wpisów danego wątku, gdzie `type='R' AND staff_id>0`.

### `user` — alias `u`
| Kolumna | Użycie |
|---|---|
| `id` | PK |
| `name` | nazwa zgłaszającego do wyświetlenia |

### `user_email` — alias `ue` (wykrywana defensywnie, może nie istnieć)
| Kolumna | Użycie |
|---|---|
| `user_id` | FK → `user.id` |
| `address` | adres e-mail — porównywany z listą kont technicznych do wykluczenia (patrz 2.H) |

### `staff` — alias `st`
| Kolumna | Użycie |
|---|---|
| `staff_id` | PK |
| `firstname`, `lastname` | sklejane do wyświetlenia |
| `isactive` | `0`/`1` — filtr "tylko aktywne konta" |
| `dept_id` | FK → `department.id` |
| `username`, `email` | tylko w rozbiciu "Pracownicy wg działów", wyświetlane |

### `department` — alias `d`
`id`, `name`.

### `team` — alias `tm`
`team_id`, `name`.

### `form_field` — tylko diagnostyka
`name`, `label`, `type` — używane WYŁĄCZNIE do automatycznego znalezienia kolumny z oceną (gwiazdki), patrz 2.J. Nie występuje w żadnym raporcie.

### `config` — tylko diagnostyka
`namespace`, `key`, `value` — odczyt wersji osTicketa (`namespace='core', key='version'`).

### `thread_event` — best-effort, OPCJONALNA, tylko zakładka "Kontrola jakości"
Nazwy kolumn **nie są zakładane na sztywno** — wykrywane w locie:
- kolumna łącząca z wątkiem: pierwsza pasująca z `thread_id` / `object_id` / `ticket_id`
- kolumna czasu: pierwsza pasująca z `timestamp` / `created` / `time` / `date` / `created_at` / `event_time`
- kolumna z typem zdarzenia: skanujemy WSZYSTKIE kolumny tekstowe tej tabeli i szukamy takiej, w której którykolwiek wiersz pasuje do `LIKE '%reopen%'`

To rozwiązanie bywa zawodne (zależnie od wersji osTicketa/wtyczek) — jeśli się nie uda, funkcja zwraca `null` i kolumna "Ponownie otwarte" pokazuje "brak danych", reszta aplikacji działa dalej normalnie.

---

## 2. Logika biznesowa (to jest ważniejsze niż lista kolumn)

### A. Dwa sposoby liczenia "do którego okresu należy ticket" (przełącznik w UI)
- **`closed` (domyślny)** — ticket liczy się do okresu na podstawie `ticket.closed`, **niezależnie od aktualnego `status_id`**. Nawet jeśli klient później odświeżył sprawę i ticket wrócił do statusu otwartego, nadal liczy się jako zamknięty w tamtym okresie. Dzięki temu wynik dla ustalonego zakresu dat jest **trwały w czasie** — sprawdzony dziś da to samo za miesiąc.
- **`created`** — ticket liczy się do okresu na podstawie `ticket.created`, niezależnie czy jest już zamknięty. Dodatkowo liczymy, ile z takiej kohorty jest już zamkniętych, a ile wciąż czeka.

Obie wersje istnieją równolegle (przełącznik w interfejsie); nie ma jednej "prawdziwej" odpowiedzi — to świadoma decyzja biznesowa którą metodą liczyć.

### B. Czas pierwszej odpowiedzi ma SWÓJ WŁASNY, inny zakotwiczony termin
`czas_1_odpowiedzi = TIMESTAMPDIFF(SECOND, ticket.created, pierwsza_odpowiedź)`

Przy liczeniu średnich **per miesiąc/priorytet/dział** ta miara jest filtrowana po dacie SAMEJ ODPOWIEDZI, nie po dacie zamknięcia ani utworzenia. Przykład: ticket założony w sierpniu, odpowiedź też w sierpniu, ale zamknięty we wrześniu — czas 1. odpowiedzi ma zasilić statystykę **sierpnia**, nie września. To był realny błąd zgłoszony przez klienta i jest teraz poprawiony konsekwentnie we wszystkich miejscach, które tę miarę liczą.

### C. Czas rozwiązania
`czas_rozwiązania = TIMESTAMPDIFF(SECOND, ticket.created, ticket.closed)` — tylko gdy `closed IS NOT NULL`.

### D. Próg ⏳ "wznowiony po długiej przerwie" — `reports.max_resolution_days` (domyślnie **14 dni**)
Jeśli `DATEDIFF(ticket.closed, ticket.created) > 14`, ticket jest oznaczany flagą i **wykluczany z KAŻDEJ średniej/sumy czasowej** (i czasu rozwiązania, i czasu 1. odpowiedzi) — ale **nadal liczy się do liczby ticketów**. Powód: klient wracający po latach do starego ticketa z zupełnie nową sprawą (klasyczny przykład: "proszę o przedłużenie certyfikatu" na tickecie sprzed 2 lat) potrafi zawyżyć średnią o miesiące, mimo że realna praca trwała chwilę. Na surowych listach taki ticket nadal widać, tylko oznaczony ikoną ⏳.

**To jest najważniejsza reguła biznesowa w całym projekcie — jeśli ktoś ją pominie, wszystkie średnie czasowe będą się różnić od naszych.**

### E. Ikona 🔁 — osobny, nie wykluczający sygnał
Gdy `czas_1_odpowiedzi <= 3600s` (1h) ORAZ `(closed − pierwsza_odpowiedź) >= 86400s` (24h) — pokazujemy ostrzeżenie "sprawdź historię w osTickecie", **bez wykluczania ticketa z niczego**. To inny, słabszy sygnał niż próg D — łapie np. ticket zamknięty w 4 minuty, do którego kolega dopisał notatkę o fakturowaniu 3 dni później.

### F. Konta techniczne — `accounts.excluded_submitter_emails`
Lista adresów e-mail (domyślnie 5: `noreply@`, `noreply2@`, `logi.it@`, `rejestracja.it@`, `robot@meritoros.pl`) — tickety zgłoszone z tych adresów są **całkowicie wykluczone ze WSZYSTKICH raportów** (nie liczą się nawet do liczby ticketów). Dopasowanie po `user_email.address` przez `user_id` ticketa.

### G. Autodetekcja źródła priorytetu
Sprawdzamy w kolejności: czy `ticket__cdata.priority` istnieje → jeśli tak, priorytet jest TAM (nowsze osTickety); inaczej `ticket.priority_id` (starsze). Nigdy nie zakładamy na sztywno.

### H. Autodetekcja kolumny z oceną (gwiazdki)
Kolejność: (1) nadpisanie ręczne w configu, (2) szukanie w `form_field.name`/`label` wzorca `ocen|gwiazd|rating|star`, (3) skan nazw kolumn `ticket__cdata` po tym samym wzorcu. Wartość: jeśli to same cyfry → liczba wprost; inaczej → **długość stringa = liczba gwiazdek** (ocena bywa zapisana jako ciąg powtórzonego znaku, np. `★★★★`).

### I. Kohorta porównawcza z natywnym raportem osTicketa ("Statystyki")
Osobny raport, który świadomie liczy INACZEJ niż reszta panelu — grupuje po dacie UTWORZENIA i pokazuje bieżący status (otwarte/przypisane/przedawnione/zamknięte/usunięte), żeby dało się porównać 1:1 z wbudowanym raportem osTicketa. "Przedawnione" wymaga kolumny `isoverdue` (opcjonalna), "Usunięte" wymaga wykrycia statusu o nazwie pasującej do `delet|usuni|archiv` w `ticket_status` — oba pola bywają `null`/niedostępne, jeśli się nie uda ich wykryć.

### J. Mapa cieplna — 4 wymiary × 4 metryki
Wymiary: pracownik / użytkownik (zgłaszający) / zespół / dział. Metryki: śr. czas rozwiązania, suma czasu rozwiązania, śr. czas 1. odpowiedzi, liczba ticketów. **Metryka "śr. czas 1. odpowiedzi" ma inny zakres dat i inną populację ticketów niż pozostałe trzy** (patrz punkt B) — to nie błąd, to świadoma konstrukcja.

### K. Kontrola jakości (próg ustawiany suwakiem w UI, nie na stałe w kodzie)
Użytkownik ustawia próg "szybkiej" pierwszej odpowiedzi (w minutach). Raport pokazuje tickety, gdzie `czas_1_odpowiedzi <= próg` ORAZ `(closed − pierwsza_odpowiedź) >= 3600s` (stały dolny próg 1h, niezależny od suwaka), posortowane malejąco po tym odstępie. Jeśli wykryto `thread_event` (patrz tabela wyżej), dokłada realną liczbę ponownych otwarć; jeśli nie — działa i tak, tylko bez tej kolumny.

### L. Zakresy dat — zawsze pełne doby
Filtr "od/do" to zawsze `>= DATA 00:00:00` i `<= DATA 23:59:59` (włącznie z obiema granicami).

---

## 3. Co jest konfigurowalne (i gdzie), a co jest stałe w kodzie

| Ustawienie | Gdzie | Domyślna wartość |
|---|---|---|
| prefiks tabel | `config.php` → `db.prefix` | `ost_` |
| próg ⏳ (dni) | `config.php` → `reports.max_resolution_days` | `14` |
| wykluczone adresy e-mail | `config.php` → `accounts.excluded_submitter_emails` | 5 adresów (sekcja 2.F) |
| nadpisanie kolumny oceny | `config.php` → `rating.field` | puste = autodetekcja |
| próg "szybkiej odpowiedzi" (Kontrola jakości) | suwak w UI, per żądanie | `15 min` |

Stałe wprost w kodzie (nie w configu) — jeśli odtwarzacie logikę 1:1, też trzeba je przepisać:
- próg ikony 🔁: odpowiedź ≤ 3600s, odstęp ≥ 86400s
- dolny próg "Kontrola jakości": odstęp ≥ 3600s niezależnie od suwaka
