# Nous

En egen AI-app för iPhone, i SwiftUI för iOS 26. Servern finns inte i det här repot.

- `UPPDRAG.md` vad som ska byggas, och i vilken ordning
- `design/` facit för utseendet, teckningarna och rörelserna
- `App/` och `Tests/` appen och proven, bara med påhittat innehåll
- `verktyg/hooks/` hemlighetskollen

Varje push till `main` bygger appen på GitHub och lägger den osignerad på grenen `app`. Testresultat hamnar på grenen `bygglogg`. Skärmbilder tas bara när något synligt har ändrats, och de senaste ligger på grenen `bilder`.

I en ny klon: `git config core.hooksPath verktyg/hooks`. Xcode-projektet skapas med `xcodegen generate`.
