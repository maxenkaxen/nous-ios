# Uppdrag: Nous, en egen AI-app för iPhone

Nous är Max egen assistent. Den ska kännas som ett eget märke: lugn, varm och genomarbetad, inte som en vanlig chattbot.
Formen är bestämd. Det här uppdraget är att bygga den på riktigt, som en SwiftUI-app plus en liten tjänst på molnservern.

Repot är **publikt**. Samma regler som i `stamma-ios/AGENTS.md` gäller: inga nycklar, ingen serveradress, inga personuppgifter.
Kopiera reglerna och hemlighetskollen hit innan den första riktiga committen.

## Vad som redan finns

| Var | Vad | Används till |
|---|---|---|
| `design/skarmar/` | Åtta färdiga skärmar, 390 × 844 i dubbel storlek | Facit för utseendet |
| `design/nous-art.json` | Alla linjer: sex motiv, varje linje är 72 punkter med tjocklek | Läggs i appen som resurs |
| `design/motor.js` | Rörelserna och övergångarna, ren matematik utan beroenden | Skrivs om till Swift, formel för formel |
| `design/flode.dc.html` | Hela flödet med tider och lägen | Facit för ordning och tider (går inte att öppna fristående) |
| `maxenkaxen/stamma-ios` (Duet) | Byggkedja, parkoppling, nätkod, hemlighetskoll | Mall. Kopiera därifrån, ändra inget där |

## Utseende

Bara mörkt läge till att börja med. Lås appen till mörkt.

| Namn | Värde | Var |
|---|---|---|
| bakgrund | `#1C080D` | Alla skärmar |
| sidomeny | `#16060A` | Chattlistan |
| kort | `#30101A` | Skrivfält, kod, sökfält |
| penndrag | `#FFF1EC` | Runt bubblor, rutor och knappar |
| din bubbla | `#741E34`, vit text | Det användaren skriver |
| text | `#FFF9F7` | Brödtext och ikoner |
| dämpad text | `#EBD0CC` | |
| accent | `#F4D3C8`, text på den `#1C080D` | Skicka, huvudknapp, valt läge |
| linjer | `#F0C6B8` | Teckningarna |
| sken | `rgb(240,154,124)`, 36 % i mitten till 0 | Bakom teckningarna |
| avdelare | penndraget med 70 % | En svag våg |

All text är skriven för hand: Caveat till det mesta och Monaspace Radon till kod, båda med fri licens (`App/Fonts`). Rubrik 54 pt, brödtext 23 pt, status 42 pt. Rubriker och status skrivs streck för streck med pennlinjerna i `design/handstil.json`, som `verktyg/handstil.py` tar fram. Tänkaren och lyktan ritas på samma sätt, och svaret skrivs ut i jämn takt.
Hörn: bubbla 26 (8 nere till höger), kort 28, skrivfält 32, huvudknapp 29. Tryckytor minst 44 pt. Stöd för Dynamic Type.

## Ändrat av Max 2026-12-29

Går före bilderna i `design/skarmar/` där de skiljer sig.

- **Penndraget:** vita penndrag runt bubblor, rutor och knappar, i samma teknik som teckningarna (`App/Art/Pen.swift`).
  Färgen ligger tre punkter vid sidan av strecket. Ikonerna är ritade med samma penna, och nätsökning är en lykta.
  Strecket ritar upp sig runt en fråga när den skickas.
- **Färg:** nästan svart vin som bakgrund, så att det man själv skriver är det enda riktigt röda.
- **Kontrast:** text och streck är ljusare än i bilderna, så att appen går att läsa i dagsljus.
- **Väntan:** stor teckning bara på tom skärm och vid första frågan. Vid följdfrågor en liten rörlig teckning i flödet.
- **Mått:** inga fasta koordinater. Teckningen fyller den plats som är ledig och göms när tangentbordet tar platsen.
- **Skrivfältet** är likadant överallt: texten överst och knapparna under. Ett tryck på kameran öppnar den, och håller man inne går det att välja en bild eller en fil. Nous söker på nätet när det behövs, utan knapp.
- **Bottarna** är en egen flik. De ritas som djur ur `design/djur.json` med samma penna: ögonen läser när de jobbar, blinkar när de är vakna och är slutna när de sover. En bot har ett jobb, ett minne, valda dagar och upp till flera klockslag. Den kan också höra av sig på eget initiativ, och hur ofta väljer man själv. I botens egen chatt syns det när den sover, och när den sover drömmer den: då städar den minnet och förbereder sådant som kommer.
- **Djupdykning:** Nous delar upp en stor fråga på hjälpare, som syns som djur på varsin gren med vad de gör just nu.
- **Dynamic Island och notiser** fungerar som i Duet. iOS håller en förfrågan öppen när appen stängs, och appen visar notisen när svaret kommer (`App/Background.swift`). Hinner den inte skickar servern notisen. Ön är tillägget i `Island/`.
- **Väntan** börjar med en krumelur. Först efter drygt en sekund växer den till Tänkaren eller lyktan, så att snabba svar slipper vänta på teckningen.
- **Chatt och Bottar** ligger sida vid sida. Man sveper mellan dem eller trycker på flikarna, och det som kommer in ritar upp sig. Kod som egen sektion är borttagen.
- **Hälsningen** i en ny chatt varierar med tid, veckodag och helg.
- **Händerna:** Guds hand är ritad av efter målningen, så `design/nous-art.json` skiljer sig från bilderna.
- **Svar** ligger direkt mot bakgrunden i full bredd. Bara frågor, kod och tabeller får en ruta.
- **Sidhuvudet** visar vem som svarar och om kopplingen fungerar. Gamla chattar läses från en kopia på telefonen.

