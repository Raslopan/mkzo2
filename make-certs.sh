#!/bin/bash
set -euo pipefail
umask 077
export MSYS2_ARG_CONV_EXCL=/CN=
cd "$(dirname "$0")"
mkdir -p keys
cd keys
if [[ -f ca.key || -f ca.crt ]]; then
    echo "A CA already exists in keys/. Move it away before generating a new lab PKI." >&2
    exit 1
fi

openssl req -x509 -newkey rsa:3072 -nodes -days 365 -sha256 \
  -subj '/CN=MKZO2 Lab CA' -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout ca.key -out ca.crt
for side in a b; do
    name="pbx-$side.lab"
    if [[ $side == a ]]; then address=192.168.56.11; else address=192.168.56.12; fi
    mkdir "$side"
    openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$name" \
      -keyout "$side/pbx.key" -out "$side/pbx.csr"
    printf 'subjectAltName=DNS:%s,IP:%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth,clientAuth\n' "$name" "$address" > "$side/extensions"
    openssl x509 -req -in "$side/pbx.csr" -CA ca.crt -CAkey ca.key -CAcreateserial \
      -days 90 -sha256 -extfile "$side/extensions" -out "$side/pbx.crt"
    cp ca.crt "$side/ca.crt"
    openssl verify -purpose sslserver -verify_hostname "$name" -CAfile ca.crt "$side/pbx.crt"
    openssl verify -purpose sslserver -verify_ip "$address" -CAfile ca.crt "$side/pbx.crt"
    openssl verify -purpose sslclient -CAfile ca.crt "$side/pbx.crt"
done
