# Integritetspolicy – AI Scam Shield

Senast uppdaterad: 2026-12-14

AI Scam Shield analyserar text, webbadresser, bilder och korta videor för att identifiera möjliga bedrägerier och tecken på manipulation. Den här policyn beskriver den information som behandlas av appen och dess tjänster.

## Information som behandlas

Du väljer vilket innehåll du vill skicka genom att klistra in det, välja en fil eller dela med appen. Det inskickade materialet kan innehålla personuppgifter om dig eller andra personer; undvik onödig känslig information.

- Text, webbadresser, bilder, videor, ljud, extraherad text, QR-innehåll och eventuella medföljande meddelanden som behövs för analysen.
- En pseudonym sessionsidentifierare, en autentiseringstoken som lagras säkert på enheten, ett hashvärde för token på servern, den registrerade tidszonen och appens språk.
- Användningsräknare, tidsstämplar, riskbedömningar, textförhandsvisningar på upp till 160 tecken, analysresultat och metadata om mediebearbetning.
- Prenumerationsidentifierare, status för åtkomsträttigheter samt produkt-, miljö- och utgångsinformation som behövs för att verifiera köp.
- Tekniska begärandedata och säkerhetsloggar. Firebase Analytics behandlar även app- och enhetsinformation samt användningshändelser i den nuvarande appen.

## Konto och aktiv telefon

Inloggning med Google skapar ett AI Scam Shield-konto. Firebase Authentication behandlar dina Google-profiluppgifter och din e-postadress. Vår tjänst kopplar ditt Firebase-användar-id till ditt konto, din användning och din prenumeration.

Radera kontot och data på alla länkade telefoner? Detta kan inte ångras. Google Play-prenumerationer avslutas inte: hantera dem separat för att stoppa betalningar. Google-verifiering krävs.

Om du avslutar förnyelsen behålls Premium till den betalda periodens slut. En begäran om radering stänger alla länkade sessioner direkt; den avslutar inte förnyelsen och begär ingen återbetalning.

Om du återvänder kan raderade data inte återställas. Ett fortfarande giltigt köp måste återställas och verifieras separat.

## Ursprungliga e-postfiler

Efter din bekräftelse laddar appen upp den ursprungliga .eml-fil du väljer eller delar, utan åtkomst till inkorgen. E-posthuvuden, text, HTML, länkar och bilagemetadata (namn, typ, storlek) behandlas, inte bilagornas innehåll. Servern tar bort tillfälliga filer efter åtgärden, även vid fel. Endast begränsade utdrag och tecken skickas till AI. Historiken kan spara begränsade sammanfattningar, huvudvärden, länkar, utdrag av dold text, metadata och resultat, aldrig den ursprungliga .eml-filen, hela meddelandetexten eller bilagornas innehåll. Leverantörernas befintliga lagringsvillkor gäller fortfarande.

Offentliga DNS-poster efterfrågas för att kontrollera signaturer och domänpolicyer; e-postens innehåll skickas inte i dessa frågor.

## Anslut en brevlåda

Experimentell anslutning. Leverantören behöver fortfarande konfigureras och funktionen verifieras på en riktig enhet.

Leverantören begär behörighet att läsa din brevlåda, inte bara ett meddelande. Den här anslutningen läser meddelanderubriker så att du kan välja ett meddelande. Det valda originalet laddas bara ned när du väljer det. Token stannar i den här appsessionen och skickas inte till vår server. Innan originalet skickas för analys ber vi om en separat bekräftelse. När du stänger den här sidan glöms den lokala anslutningen, men behörigheten hos leverantören återkallas inte.

När du väljer ett meddelande laddas originalet ned till minnet. Ingen analys startar förrän du bekräftar på nästa skärm. Meddelandets HTML och länkar öppnas aldrig.

Öppna din leverantör, välj kontot och hitta AI Scam Shield för att ta bort åtkomsten. Bekräfta där; att öppna sidan återkallar inga behörigheter. Att ta bort alla anslutningar kan även påverka inloggningen i appen. Leverantören sparar samtycket; vår server sparar varken behörighetsregister eller e-posttoken.

## Så används informationen

Informationen används för att utföra den begärda analysen, ge resultat på appens språk, tillhandahålla historik och statistik, tillämpa användningsgränser, verifiera prenumerationer och skydda tjänsten mot missbruk.

OCR bevarar textens ursprungliga språk. Förklaringar till analysen begärs på appens språk. Beroende på funktion och konfiguration kan innehåll skickas till leverantörer av AI, medieforensik, taltranskribering eller översättning, även för översättning i en skanning utan AI.

## Tredjepartstjänster

Google Play hanterar Android-köp och RevenueCat stöder hantering och verifiering av prenumerationer. Appen integrerar även Firebase Analytics. Leverantörer av analys, transkribering, forensik och översättning får det innehåll som behövs för den valda åtgärden.

Leverantörernas lagring, behandlingsplatser och skyddsåtgärder beror på de tjänster som konfigurerats för driftsättningen och deras villkor. Utgå inte från att alla åtgärder sker på enheten eller inom Europeiska unionen. JamDesigns säljer eller hyr inte ut dina uppgifter för reklamändamål.

## Lagring och radering

Servern lagrar sessions- och prenumerationsposter, räknare, analysförhandsvisningar och resultat för historik, statistik och tillförlitliga återförsök. Uppladdade medier kan behandlas via tillfälliga filer; externa leverantörer tillämpar sina egna lagringsrutiner.

Den nuvarande versionen har ingen automatisk gallring av analyshistoriken. Att avinstallera appen raderar inte serverposter. Kontakta oss för att begära information eller radering; verifiering kan behövas för att undvika att en annan persons poster lämnas ut. Om sessionens inloggningsuppgifter går förlorade kan det förhindra åtkomst till tidigare historik.

För att förhindra att raderade konton återkommer när en säkerhetskopia återställs sparar en separat återställningslogg, som bara servern har tillgång till, konto- och länkade installationsidentifierare, datum för raderingsbegäran och tekniska tidsstämplar för behandlingen. Den innehåller inte meddelanden, namn, e-postadresser, lösenord eller åtkomsttoken. Poster granskas för borttagning efter 30 dagar och tas bara bort om kontot inte längre finns i huvuddatabasen och kontrollerna lyckas. Väntande behandling, nya försök eller en vilande server kan fördröja borttagningen. Att radera det aktiva kontot raderar inte automatiskt historiska säkerhetskopiefiler.

## Säkerhet

Appen använder skyddade inloggningsuppgifter för sessionen, autentisering på serversidan och åtkomstkontroller. Dessa åtgärder minskar risken men kan inte garantera fullständig säkerhet. Skicka bara innehåll som du har rätt att dela.

## Dina rättigheter

Om tillämplig lag ger dessa rättigheter kan du begära tillgång till, rättelse, radering, begränsning av behandlingen eller överföring av dina personuppgifter, invända mot behandlingen och klaga hos behörig dataskyddsmyndighet. Använd kontaktadressen nedan för att göra en begäran.

## Barn och känslig information

Skicka inte onödiga personuppgifter om barn eller annat känsligt material. Om sådan information skickades av misstag, kontakta oss så att situationen kan bedömas.

## Ändringar i denna policy

Uppdateringar publiceras i appen och på den här sidan med ett reviderat datum. Kontakt för AI Scam Shield är JamDesigns på adressen nedan.

## Kontakt

JamDesigns  
[aiscamshield@gmail.com](mailto:aiscamshield@gmail.com)
