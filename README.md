# Secure SIP Trunk between Asterisk PBXs using TLS and SRTP

Dokumentaci otevři v `web/dist/index.html`. Desetiminutový scénář pro dva řečníky je v [prezentace.md](prezentace.md). Podrobný postup od vytvoření VM po měření je v [rucni-reprodukce.md](rucni-reprodukce.md).

Sedm slidů je v [prezentaci v ChatGPT Spaces](page://page_1ce9581cdaf48191952359fc743a4214). Přístup k ní se spravuje samostatně.

## Spuštění ve VirtualBoxu

1. Na Windows použij PowerShell 7, VirtualBox, Git for Windows a Debian 13.4 amd64 netinst ISO v adresáři Downloads. Příkaz `pwsh -File ./create-vms.ps1` vytvoří dvě nové VM a spustí instalátor. Skript předpokládá existující VirtualBox Host-Only Ethernet Adapter s adresou 192.168.56.1/24. Pokud VM už existují, otevři je rovnou v VirtualBox Manageru.
2. VM mají NAT na prvním adaptéru a Host-Only na druhém. SSH se překládá pouze na localhost. PBX A používá `127.0.0.1:2221` a PBX B `127.0.0.1:2222`. Účet je `labadmin`. Náhodné heslo je lokálně v `.virtualbox/guest-password.txt`. Po nasazení je změň.
3. V Git Bash spusť `bash make-certs.sh`. Skript ověří oba certifikáty v roli TLS serveru i klienta, včetně jména a IP adresy v SAN. Klíč CA zůstává na hostiteli v adresáři `keys/`. Statický SIP kontakt používá IP z certifikátu, takže SIP volání nemusí překládat laboratorní názvy přes DNS.
4. V Git Bash spusť `bash provision-vms.sh a` a `bash provision-vms.sh b`. Provisioning zkopíruje konfigurace a certifikát příslušné PBX, sestaví Asterisk 22.12.0 a spustí službu. První sestavení může trvat několik minut. Pokud se nelze přihlásit přes SSH, zkontroluj konzoli VM. V Debianu musí běžet `openssh-server` a uživatel musí mít přístup k `sudo`.
5. Skript používá pro Host-Only rozhraní `enp0s8`. Pokud se rozhraní jmenuje jinak, zjisti jméno přes `ip -br link` a spusť v příslušné VM `sudo bash ~/mkzo2/deploy-guest.sh a JMÉNO_ROZHRANÍ`, případně s `b`. Stav ověř přes `systemctl status mkzo2-asterisk`.

Případné ruční nasazení používá stejné soubory. V domovském adresáři uživatele ve VM připrav `mkzo2/install-asterisk.sh`, `mkzo2/deploy-guest.sh`, `mkzo2/logger.conf`, podadresář `mkzo2/pbx-a` nebo `mkzo2/pbx-b` a odpovídající složku `mkzo2/keys/a` nebo `mkzo2/keys/b` se třemi soubory `ca.crt`, `pbx.crt`, `pbx.key`. Z adresáře `~/mkzo2` spusť `sudo bash install-asterisk.sh` a `sudo bash deploy-guest.sh a` nebo `sudo bash deploy-guest.sh b`.

## Ověření hovoru

Z hostitele můžeš spustit `bash provision-vms.sh a verify` a `bash provision-vms.sh b verify`. Každý běh restartuje volající laboratorní PBX, zachytí testovací hovor a vypíše výsledky. Výpis a zachycený provoz zůstanou v dočasném adresáři ve VM, jehož cestu skript vypíše.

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

Z hostitele můžeš spustit `bash provision-vms.sh a reject`. Skript ověří TLS spojení s platným certifikátem, odmítnutí klienta bez certifikátu a ověření proti cizí CA. Pak pošle z PBX A nabídku obyčejného RTP, obnoví nastavení a zopakuje chráněný hovor.

- **Cizí CA.** Na A si vytvoř kopii `/etc/asterisk/pjsip.conf`. Vytvoř dočasný důvěryhodný soubor obsahující pouze jinou laboratorní CA a nastav na něj na A `ca_list_file`. Restartuj A a vyvolej A → B. TLS musí selhat při ověření certifikátu B. Obnov původní konfiguraci a restartuj A.
- **RTP místo SRTP.** Na A změň pouze `media_encryption=sdes` na `media_encryption=no` a spusť `sudo asterisk -rx 'pjsip reload'`. Zkus A → B. B musí odmítnout nabídku bez SRTP. Obnov konfiguraci A, znovu načti PJSIP a ověř úspěšný hovor.

## Záznamy z ověření

Adresář `evidence/` obsahuje dva zachycené hovory ze skutečného měření 1. prosince 2026, začerněné SIP výpisy a výsledky záporných testů. A → B přenesl 500 paketů v každém směru. B → A přenesl 496 v každém směru. Nabídka obyčejného RTP dostala SIP 488 a hovor po návratu k SRTP prošel. Popis a výpisy jsou také na projektovém webu.

Před odevzdáním doplň na web skutečný podíl obou autorů. Obhajoba trvá 10 minut. Dodaný e-mail uvádí 13. týden, původní zadání uvádí 14. cvičení. Termín si potvrďte u vyučujícího.
