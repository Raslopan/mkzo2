# Ruční reprodukce labu od nuly

Tento návod reprodukuje nasazenou konfiguraci Asterisk 22.12.0 na Debianu 13. Při původním nasazení se VM vytvořily pomocí VirtualBox CLI, konfigurace se přenesla přes SSH a Asterisk sestavil ze zdroje. Následující postup ukazuje stejné kroky ručně. Pokud už původní dvojice běží, při zkoušce se stejnými porty a adresami ji nejdřív vypni.

## 1. Vytvoř VM ve VirtualBoxu

1. V nástroji pro správu sítí vyber nebo vytvoř host-only adaptér s IPv4 192.168.56.1 a maskou 255.255.255.0. Pro tento lab vypni jeho DHCP server.
2. Vytvoř dvě VM typu Debian 64-bit, každou s 2 GB RAM, 2 vCPU a dynamickým 16GB diskem VDI. Připoj instalační ISO Debian 13.4 amd64 netinst. Pro ruční instalaci přeskoč automatickou instalaci VirtualBoxu.
3. Na každé VM nastav adaptér 1 na NAT a adaptér 2 na stejný host-only adaptér. V rozšířeném nastavení NAT přidej TCP pravidlo s host IP 127.0.0.1, guest IP prázdnou a guest portem 22. Host port je 2221 pro A a 2222 pro B.
4. V Debian instalátoru použij NAT rozhraní pro připojení k síti, hostname `pbx-a` nebo `pbx-b` a doménu `lab`. Vytvoř účet `labadmin` a nastav vlastní heslo. Nech-li root heslo prázdné, standardní Debian instalátor přidělí správu přes sudo prvnímu uživateli. Vyber úlohy SSH server a standard system utilities. Nainstaluj zavaděč na virtuální disk a po dokončení nabootuj z disku.
5. Z Windows otevři `ssh -p 2221 labadmin@127.0.0.1` a v druhém okně `ssh -p 2222 labadmin@127.0.0.1`. Ověř `sudo -v`, `ip -br addr` a `ip route`. NAT je v našem labu `enp0s3`, host-only `enp0s8`. Instalace balíčků vyžaduje funkční výchozí trasu a DNS na NATu.

## 2. Nastav host-only síť a start služby

Soubor `deploy-guest.sh` obsahuje přesné definice dvou jednotek systemd. Ve VM vytvoř `/etc/systemd/system/mkzo2-hostonly.service` pomocí `sudoedit` a vlož definici z prvního bloku `cat`. Nahraď proměnnou `iface` názvem host-only rozhraní ve všech řádcích, včetně BindsTo a After. Nahraď `address` hodnotou 192.168.56.11 na A nebo 192.168.56.12 na B. Řádek s flush je určen pro vyhrazené host-only rozhraní.

Pokud host-only rozhraní spravuje NetworkManager, použij blok z `deploy-guest.sh`, který ho označí za nespravované. Potom na obou VM spusť:

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now mkzo2-hostonly.service
ip -br addr show enp0s8
```

Z A ověř `ping -c 3 192.168.56.12`, z B `ping -c 3 192.168.56.11`. Do `/etc/hosts` na každé VM přidej mapování `192.168.56.11 pbx-a.lab` a `192.168.56.12 pbx-b.lab` pro pomocné nástroje. SIP kontakty používají přímo IP.

## 3. Sestav Asterisk

Na každé VM spusť následující příkazy. Stejná verze a závislosti jsou zapsané v `install-asterisk.sh`.

```bash
sudo apt-get update
sudo apt-get install -y build-essential pkg-config ca-certificates curl patch bzip2 \
  libssl-dev libxml2-dev libncurses-dev libsqlite3-dev uuid-dev libjansson-dev \
  libsrtp2-dev python3-dev libedit-dev openssl tcpdump
