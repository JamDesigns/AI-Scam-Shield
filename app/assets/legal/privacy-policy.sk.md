# Zásady ochrany osobných údajov – AI Scam Shield

Posledná aktualizácia: 2026-12-14

AI Scam Shield analyzuje text, adresy URL, obrázky a krátke videá s cieľom odhaliť možné podvody a známky manipulácie. Tieto zásady opisujú informácie spracúvané aplikáciou a jej službami.

## Spracúvané informácie

Obsah na odoslanie vyberáte vložením, výberom súboru alebo zdieľaním s aplikáciou. Odoslaný materiál môže obsahovať osobné údaje o vás alebo iných ľuďoch; vyhýbajte sa zbytočným citlivým informáciám.

- Text, adresy URL, obrázky, videá, zvuk, extrahovaný text, obsah QR kódov a prípadná sprievodná správa potrebná na analýzu.
- Pseudonymný identifikátor relácie, autentifikačný token bezpečne uložený v zariadení, odtlačok tokenu na serveri, zaregistrované časové pásmo a jazyk aplikácie.
- Počítadlá používania, časové pečiatky, hodnotenia rizika, textové náhľady s dĺžkou do 160 znakov, výsledky analýz a metadáta spracovania médií.
- Identifikátory predplatného, stav nároku na prístup, údaje o produkte, prostredí a uplynutí platnosti potrebné na overenie nákupov.
- Technické údaje požiadaviek a bezpečnostné denníky. Firebase Analytics v súčasnej aplikácii spracúva aj informácie o aplikácii/zariadení a udalosti používania.

## Účet a aktívny telefón

Prihlásením cez Google vznikne účet AI Scam Shield. Firebase Authentication spracúva údaje vášho profilu Google a e-mail. Naša služba prepája váš identifikátor používateľa Firebase s účtom, používaním a predplatným.

Odstrániť účet a údaje zo všetkých prepojených telefónov? Tento krok nemožno vrátiť. Predplatné Google Play sa nezruší: spravujte ho samostatne, aby ste zastavili platby. Vyžaduje sa overenie Google.

Zrušenie obnovenia zachová Premium do konca zaplateného obdobia. Žiadosť o odstránenie ihneď ukončí všetky prepojené relácie; nezruší obnovenie ani nepožiada o vrátenie peňazí.

Ak sa vrátite, vymazané údaje nemožno obnoviť. Každý stále platný nákup treba obnoviť a overiť samostatne.

## Pôvodné e-mailové súbory

Po vašom potvrdení aplikácia odošle vybraný alebo zdieľaný pôvodný .eml, bez prístupu k schránke. Spracujú sa hlavičky, text, HTML, odkazy a metadáta príloh (názov, typ, veľkosť), nie ich obsah. Server po operácii odstráni dočasné súbory, aj v prípade chyby. AI dostane len obmedzený extrahovaný obsah a indície. História môže uchovávať obmedzené súhrny, hodnoty hlavičiek, odkazy, úryvky skrytého textu, metadáta a výsledky, nikdy pôvodný .eml, celé telo ani obsah príloh. Existujúce podmienky uchovávania údajov poskytovateľov naďalej platia.

Na kontrolu podpisov a pravidiel domény sa dopytujeme verejných záznamov DNS; obsah e-mailu sa v týchto dopytoch neposiela.

## Pripojiť poštovú schránku

Experimentálne pripojenie. Stále je potrebné nastavenie poskytovateľa a overenie na skutočnom zariadení.

Poskytovateľ požiada o povolenie čítať vašu poštovú schránku, nie iba jednu správu. Toto pripojenie číta hlavičky správ, aby ste si mohli vybrať správu. Originál vybranej správy sa stiahne až po jej výbere. Tokeny zostávajú v tejto relácii aplikácie a neposielajú sa na náš server. Pred odoslaním originálu na analýzu vás požiadame o samostatné potvrdenie. Zatvorením tejto stránky sa zabudne miestne pripojenie, no povolenie u poskytovateľa sa nezruší.

Výberom správy sa jej originál stiahne do pamäte. Analýza sa začne až po vašom potvrdení na nasledujúcej obrazovke. HTML správy ani odkazy sa nikdy neotvárajú.

