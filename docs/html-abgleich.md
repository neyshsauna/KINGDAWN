# Kingdawn – Abgleich HTML (public/index.html) → Godot, Stand 21.12.2026 (Version 3.64)

Lehre: Bei jedem Thema zuerst in `public/index.html` nachsehen und übernehmen – nichts dazuerfinden. Vor einer Aussage „gibt es in Godot nicht“ in `data/original_forschung.json` und im Code nachsehen (3.62 behauptete fälschlich, die Forschung „Neue Welt“ fehle).

## Erledigt
- 3.58 Palisaden-Menü (`palMenu`).
- 3.59 Besatzung eigener Orte (Schützen, Ritter, Mauern); Gehege-Markt; Tiere anlocken.
- 3.61 Wachen wie im Web (`gPick`, `gFol`, `towG`, `wlG`, `uLv`). Garnisons-Wache kostenlos (Nutzer-Entscheid).
- 3.62 Bewohner eigener Orte, Wanderer-Stärken, Wachen-Rüstung, Wegschicken, Soldaten einzeln führen, Säen-Menü, Kolonne + Schildkröte, Waffenstillstand, Wehrpflicht, Hundestufen, Bergmann + Geleitschutz, Abwerben, Truppenausbildung, Bittsteller-Folgen.
- 3.63 Karawane für Ortswaren (`sendCar`), Abwerben mit Sichtlinie + Wachen jagen, Kürbis/Truthahn erst nach „Neue Welt“ (`nw`). Test `--pruefetest`.
- 25.12. (Spielinhalt-Chat, `scripts/quests.gd`): **Aufträge** der Dorfältesten (Web `QT/qAct/qReward`), **Gefangene** in den Banditenlagern (Web `bcs/openCage`), **Fraktion beitreten** (Web `joinF`, in `diplomacy.gd`). Speicherfelder `qu` bzw. `dip.jf/jd` (fehlen in alten Ständen → Standard). Test `--auftragtest[=<bildpfad>]` → 19× OK.
  - Abweichungen: Banditenlager haben hier alle einen Gefangenen; „Raubtiere“ sind Wölfe und Höhlenwölfe (kein Bär im Spiel); Festungen geben keine Aufträge, weil dort keine Bewohner stehen.
  - Behobene Fehler: Heer-Menü brach immer nach der Überschrift ab (`icon_button` mit Array), „Krieg erklären“ fehlte bei Festungen mit schlechter Beziehung, Dorffrauen trugen Kronen.
- 25.12. „Stimmige Welt“ (Test `--stimmigtest`, 12× OK): Feste nur bei Orten mit Beziehung ab 0; Bündnis und Waffenstillstand gelten im Reichskrieg gegen eigene Orte (Heer kehrt auch unterwegs um); Bittsteller nach Rang (Web `EVS.r`); Herzog-Sieg gibt 500 Münzen, 5 Goldbarren, 100 Ruhm statt des Königstitels (Web `a3Win`); +40 Münzen nach abgewehrter Belagerung (Web `sgCheck`); Arbeitsstädte rechnen mit 1200 s je Tag; Spieluhr wird gespeichert (Feld `clk`).
- 25.12. Rest von Paket 1 (Test `--stimmigtest`, jetzt 16× OK): Lerninhalte entfernt (Wissenskarten, Quiz, Museumstexte; Entscheid, nicht wieder aus HTML übernehmen); Herbsternte +25 % (Web `szn()==2`); keine Goblin-Überfälle auf „Friedlich“; ein Reich verschont dich, sobald ein Ort von ihm verbündet ist oder Waffenstillstand hat; Belagerungen höchstens alle 2 Spieltage, „Hart“ täglich, Kriegsmodus unverändert alle 600 s.

## Neu (Nutzer-Idee 21.12., nicht aus HTML): Schleichen & Entdecken – `scripts/stealth.gd`
- Menschliche Gegner sehen nur im Kegel ±60° (Augenwinkel ±95° auf 35 % der Reichweite), nur mit freier Sichtlinie (Kollisionsschicht 1|2).
- Sichtweite = Aggro-Radius × 1,7; nachts × 0,5 (mit Fackel × 0,9); schleichend × 0,55. Direkt daneben merkt jeder (2,2 m, schleichend erst beim Anstoßen 0,7 m).
- Hören: Gehen 5 m, Rennen 10 m, Sprinten 15 m, Treffer 12 m, Schüsse 40 m; Schleichen lautlos.
- Verdacht: ab 0,3 „?“ und Nachsehen, ab 1 „!“, Alarm an Gefährten in 18 m. Tiere: Aggro-Radius beim Schleichen × 0,6. Hinterhalt ×2.
- Leises Ausschalten von hinten (1,9 m, nicht alarmiert, max. 220 LP), braucht das Jagdmesser. Zeugen mit Sicht werden misstrauisch.
- Steuerung: C · Controller Kreis/B · Touch „Schleichen“. Sprinten beendet das Schleichen.

## Animationen (3.64) – `scripts/pk_anim.gd`
- Neue Clips zur Laufzeit: Grund-Clip + Knochen-Drehungen im Figurenraum, Arme über absolute Zielrichtungen, Hüfte als Anteil der Hüfthöhe, 30 Bilder/s, smoothstep.
- Clips `sneak_walk`, `sneak_idle`, `td_att` (1,7 s), `td_vic` (2,3 s). Paar-Aufstellung: Spieler 0,32 m hinter dem Opfer, 0,14 m rechts. Zeitlupe beim Stich. Kamera vorn rechts mit 5 Sichtstrahlen.
- Figuren mit anderem Skelett (Skelette, Goblins) bekommen den Ersatz (Zusammensacken per Tween).
- Vorschau: `tools/anim_preview.gd`.

## Fehlt noch
- Nichts aus der bekannten Liste. Bei neuen Hinweisen wieder zuerst `public/index.html` durchsuchen.

## Kleidung & Ausrüstung (26.12.)
- Übernommen aus HTML: armE (Rüstung durchschalten), hatX/coatX/shX, shOK (kein Schild mit Bogen/Zweihänder/Gewehr/zu Pferd), Schild auf dem Rücken, Wappenrock mit Wappen, Strohhut, Wollmantel + Stiefel als Einfärbung, Ausrüstungs-Plätze im Inventar mit drehbarer Figur, Werte-Zeile, Wanderstiefel (+10 % Tempo, ab Spielerstufe 15) und Glücksamulett (+15 % Holz/Stein/Erz, nach 10 Forschungen).
- Mehr als HTML: Kleidung skinned (biegt sich mit), Schulterstücke, Kragen, Pelzkragen, Knöpfe, Stiefelstulpen, Ärmel bis zum Handgelenk, Strohhut über Haaren/Kapuze, kein Hut über Helm-Köpfen (Ritter, Paladin), Ego-Ärmel in Kleidungsfarbe.
- Offen: Siedler/NPCs tragen die Kleidung noch nicht; Erfolge/Seltene Beute (giveRare aus HTML) gibt es in Godot noch nicht – Stiefel/Amulett kommen deshalb direkt über Stufe/Forschung.
