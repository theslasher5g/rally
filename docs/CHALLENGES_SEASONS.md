# Langzeitziele: Challenges, Ranglisten, Saisons

Meta-Schleife nach dem Freischalten. Alles offline lauffähig, Steam spiegelt nur.

## Challenges (`data/challenges.json`, `ChallengeRules`, Autoload `Challenges`)
- 3 Tages- und 3 Wochen-Aufgaben, pro UTC-Tag/Montag-Woche für alle Spieler gleich (deterministische Auswahl).
- Fortschritt zählt über `EventBus.stat_added` (gleiche Stat-Namen wie Erfolge). Fertige Aufgaben werden im Menü abgeholt (Münzen, XP, Saison-Punkte).
- Serie: aufeinanderfolgende Tage mit abgeholter Tages-Aufgabe, Bonus-Münzen bis 7 Tage.
- Neue Aufgabe = Eintrag in der JSON (Stat muss existieren, siehe `achievements.gd`).

## Saisons (`data/seasons.json`)
- 28 Tage, Thema rotiert (4 Themen). Pro Thema eine Strecke mit doppelten Saison-Punkten.
- Punkte: Rennen 5, Sieg +10, Zeitfahr-Rekord 15, Aufgaben 20/60. 7 Stufen mit Münzen und teils Kosmetik (bestehende Items, kostenlos freigeschaltet).
- Beim Saisonwechsel werden Punkte und Stufen zurückgesetzt.

## Ranglisten (`Leaderboards`, `SteamService`)
- Steam-Boards `TT_<track_id>` (aufsteigend, Zeit in ms) und `SEASON_<nr>` (Punkte). Werden per `findOrCreateLeaderboard` angelegt.
- Zeitfahren lädt jede Zeit hoch (Steam behält die beste), beim Steam-Start werden gespeicherte Bestzeiten nachgeladen.
- Menü: Strecke wechseln, Weltweit/Freunde. Offline nur die eigene Bestzeit.
- **Bei M6 prüfen:** Signal-Signaturen von GodotSteam (`leaderboard_find_result`, `leaderboard_scores_downloaded`) gegen die installierte Version.

## Menüs
`challenges_menu`, `leaderboard_menu` (Hauptmenü: Aufgaben mit Zähler abholbarer Belohnungen, Ranglisten).
Tests: `tests/unit/test_challenges.gd` (laufen erst bei M6).
