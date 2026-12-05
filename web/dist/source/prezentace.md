# Obhajoba projektu ve dvojici

Web slouží jako osnova pro obhajobu s nahranou ukázkou. Rozdělení moderování níže je návrh. Skutečný podíl na projektu popište podle toho, kdo co dělal.

| Čas | Kdo | Co otevřít a co říct |
|---|---|---|
| 0:00–0:45 | Jan | **Úvod.** „Zadáním bylo spojit dvě ústředny Asterisk zabezpečeným SIP trunkem. Ověřili jsme hovor v obou směrech a zkusili, co se stane, když druhá strana nabídne obyčejné RTP.“ |
| 0:45–2:10 | Jan | **Problematika.** „SIP říká, komu se volá a kdy hovor končí. SDP v SIP zprávě říká, kudy a v jakém formátu poslat zvuk. TLS chrání signalizaci. SRTP chrání samotné audio. V našem labu SDES přenáší parametry a klíč SRTP v SDP uvnitř TLS.“ |
| 2:10–3:20 | Jan | **Topologie.** Ukaž A s .11 a linkou 1001, B s .12 a linkou 2001. „NAT používáme pro správu a instalaci. Trunk běží přímo po host-only síti. SIP je na TCP 5061, audio v přidělených UDP portech.“ |
| 3:20–5:00 | Jan | **Konfigurace.** Rozbal výřez. Vysvětli společnou CA, dva certifikáty, IP v SAN, vzájemné ověření, statický kontakt a povinné SRTP. „První pokus s laboratorními jmény narazil na SIP DNS resolver. Pevná IP kontaktu a IP v certifikátu to vyřešily.“ Předej slovo Pavlovi. |
| 5:00–7:10 | Pavel | **Video hovoru.** Pusť záznam na webu. Vlevo A volá na 2001 přímo přes trunk, vpravo B přijímá hovor. „A vytváří desetisekundový tón a B ho vrací přes Echo.“ Po videu přejdi k začerněnému výpisu z dřívějšího měření a ukaž RTP/SAVP a a=crypto. |
| 7:10–8:40 | Pavel | **Zhodnocení.** Na snímku z Wiresharku ukaž TLS handshake, certifikáty a aplikační data. Na webu ukaž 500 a 496 UDP paketů v každém směru ve dvou samostatných hovorech. „SIP výpis dokládá vyjednání SRTP. UDP tok dokládá přenos. Počet paketů závisí na konkrétním hovoru.“ |
| 8:40–9:30 | Pavel | **Záporné testy.** Ukaž řádky v tabulce. „Bez klientského certifikátu skončilo TLS handshake chybou. S cizí CA selhalo ověření v OpenSSL. Nabídku obyčejného RTP odmítla PBX B kódem 488. Po obnově prošel další chráněný hovor.“ |
| 9:30–10:00 | Oba | **Závěr.** Jednou větou shrňte, kde je přenos chráněný. Každý stručně pojmenuje svůj skutečný podíl. |

## Zkouška před obhajobou

1. Otevři web na úvodu a ověř přehrávání videa v sekci Praktická ukázka.
2. Pavel po videu vysvětlí volání na linku 2001, odpověď na PBX B a testovací tón. Na snímku Wiresharku ukáže oba certifikáty a šifrovaná aplikační data. Vyjednání SRTP doloží začerněným výpisem z dřívějšího měření.
3. Projděte scénář jednou se stopkami. Jan předává slovo v čase 5:00.

## Otázky, které byste měli umět zodpovědět

- **Proč nestačí TLS?** SIP a SDP jdou přes TLS, ale mediální UDP pakety tečou samostatně. Ty zabezpečuje SRTP.
- **Proč potřebují certifikát obě PBX?** Obě mohou zahájit spojení a obě mohou být serverem. Vstupní TLS transport navíc vyžaduje certifikát klienta.
- **Co dělá SAN a co dělá identify?** SAN svazuje identitu certifikátu s IP. PJSIP identify přiřazuje příchozí SIP provoz z IP k endpointu.
- **Co znamená 488?** V tomto testu dorazila SIP nabídka, ale B odmítla navržené RTP, protože vyžaduje SRTP.
- **Co přesně chráníte?** Jeden úsek mezi A a B. Obě ústředny jsou koncové body pro signalizaci i média.