mkdir -p ~/asterisk-build
cd ~/asterisk-build
base=https://downloads.asterisk.org/pub/telephony/asterisk
curl -fSLO "$base/asterisk-22.12.0.tar.gz"
curl -fSLO "$base/asterisk-22.12.0.sha256"
sha256sum --check asterisk-22.12.0.sha256
```

Po úspěšném ověření pokračuj:

```bash
tar -xzf asterisk-22.12.0.tar.gz
cd asterisk-22.12.0
./configure --with-pjproject-bundled
make -j2
sudo make install
sudo make samples
asterisk -V
```

`make samples` spusť na čisté instalaci před nasazením vlastních konfigurací. PJSIP obstarává SIP a TLS. Modul `res_srtp` využívá libsrtp pro chráněná média.

## 4. Vystav certifikáty

Pracuj na hostiteli v čerstvém klonu projektu v Git Bash. Spusť `bash make-certs.sh`, nebo pro ruční variantu proveď stejné OpenSSL příkazy v pořadí uvedeném ve skriptu.

1. Připrav adresář `keys` a vytvoř kořenový pár `ca.key` a `ca.crt` příkazem `openssl req -x509`. Kořenový certifikát má `CA:TRUE` a použití pro podpis certifikátů.
2. Pro A i B vytvoř vlastní klíč a žádost CSR. A má DNS SAN `pbx-a.lab` a IP SAN `192.168.56.11`. B má `pbx-b.lab` a `192.168.56.12`. V rozšíření uveď `serverAuth,clientAuth`, protože každá PBX zastává obě role.
3. Podepiš obě CSR příkazem `openssl x509 -req` pomocí stejné CA. Ověř oba certifikáty přes `openssl verify` pro TLS server podle IP i jména a pro klientské použití.
4. Připrav každé VM jen vlastní `pbx.crt`, `pbx.key` a veřejný `ca.crt`. Klíč CA zůstává u vás na hostiteli.

## 5. Přenes soubory a nainstaluj konfiguraci

Z kořene projektu v Git Bash nejprve proveď příkazy pro A. Zopakuj je pro B se změnou `a` na `b` a portu na 2222.

```bash
side=a
port=2221
host=labadmin@127.0.0.1
ssh -p "$port" "$host" 'install -d -m 700 ~/mkzo2-import'
scp -P "$port" "pbx-$side/"*.conf logger.conf "$host:mkzo2-import/"
scp -P "$port" "keys/$side/"{ca.crt,pbx.crt,pbx.key} "$host:mkzo2-import/"
```

Na každé VM nainstaluj soubory z jejího importního adresáře:

```bash
cd ~/mkzo2-import
id asterisk || sudo useradd --system --no-create-home --shell /usr/sbin/nologin asterisk
sudo install -d -m 750 -o root -g asterisk /etc/asterisk/keys
sudo install -m 640 -o root -g asterisk ca.crt pbx.crt pbx.key /etc/asterisk/keys/
sudo install -m 644 pjsip.conf extensions.conf rtp.conf logger.conf /etc/asterisk/
sudo install -d -o asterisk -g asterisk /var/lib/asterisk /var/log/asterisk /var/spool/asterisk
sudo chown -R asterisk:asterisk /var/lib/asterisk /var/log/asterisk /var/spool/asterisk
```

Vytvoř `/etc/systemd/system/mkzo2-asterisk.service` pomocí `sudoedit`. Vlož druhý blok jednotky ze skriptu `deploy-guest.sh` mezi začátkem `[Unit]` a koncem `WantedBy=multi-user.target`. Jednotka závisí na host-only síti, vytváří runtime adresář a spouští Asterisk pod účtem `asterisk`. Pak spusť:

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now mkzo2-asterisk.service
sudo systemctl is-active mkzo2-hostonly.service mkzo2-asterisk.service
sudo asterisk -rx 'pjsip show transports'
sudo asterisk -rx 'pjsip show endpoints'
sudo asterisk -rx 'module show like res_srtp'
```

Očekávej vlastní host-only IP na portu 5061, endpoint pro protistranu a modul SRTP ve stavu Running. Změny TLS transportu nebo certifikátů načti restartem služby.

## 6. Pochop konfiguraci, kterou jste nasadili