## Skärmar

| Läge | Motiv | Text |
|---|---|---|
| Välkommen (första gången) | `shell`, snäckan ur Venus födelse | Hej, jag är Nous |
| Ny chatt | `hands`, Adams skapelse | En hälsning som varierar |
| Chatt | inget, eller små händer under svaret | |
| Tänker | `think`, Rodins Tänkaren | Tänker |
| Söker på nätet | `lant`, Diogenes lykta | Söker på nätet, och vad den söker efter |
| Bottar | djuren ur `design/djur.json` | Varje bots namn och vad den gör nu |
| Utan kontakt | `icar`, Ikaros ben i havet | Tappade kontakten |
| Chattar | liten symbol av händerna | Sök, Ny chatt, listan, modellen |

Stora teckningar visas bara när skärmen är tom eller när man väntar. De får aldrig ta plats från en pågående chatt.

## Animationerna

Rita i en `Canvas` inuti en `TimelineView(.animation)`. Allt räknas fram från tiden, inget sparas mellan bildrutor.

1. `pose()` flyttar motivets punkter för tiden `t` och lägger dem i skärmens punkter.
2. `ribbon()` gör varje linje till en fylld form som smalnar av i ändarna. Tjocklek 1,45 pt.
3. `mix()` formar om ett motiv till nästa: längsta linjen blir längsta linjen, och linjer som blir över krymper in.
4. `draw()` lägger ihop sken, linjer och det lilla extra (gnista, stjärnor, prickar, pärla).

| Rörelse | Tid |
|---|---|
| Linjerna ritar upp sig första gången | 1,5 s |
| Omformning mellan två motiv | 1,25 s |
| Snäckan öppnar sig | 1,7 s |
| Fingrarna möts när man skickar | 0,7 s, sedan vidare till Tänkaren efter 1,05 s |

- Riktiga lägen styr: `skickar → tänker → söker → svarar`. Tiderna i `flode.dc.html` för tänker och söker är bara för visning.
- Kommer svaret innan omformningen är klar ska texten visas direkt. Animationen får aldrig fördröja ett svar.
- Lätt vibration när fingrarna möts.
- Minska rörelse på: visa motivet stilla med `t = 1`, utan omformning.
- Pausa när appen är i bakgrunden. Sikta på 60 bilder per sekund utan att telefonen blir varm, och mät det.

## Servern

- Nous blir en **egen tjänst** på samma molnserver, med egen port, egen användare och egen databas. Rör inte Butlern eller Duet.
- Serverkoden ligger i ett privat repo, aldrig här.
- Återanvänd Duets sätt att parkoppla: en länk med sexsiffrig kod som byts mot en nyckel som sparas i nyckelringen.
- Svar strömmas ord för ord, och servern skickar läget (`tänker`, `söker` med sökorden, `svarar`, `klar`, `fel`).
- Hjärnan ska gå att byta: hemdatorns Qwen-modell när datorn svarar, annars samma molnmodell som Butlern eller Duet redan använder. Visa i appen vilken som svarar.
- Kör ingen stor modell på molnservern utan att mäta först. Gratisnivån är 2 kärnor och 12 GB sedan sommaren 2026.
- Ta en säkerhetskopia av servern innan något ändras. Skapa inget som kostar pengar.

## Bygga och installera

Samma väg som Duet: `xcodegen` skapar projektet, GitHubs Mac-datorer bygger vid push till `main`, och den osignerade appen hamnar på grenen `app`.

- Kopiera `.github/`, `project.yml` och `verktyg/hooks/` från `stamma-ios` och byt namn. Paket-id: `se.nous.app`.
- **Inga tillägg i första versionen** (ingen widget, ingen delning). Då går det åt ett enda App-ID.
- Ett gratis Apple-konto får ha tre appar installerade samtidigt. Butlern och Duet är två, så Nous blir den tredje.
- Duets server förnyar redan Duet på telefonen utan dator (`/api/fornyelse`), när telefonen är på wifi med Tailscale på. Bygg ut den så att den även kan lägga in och förnya Nous. Det är inte provat med en ny app, så prova det tidigt.

## Ordning

1. Tomt projekt som bygger grönt på GitHub, med regler och hemlighetskoll på plats.
2. Installera den tomma appen på telefonen via servern. Går inte det måste vi veta det innan resten byggs.
3. Teckningarna och rörelserna i Swift, med ett demoläge (`-demo -vy tanker` och så vidare) och skärmbilder som jämförs med `design/skarmar/`.
4. Alla skärmar i demoläge med påhittat innehåll.
5. Tjänsten på servern, parkoppling och strömmade svar.
6. Nätsökning, stopp, kopiera, gör om, sök bland chattar.
7. Kodläget sist.

Klart är när en fråga från telefonen, på mobilnät, ger ett strömmat svar med rätt animation i varje läge.
