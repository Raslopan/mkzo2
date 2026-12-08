# Secure SIP Trunk between Asterisk PBXs using TLS and SRTP

Laboratorní spojení dvou ústředen Asterisk 22.12.0. SIP signalizace používá vzájemně ověřované TLS 1.2 a média povinné SRTP se SDES.

- `pbx-a/` a `pbx-b/` obsahují konfiguraci PJSIP, dialplan a rozsah portů médií.
- Skripty v kořeni projektu vystavují certifikáty, instalují Asterisk a ověřují trunk.
- [Ruční reprodukce](rucni-reprodukce.md) popisuje sestavení a konfiguraci labu krok za krokem.
- [Dokumentace a výsledky testů na Homelu](https://homel.vsb.cz/~luz0033/mkzo2/).

## Spuštění ve VirtualBoxu

Obě virtuálky s Debianem 13 se vytvoří a nastaví ručně podle [postupu reprodukce](rucni-reprodukce.md). Každá má NAT pro přístup k balíčkům a druhý adaptér ve společné host-only síti. Na host-only adaptéru se v Debianu nastaví pevná adresa 192.168.56.11/24 pro A a 192.168.56.12/24 pro B.

Návod pokrývá také sestavení Asterisku, vystavení certifikátů, přenos konfigurace a spuštění služby. Skripty `install-asterisk.sh` a `deploy-guest.sh` lze použít uvnitř již připravené VM.

## Ověření hovoru

Při automatickém ověření lze v Debianu spustit `sudo bash verify-call.sh a` na PBX A a `sudo bash verify-call.sh b` na PBX B. Každý běh restartuje volající laboratorní PBX, zachytí testovací hovor a vypíše výsledky. Výstupy zůstanou v dočasném adresáři uvedeném ve výpisu.

V obou VM ověř `asterisk -V`. Přes `sudo asterisk -rvv` otevři CLI a zadej `pjsip show transports`, `pjsip show endpoints` a `module show like res_srtp`.

Na A spusť v CLI:

```text
channel originate Local/2001@lab-out/n extension tone@lab-source
```

Na B spusť:

```text
channel originate Local/1001@lab-out/n extension tone@lab-source
```

Vzdálená linka zvedne hovor a aplikace Echo vrací tón generovaný aplikací Milliwatt na volající ústředně. Hovor má skončit automaticky. V CLI sleduj navázání hovoru pomocí `core show channels`. Na obou VM lze zapnout `rtp set debug on` a po testu jej vypnout pomocí `rtp set debug off`.

### Důkaz TLS a SRTP

Na A před prvním hovorem spusť v samostatném terminálu:

```bash
sudo tcpdump -ni enp0s8 -s 0 -w /tmp/trunk.pcap \
  'host 192.168.56.12 and (tcp port 5061 or udp portrange 10000-10100)'
```

V CLI na A zapni `pjsip set logger on`, proveď jeden hovor, pak logger vypni pomocí `pjsip set logger off` a ukonči tcpdump. Pro nový TLS handshake spusť zachytávání před navázáním nového spojení, případně před hovorem restartuj službu na obou PBX. Ve Wiresharku použij `tcp.port == 5061 && tls` a `udp && ip.addr == 192.168.56.11 && ip.addr == 192.168.56.12`. V SIP logu zkontroluj SDP nabídku i odpověď s `RTP/SAVP` a `a=crypto`. Při zveřejnění výřezu překryj hodnoty klíčů za `inline:`.

### Záporné testy a obnova

Na PBX A lze spustit `sudo bash verify-rejections.sh`. Oba testovací skripty musí být ve stejném adresáři. Skript ověří TLS spojení s platným certifikátem, odmítnutí klienta bez certifikátu a ověření proti cizí CA. Pak pošle z PBX A nabídku obyčejného RTP, obnoví nastavení a zopakuje chráněný hovor.

- **Cizí CA.** Na A si vytvoř kopii `/etc/asterisk/pjsip.conf`. Vytvoř dočasný důvěryhodný soubor obsahující pouze jinou laboratorní CA a nastav na něj na A `ca_list_file`. Restartuj A a vyvolej A → B. TLS musí selhat při ověření certifikátu B. Obnov původní konfiguraci a restartuj A.
- **RTP místo SRTP.** Na A změň pouze `media_encryption=sdes` na `media_encryption=no` a spusť `sudo asterisk -rx 'pjsip reload'`. Zkus A → B. B musí odmítnout nabídku bez SRTP. Obnov konfiguraci A, znovu načti PJSIP a ověř úspěšný hovor.

## Záznamy z ověření

Při testu A → B prošlo 500 mediálních paketů v každém směru, při testu B → A jich prošlo 496. Nabídka obyčejného RTP dostala SIP 488. Po návratu k SRTP hovor prošel. Výpisy jsou na [projektovém webu](https://homel.vsb.cz/~luz0033/mkzo2/#vysledky).
