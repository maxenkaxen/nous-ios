# Hugin

Hugin är en personlig assistent för iPhone. Den ersatte Nous i samma repo den 30 december 2026. Målen, paketet och app-id:t i Xcode heter fortfarande `Nous` och `se.nous.app`, så att telefonen byter ut den gamla appen och behåller parkopplingen. Det syns inte för den som använder appen.

Repot är **publikt**. Reglerna i `AGENTS.md` gäller alltid: inga nycklar, ingen serveradress, inga personuppgifter och ingen serverkod.

## Utseendet är bestämt

Max har gett ett designunderlag med färger, mått och texter. Det ska följas exakt, utom fåglarna som Max bytte den 30 december 2026. Underlaget ligger i det privata serverrepot, och allt som appen behöver ur det finns i `web/`.

- **Fåglarna** är enkla former i en färg, med två ögon och en näbb som syns från alla håll. Formerna räknas ut i `web/lib/figur.js` och rörelserna finns i `web/lib/fagel.js`.
- **Den vanliga chatten har ingen bot.** Där syns aldrig någon fågel. Medan svaret dröjer visas en liten svärm av prickar (`Dots` i `web/lib/delar.js`, `Shared/Swarm.swift` i Dynamic Island) och vad som händer just nu.
- **Allt rör sig:** skärmar, blad och sidochattar följer fingret, och knappar byter form i stället för att bytas ut. Med Minska rörelse på står allt stilla.
- **Dynamic Island** ritar samma fåglar ur `Shared/Birds.swift`. Kör `node verktyg/faglar.mjs` när en form har ändrats.
- **Ikoner och fjädrar** ligger i `web/lib/former.js`.
- **Vita kort** betyder alltid att något väntar på användaren. Använd dem inte till något annat.
- Bara mörkt läge. Typsnittet är Schibsted Grotesk (fri licens, `web/typsnitt/`).

## Så är appen byggd

| Del | Var |
|---|---|
| Skärmarna: `chatt`, `meny`, `flock` (flocken och bottarnas chattar), `nybot`, `rost`, `bild`, `dator` | `web/vyer/` |
| Rörelserna: fjädrar och svep (`rorelse.js`), sidochattarna och blad som dras med fingret (`lada.js`) | `web/lib/` |
| Det som appen vet, och samtalen med servern | `web/lib/lager.js` |
| Orden mellan sidorna och appen | `web/lib/brygga.js` och `App/Bridge.swift` |
| Sidorna och bilderna till webbvyn | `App/Pages.swift` |
| Adressen och nyckeln. De lämnar aldrig Swift-delen | `App/Server.swift` |
| Mikrofonen, taligenkänningen och uppläsningen | `App/Voice.swift`, `App/Hearing.swift` |
| Kamera, filer, mejl, kalender och menyer | `App/Sheets.swift` |
| Notiser, väntan i bakgrunden och Dynamic Island | `App/Background.swift`, `Island/` |
| Påhittat innehåll till bygget | `web/demo.js`, `App/Demo.swift` |

Sidorna har inget byggsteg och hämtar inget från nätet. De får bara tala med appen, och appen släpper bara fram sina egna sidor.

## Att tänka på

- **Dynamic Island** får väga högst runt 2 MB, annars tar iOS bort den utan felmeddelande. Rörelsen görs med typsnittet `NousBlink`, för där får inget annat röra sig av sig självt.
- **Notiser** fungerar utan push: iOS håller en förfrågan öppen när appen stängs, och appen visar notisen när svaret kommer. Hinner den inte skickar servern notisen.
- **Mejl och kalender** öppnas i telefonens egna blad. Inget skickas eller sparas utan att användaren trycker.
- **Tangentbordet:** webbvyn slutar ovanför tangenterna, så ett fält längst ner syns alltid.
- **Dynamic Island, mikrofonen och kameran** går bara att prova ordentligt på en riktig telefon.
