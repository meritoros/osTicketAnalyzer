-- Jedna, płaska tabela: jeden wiersz = jeden ticket, ze wszystkimi polami
-- i już policzonymi wskaźnikami, których używa panel analityczny.
-- Wrzucić bezpośrednio jako źródło danych w Power BI (Import albo DirectQuery
-- po MySQL/MariaDB) — reszta (wykresy, filtry) robi się już w Power BI.
--
-- Zanim uruchomicie:
--   * prefiks tabel "ost_" — jeśli w waszej instalacji jest inny, podmieńcie
--     wszędzie (sprawdźcie: SHOW TABLES LIKE '%ticket';)
--   * rating = ocena ticketu (1-5) wyciągnięta z pola "Twoja ocena Ticketa"
--     (ost_ticket__cdata.OcenaTicketa). W bazie wartość bywa zapisana na
--     kilka sposobów historycznie: "5,⭐⭐⭐⭐⭐", sama liczba "5", albo (35
--     starych ticketów) literalnie treść etykiety pola "1 - źle ; 5 - bardzo
--     dobrze" — to ostatnie NIE jest realną oceną (klient nic nie wybrał,
--     to zapisany tekst podpowiedzi), więc traktujemy to jako brak oceny.
--     rating_raw zostawione obok jako surowa wartość, na wszelki wypadek.
--   * lista e-maili kont technicznych w is_technical_account — dopiszcie
--     swoje, jeśli macie więcej takich kont

SELECT
    t.ticket_id,
    t.number                                              AS ticket_number,
    t.created,
    t.closed,
    s.name                                                 AS status_name,
    s.state                                                AS status_state,          -- 'open' / 'closed' — to pole (nie status_name) decyduje, czy ticket jest otwarty

    pr.priority_desc                                       AS priority_name,
    pr.priority                                            AS priority_code,

    d.name                                                 AS department_name,
    tm.name                                                AS team_name,

    st.staff_id                                            AS agent_id,
    TRIM(CONCAT(st.firstname, ' ', st.lastname))           AS agent_name,
    st.isactive                                            AS agent_is_active,

    u.id                                                   AS submitter_user_id,
    u.name                                                 AS submitter_name,
    (SELECT ue.address FROM ost_user_email ue
      WHERE ue.user_id = u.id ORDER BY ue.id LIMIT 1)      AS submitter_email,

    cd.subject                                             AS subject,
    cd.OcenaTicketa                                        AS rating_raw,
    cd.UwagiDoOceny                                        AS rating_comment,

    CASE
        WHEN cd.OcenaTicketa REGEXP '^[0-9]+,' THEN CAST(SUBSTRING_INDEX(cd.OcenaTicketa, ',', 1) AS UNSIGNED)
        WHEN cd.OcenaTicketa REGEXP '^[0-9]+$'  THEN CAST(cd.OcenaTicketa AS UNSIGNED)
        ELSE NULL
    END                                                     AS rating,
    -- NULL = brak oceny ("1 - źle ; 5 - bardzo dobrze" to zapisana treść
    -- etykiety, nie realny wybór klienta, więc też wpada tutaj jako NULL

    fr.first_response_at,
    TIMESTAMPDIFF(SECOND, t.created, fr.first_response_at) AS first_response_seconds,

    CASE WHEN t.closed IS NOT NULL
         THEN TIMESTAMPDIFF(SECOND, t.created, t.closed)
    END                                                     AS resolution_seconds,

    CASE WHEN t.closed IS NOT NULL
              AND TIMESTAMPDIFF(DAY, t.created, t.closed) > 14
         THEN 1 ELSE 0
    END                                                     AS is_long_gap_outlier,
    -- 1 = ticket "wznowiony" po ponad 14 dniach od zgłoszenia -> wykluczać
    -- z uśrednień czasu odpowiedzi/rozwiązania, ale NIE z liczby ticketów

    CASE WHEN fr.first_response_at IS NOT NULL AND t.closed IS NOT NULL
         THEN TIMESTAMPDIFF(SECOND, fr.first_response_at, t.closed)
    END                                                     AS gap_after_first_response_seconds,

    CASE WHEN fr.first_response_at IS NOT NULL AND t.closed IS NOT NULL
              AND TIMESTAMPDIFF(SECOND, t.created, fr.first_response_at) <= 3600
              AND TIMESTAMPDIFF(SECOND, fr.first_response_at, t.closed) >= 86400
         THEN 1 ELSE 0
    END                                                     AS possible_reopen_hint,
    -- 1 = szybka pierwsza odpowiedź (<=1h), ale zamknięcie dopiero >=24h
    -- później -> prawdopodobnie ktoś dopisał coś po fakcie (np. notatkę
    -- księgową), warto spojrzeć ręcznie w historię ticketa

    CASE WHEN EXISTS (
             SELECT 1 FROM ost_user_email ue2
             WHERE ue2.user_id = t.user_id
               AND ue2.address IN (
                   'noreply@meritoros.pl',
                   'noreply2@meritoros.pl',
                   'logi.it@meritoros.pl',
                   'rejestracja.it@meritoros.pl',
                   'robot@meritoros.pl'
               )
         ) THEN 1 ELSE 0
    END                                                     AS is_technical_account
    -- 1 = zgłoszenie z konta technicznego (automat/noreply) -> wykluczać
    -- ze wszystkich statystyk

FROM ost_ticket t
LEFT JOIN ost_ticket_status   s  ON s.id = t.status_id
LEFT JOIN ost_ticket__cdata   cd ON cd.ticket_id = t.ticket_id
LEFT JOIN ost_ticket_priority pr ON pr.priority_id = cd.priority
LEFT JOIN ost_department      d  ON d.id = t.dept_id
LEFT JOIN ost_team            tm ON tm.team_id = t.team_id
LEFT JOIN ost_staff           st ON st.staff_id = t.staff_id
LEFT JOIN ost_user            u  ON u.id = t.user_id
LEFT JOIN (
    SELECT th.object_id AS ticket_id, MIN(te.created) AS first_response_at
    FROM ost_thread th
    JOIN ost_thread_entry te ON te.thread_id = th.id
    WHERE th.object_type = 'T' AND te.type = 'R' AND te.staff_id > 0
    GROUP BY th.object_id
) fr ON fr.ticket_id = t.ticket_id
ORDER BY t.ticket_id;
