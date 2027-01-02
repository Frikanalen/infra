# microk8s_cert_renewal

Renews the two MicroK8s certificates that last one year, 45 days before they
expire, from a weekly systemd timer on every node.

- `front-proxy-client.crt`: MicroK8s never renews it. When prod's expired on
  2026-12-21, metrics-server answered 401 to every API server and
  `v1beta1.metrics.k8s.io` was down until it was reissued on 2027-01-02.
- `server.crt`: MicroK8s' apiserver-kicker replaces it only once it has
  expired, by stopping kubelite and restarting every container on the node.
  That restarted 36 containers on prod-kube-1 on 2026-12-21.

kube-apiserver reloads both files when they change, so a renewal restarts
nothing. The front proxy file was checked that way on both clusters on
2027-01-02. The cluster agent (port 25000, used when nodes join) reads
`server.crt` at start and keeps the old one until it is next restarted.

Each node has its own `front-proxy-ca`, so every node renews for itself. Old
certificates are kept in `/var/snap/microk8s/common/certs-renewal-backup`.

    microk8s-cert-renewal --check     # report only, exits 10 if one is due
    systemctl start microk8s-cert-renewal
