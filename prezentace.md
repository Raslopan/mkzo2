# Obhajoba projektu · 10 minut

| Čas | Co ukázat | Co říct |
|---|---|---|
| 0:00–1:00 | Diagram na webu | Dvě ústředny Asterisk na host-only síti. Každá nabízí vzdálené PBX jednu laboratorní linku. |
| 1:00–2:30 | Rozlišení signalizace a médií | SIP navazuje hovor, SDP vyjednává média. TLS chrání SIP a vzájemně ověřuje certifikáty. SRTP chrání audio. |
| 2:30–4:00 | Certifikáty a konfigurace trunku | Vlastní CA, dvě identity v SAN, statický AoR, identifikace protistrany a příchozí kontext. SDES nese klíč v SDP uvnitř TLS. DTLS-SRTP vyjednává klíče samostatně na mediální cestě. |
| 4:00–6:30 | Živé demo | Otevři konzole obou PBX. Na A vytoč 2001 a na B 1001 podle README. Popiš Echo a testovací tón. Ukaž odpověď a aktivní kanál. |
| 6:30–8:00 | Zachycený provoz | Ukaž TLS handshake, aplikační data, SDP s překrytým klíčem a obousměrný UDP tok mezi PBX. |
| 8:00–9:15 | Záporné testy | Ukaž zaznamenané chování při cizí CA a nabídce RTP. Řekni, co se změnilo a jak dopadl hovor po návratu konfigurace. |
| 9:15–10:00 | Závěr a podíl autorů | Shrň skutečně naměřené výsledky, rozsah ochrany a konkrétní podíl každého autora. |

Před obhajobou otevři web, dvě konzole a zachycený soubor ve Wiresharku. Pokud vypadne živé demo, použij výstupy uložené ze skutečného měření.
