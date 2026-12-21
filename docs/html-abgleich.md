# Kingdawn – Abgleich HTML (public/index.html) → Godot, Stand 21.12.2026 (Version 3.64)

Lehre: Bei jedem Thema zuerst in `public/index.html` nachsehen und übernehmen – nichts dazuerfinden. Vor einer Aussage „gibt es in Godot nicht“ in `data/original_forschung.json` und im Code nachsehen (3.62 behauptete fälschlich, die Forschung „Neue Welt“ fehle).

## Erledigt
- 3.58 Palisaden-Menü (`palMenu`).
- 3.59 Besatzung eigener Orte (Schützen, Ritter, Mauern); Gehege-Markt; Tiere anlocken.
- 3.61 Wachen wie im Web (`gPick`, `gFol`, `towG`, `wlG`, `uLv`). Garnisons-Wache kostenlos (Nutzer-Entscheid).
- 3.62 Bewohner eigener Orte, Wanderer-Stärken, Wachen-Rüstung, Wegschicken, Soldaten einzeln führen, Säen-Menü, Kolonne + Schildkröte, Waffenstillstand, Wehrpflicht, Hundestufen, Bergmann + Geleitschutz, Abwerben, Truppenausbildung, Bittsteller-Folgen.
- 3.63 Karawane für Ortswaren (`sendCar`), Abwerben mit Sichtlinie + Wachen jagen, Kürbis/Truthahn erst nach „Neue Welt“ (`nw`). Test `--pruefetest`.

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
