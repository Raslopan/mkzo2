# Obhajoba projektu ve dvojici

Web slouží jako osnova i jako záloha živého dema. Rozdělení moderování níže je návrh. Skutečný podíl na projektu popište podle toho, kdo co dělal.

| Čas | Kdo | Co otevřít a co říct |
|---|---|---|
| 0:00–0:45 | Jan | **Úvod.** „Zadáním bylo spojit dvě ústředny Asterisk zabezpečeným SIP trunkem. Ověřili jsme hovor v obou směrech a zkusili, co se stane, když druhá strana nabídne obyčejné RTP.“ |
| 0:45–2:10 | Jan | **Problematika.** „SIP říká, komu se volá a kdy hovor končí. SDP v SIP zprávě říká, kudy a v jakém formátu poslat zvuk. TLS chrání signalizaci. SRTP chrání samotné audio. V našem labu SDES přenáší parametry a klíč SRTP v SDP uvnitř TLS.“ |
| 2:10–3:20 | Jan | **Topologie.** Ukaž A s .11 a linkou 1001, B s .12 a linkou 2001. „NAT používáme pro správu a instalaci. Trunk běží přímo po host-only síti. SIP je na TCP 5061, audio v přidělených UDP portech.“ |
| 3:20–5:00 | Jan | **Konfigurace.** Rozbal výřez. Vysvětli společnou CA, dva certifikáty, IP v SAN, vzájemné ověření, statický kontakt a povinné SRTP. „První pokus s laboratorními jmény narazil na SIP DNS resolver. Pevná IP kontaktu a IP v certifikátu to vyřešily.“ Předej slovo Pavlovi. |
| 5:00–7:10 | Pavel | **Živé demo.** Na B zapni SIP logger, na A zadej příkaz z webu. Na B ukaž INVITE a 200 OK. „A vytváří desetisekundový tón a B ho vrací přes Echo.“ Po hovoru přepni na začerněný výpis na webu a ukaž RTP/SAVP a a=crypto. |
| 7:10–8:40 | Pavel | **Zhodnocení.** Ukaž v PCAP TLS handshake a aplikační data. Na webu ukaž 500 a 496 UDP paketů v každém směru ve dvou samostatných hovorech. „SIP výpis dokládá vyjednání SRTP. UDP tok dokládá přenos. Počet paketů závisí na konkrétním hovoru.“ |
| 8:40–9:30 | Pavel | **Záporné testy.** Ukaž řádky v tabulce. „Bez klientského certifikátu skončilo TLS handshake chybou. S cizí CA selhalo ověření v OpenSSL. Nabídku obyčejného RTP odmítla PBX B kódem 488. Po obnově prošel další chráněný hovor.“ |
| 9:30–10:00 | Oba | **Závěr.** Jednou větou shrňte, kde je přenos chráněný. Každý stručně pojmenuje svůj skutečný podíl. |

## Zkouška před obhajobou

1. Spusť obě VM. Otevři dvě SSH záložky na portech 2221 a 2222 a v každé spusť `sudo asterisk -rvvv`.
2. Připrav web na úvodu, soubor `evidence/a-to-b.pcap` ve Wiresharku a začerněný výpis na webu v další záložce. TLS filtr je `tcp.port == 5061 && tls`.
3. Jednou proveď hovor mimo prezentaci. Před publikem používej pro detaily SDP začerněný výpis. Při promítání živé konzole zakryj řádky s hodnotou za `inline:`.
4. Pokud živé demo vypadne, přejdi přímo na část „Praktická ukázka“ a ukaž skutečný uložený výpis i PCAP. Záporné testy vysvětli z uložených výsledků.
5. Po demu vypni na B logger přes `pjsip set logger off`.
6. Projděte scénář jednou se stopkami. Jan předává slovo v čase 5:00.

## Otázky, které byste měli umět zodpovědět

- **Proč nestačí TLS?** SIP a SDP jdou přes TLS, ale mediální UDP pakety tečou samostatně. Ty zabezpečuje SRTP.
- **Proč potřebují certifikát obě PBX?** Obě mohou zahájit spojení a obě mohou být serverem. Vstupní TLS transport navíc vyžaduje certifikát klienta.
- **Co dělá SAN a co dělá identify?** SAN svazuje identitu certifikátu s IP. PJSIP identify přiřazuje příchozí SIP provoz z IP k endpointu.
- **Co znamená 488?** V tomto testu dorazila SIP nabídka, ale B odmítla navržené RTP, protože vyžaduje SRTP.
- **Co přesně chráníte?** Jeden úsek mezi A a B. Obě ústředny jsou koncové body pro signalizaci i média.
