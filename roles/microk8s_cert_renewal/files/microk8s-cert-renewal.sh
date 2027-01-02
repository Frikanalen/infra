#!/usr/bin/env bash
# Managed by Ansible (infra roles/microk8s_cert_renewal).
#
# Renews the two MicroK8s certificates that last one year, before they expire.
# Same keys, CAs, names and options as MicroK8s uses (gen_server_cert and
# gen_proxy_client_cert in actions/common/utils.sh). kube-apiserver reloads
# both files by itself, so nothing is restarted. See the role's README.
#
# usage: microk8s-cert-renewal [--check]
#   --check  only report; exits 10 if something is due
set -euo pipefail
umask 077

CERTS=${CERTS_DIR:-/var/snap/microk8s/current/certs}
BACKUP=${BACKUP_DIR:-/var/snap/microk8s/common/certs-renewal-backup}
DAYS_LEFT=${DAYS_LEFT:-45}
GROUP=${CERT_GROUP:-microk8s}
check=false
[ "${1:-}" = "--check" ] && check=true

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
due=0

renew() { # name, CA name, extra arguments for "openssl req"
  local name=$1 ca=$2
  shift 2
  local crt=$CERTS/$name.crt key=$CERTS/$name.key cacrt=$CERTS/$ca.crt

  if openssl x509 -noout -checkend $((DAYS_LEFT * 86400)) -in "$crt" >/dev/null; then
    echo "$name.crt: ok, $(openssl x509 -noout -enddate -in "$crt")"
    return
  fi
  due=1
  echo "$name.crt: due, $(openssl x509 -noout -enddate -in "$crt")"
  if $check; then return; fi

  # "prompt = no" makes openssl ignore -subj.
  sed '/^prompt = no/d' "$CERTS/csr.conf" >"$tmp/subj.conf"
  local conf=$CERTS/csr.conf
  [ $# -gt 0 ] && conf=$tmp/subj.conf
  openssl req -new -sha256 -key "$key" -out "$tmp/$name.csr" -config "$conf" "$@"
  openssl x509 -req -sha256 -days 365 -in "$tmp/$name.csr" \
    -CA "$cacrt" -CAkey "$CERTS/$ca.key" -set_serial "0x4$(openssl rand -hex 15)" \
    -extensions v3_ext -extfile "$CERTS/csr.conf" -out "$tmp/$name.crt"

  # Never install a certificate that MicroK8s would reject: its
  # apiserver-kicker answers a server.crt that doesn't verify by restarting
  # every container on the node.
  openssl verify -no-CAfile -no-CApath -partial_chain -trusted "$cacrt" "$tmp/$name.crt"
  if [ "$(openssl x509 -noout -pubkey -in "$tmp/$name.crt")" != "$(openssl pkey -pubout -in "$key")" ]; then
    echo "$name.crt: new certificate does not match the key, not installed" >&2
    exit 1
  fi
  if [ "$(openssl x509 -noout -subject -in "$tmp/$name.crt")" != "$(openssl x509 -noout -subject -in "$crt")" ]; then
    echo "$name.crt: subject would change, not installed" >&2
    exit 1
  fi

  mkdir -p "$BACKUP"
  cp -p "$crt" "$BACKUP/$name.crt.$(date -u +%Y%m%dT%H%M%SZ)"
  # Rename into place, so that no reader sees half a file.
  install -m 0660 -g "$GROUP" "$tmp/$name.crt" "$crt.new"
  mv "$crt.new" "$crt"
  echo "$name.crt: renewed, $(openssl x509 -noout -enddate -in "$crt")"
}

renew front-proxy-client front-proxy-ca -subj "/CN=front-proxy-client"
renew server ca

if $check && [ "$due" = 1 ]; then exit 10; fi