- **Transport** v `pjsip.conf` otevírá TLS 1.2 na vlastní IP. `verify_server` ověřuje protistranu v roli serveru. `verify_client` a `require_client_cert` ověřují a vyžadují klientský certifikát.
- **Endpoint, AoR a identify** určují parametry hovoru, pevný cíl a mapování příchozí IP na trunk. SIP kontakt obsahuje IP a ta je v certifikátu. První pokus s názvem v `/etc/hosts` selhal při SIP DNS překladu. Pevné adresy s odpovídajícím IP SAN problém vyřešily.
- **Média** mají `media_encryption=sdes`, zákaz fallbacku a `direct_media=no`. Tím jsou obě PBX v mediální cestě. `rtp.conf` omezuje výběr portů na UDP rozsah 10000–10100.
- **Dialplan** A směruje 2001 na B a B směruje 1001 na A. Kontext `from-trunk` zvedne lokální linku a vrací zvuk přes Echo. Kontext `lab-source` spouští Milliwatt a ukončí test po deseti sekundách.

## 7. Ověř hovor, zachyť média a zhodnoť výsledek

Na obou stranách otevři `sudo asterisk -rvvv`. Na příjemci spusť `pjsip set logger on`. Na A spusť `channel originate Local/2001@lab-out/n extension tone@lab-source`. Pro opačný směr na B spusť `channel originate Local/1001@lab-out/n extension tone@lab-source`. Zapnutý logger po testu vypni příkazem `pjsip set logger off`.

Pro PCAP na A použij třetí SSH záložku. Začni zachytávat před novým TLS spojením:

```bash
sudo tcpdump -ni enp0s8 -s 0 -w /tmp/trunk.pcap \
  'host 192.168.56.12 and (tcp port 5061 or udp portrange 10000-10100)'
```

Po hovoru zastav tcpdump. Pro kopii na hostitele ve VM spusť `sudo install -m 600 -o labadmin /tmp/trunk.pcap ~/trunk.pcap`. Na hostiteli spusť `scp -P 2221 labadmin@127.0.0.1:trunk.pcap .`. Ve Wiresharku hledej TLS filtrem `tcp.port == 5061 && tls` a média filtrem `udp && ip.addr == 192.168.56.11 && ip.addr == 192.168.56.12`.

Spoj dohromady tři důkazy. SIP sekvence INVITE, 200 OK a ACK dokládá sestavení hovoru. TLS handshake a aplikační data na TCP 5061 dokládají chráněnou signalizaci. SDP s RTP/SAVP a a=crypto v nabídce i odpovědi dokládá vyjednání SRTP a obousměrné UDP pakety dokládají tok médií. Ve sdílených výpisech začerni klíč za `inline:`.

Záporné testy jsou v `verify-rejections.sh`. Obsahují pokusy OpenSSL s platným certifikátem, bez klientského certifikátu a s cizí CA. Pro ruční zkoušku RTP zkopíruj konfiguraci A jako zálohu, nastav na A `media_encryption=no` a načti PJSIP. Hovor má dostat SIP 488 od B. Obnov soubor A, znovu načti PJSIP a ověř funkční hovor. Naměřené výstupy najdeš v `evidence/`.

## Když se něco pokazí

| Příznak | První kontrola |
|---|---|
| SSH odmítne spojení | Běží správná VM, její SSH server a odpovídá NAT pravidlo host portu? |
| Instalace balíčků selhává na DNS | Ověř na NAT adaptéru adresu a výchozí trasu. Při původním nasazení bylo na A nutné opravit nastavení NAT adaptéru. |
| Asterisk nemá TLS transport | Zkontroluj host-only IP, práva ke klíči a `sudo journalctl -u mkzo2-asterisk -n 40`. |
| Hovor se nedostane k protistraně | Zkontroluj statický kontakt, dosažitelnost druhé IP, SAN a mapování identify. |
| Hovor má SIP 488 | Porovnej nabídku SDP, povinné SRTP a podporované kodeky obou stran. |