Otvorte poskytovateľa, vyberte účet a nájdite AI Scam Shield na odstránenie prístupu. Potvrďte tam; otvorenie tejto stránky oprávnenia neodvolá. Odstránenie všetkých prepojení môže ovplyvniť aj prihlásenie do aplikácie. Súhlas uchováva poskytovateľ; náš server neukladá register oprávnení ani poštové tokeny.

## Ako sa informácie používajú

Informácie sa používajú na vykonanie požadovanej analýzy, vrátenie výsledkov v jazyku aplikácie, poskytovanie histórie a štatistík, uplatňovanie limitov používania, overovanie predplatného a ochranu služby pred zneužitím.

OCR zachováva pôvodný jazyk textu. Vysvetlenia analýzy sa vyžadujú v jazyku aplikácie. V závislosti od funkcie a konfigurácie sa obsah môže odosielať poskytovateľom AI, forenznej analýzy médií, prepisu reči alebo prekladu, a to aj na preklad pri kontrole bez AI.

## Služby tretích strán

Google Play zabezpečuje nákupy v systéme Android a RevenueCat podporuje správu a overovanie predplatného. Aplikácia tiež integruje Firebase Analytics. Poskytovatelia analýzy, prepisu, forenznej analýzy a prekladu dostávajú obsah potrebný na zvolenú operáciu.

Uchovávanie údajov u poskytovateľov, miesta spracúvania a ochranné opatrenia závisia od služieb nakonfigurovaných na nasadenie a ich podmienok. Nepredpokladajte, že každá operácia zostáva v zariadení alebo v Európskej únii. JamDesigns vaše údaje nepredáva ani neprenajíma na reklamné účely.

## Ukladanie a vymazanie

Server ukladá záznamy o reláciách a predplatnom, počítadlá, náhľady analýz a výsledky na účely histórie, štatistík a spoľahlivého opakovania požiadaviek. Nahrané médiá sa môžu spracúvať prostredníctvom dočasných súborov; externí poskytovatelia uplatňujú vlastné pravidlá uchovávania.

V súčasnej verzii sa história analýz automaticky nevymazáva po uplynutí určitého času. Odinštalovaním aplikácie sa nevymažú záznamy na serveri. Ak chcete požiadať o informácie alebo vymazanie, kontaktujte nás; môže byť potrebné overenie, aby sa zabránilo sprístupneniu záznamov inej osoby. Strata prihlasovacích údajov relácie môže znemožniť prístup k predchádzajúcej histórii.

Aby sa odstránené účty po obnovení zálohy znovu neobjavili, samostatný záznam obnovy prístupný iba serveru uchováva identifikátory účtu a prepojených inštalácií, dátum žiadosti o odstránenie a technické časové údaje spracovania. Neobsahuje správy, mená, e-mailové adresy, heslá ani prístupové tokeny. Po 30 dňoch sa záznamy posudzujú na odstránenie a odstránia sa iba vtedy, ak účet už nie je v hlavnej databáze a kontroly uspejú. Čakajúce spracovanie, opakované pokusy alebo neaktívny server môžu odstránenie oneskoriť. Odstránenie aktívneho účtu automaticky neodstráni historické súbory záloh.

## Bezpečnosť

Aplikácia používa chránené prihlasovacie údaje relácie, autentifikáciu na strane servera a riadenie prístupu. Tieto opatrenia znižujú riziko, ale nemôžu zaručiť absolútnu bezpečnosť. Odosielajte iba obsah, ktorý ste oprávnení zdieľať.

## Vaše práva

Ak tieto práva stanovujú platné právne predpisy, môžete požiadať o prístup k svojim osobným údajom, ich opravu, vymazanie, obmedzenie spracúvania alebo prenosnosť, namietať proti spracúvaniu a podať sťažnosť príslušnému orgánu na ochranu osobných údajov. Žiadosť odošlite na nižšie uvedenú kontaktnú adresu.

## Deti a citlivé informácie

Neodosielajte zbytočné osobné informácie o deťoch ani iný citlivý materiál. Ak boli takéto informácie odoslané neúmyselne, kontaktujte nás, aby bolo možné posúdiť situáciu.

## Zmeny týchto zásad

Aktualizácie budú zverejnené v aplikácii a na tejto stránke s upraveným dátumom. Kontaktným subjektom pre AI Scam Shield je JamDesigns na nižšie uvedenej adrese.

## Kontakt

JamDesigns  
[aiscamshield@gmail.com](mailto:aiscamshield@gmail.com)
