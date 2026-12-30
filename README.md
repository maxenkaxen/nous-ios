# Hugin

En egen AI-app för iPhone: en chatt, en flock med bottar, röstläge och bilder. Kräver iOS 26. Servern finns inte i det här repot.

- `UPPDRAG.md` vad appen är och hur den är byggd
- `web/` alla skärmar, i HTML, CSS och JavaScript utan byggsteg
- `App/` skalet i Swift: webbvyn, nätet, rösten, kameran, notiserna och länkarna
- `Island/` och `Shared/` Dynamic Island och låsskärmen
- `Tests/` och `UITests/` proven, bara med påhittat innehåll
- `verktyg/hooks/` hemlighetskollen

Varje push till `main` bygger appen på GitHub och lägger den osignerad på grenen `app`. Testresultat hamnar på grenen `bygglogg`. Skärmbilder tas bara när något synligt har ändrats, och de senaste ligger på grenen `bilder`. Grenen `prov` byggs för sig, med resultaten på `app-prov`, `bygglogg-prov` och `bilder-prov`.

I en ny klon: `git config core.hooksPath verktyg/hooks`. Xcode-projektet skapas med `xcodegen generate`.

Skärmarna går att titta på i en vanlig webbläsare: kör `python3 -m http.server -d web` och öppna till exempel `http://localhost:8000/?demo=flock`.
