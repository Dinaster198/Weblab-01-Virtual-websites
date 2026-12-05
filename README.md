# Weblab 4: Apache Monitoring

Vagrant lab with two Debian 12 virtual machines: a DNS server (BIND9) and a web
server (Apache 2.4). Both websites, `apolo.olimpo.test` and `atenea.olimpo.test`,
are served from the same web machine through virtual hosts.

This practice adds Apache monitoring to the previous lab:

- `curl` is installed in the web machine to generate traffic and query the
  server.
- `mod_status` is enabled and a `/server-status` location is added to the
  `apolo` virtual host.
- The access and error logs of the virtual host are used to obtain metrics.
- `apachetop` can be used to watch requests in real time.

The HTTPS configuration and the access rules of the previous lab (Basic
authentication with `.htaccess`, IP and domain restrictions) are kept unchanged.

## Requirements

- VirtualBox 6.1 or newer
- Vagrant 2.3 or newer
- Internet access (to download the `debian/bookworm64` box and packages)
- A Linux, macOS or Windows host

## Machines

| Machine | Hostname | IP address | Service |
|---|---|---|---|
| `dns` | `ns1.olimpo.test` | `192.168.57.10` | BIND9 |
| `web` | `mercurio.olimpo.test` | `192.168.57.11` | Apache 2.4 with HTTPS and monitoring |

Network: `192.168.57.0/24`, host-only interface. The host is `192.168.57.1`.

## Quick start

```bash
# from the project directory (where the Vagrantfile is)
vagrant up
vagrant status
```

`vagrant up` creates both machines and runs the provisioning:

- A shell provisioner installs the base package (`bind9` or `apache2`).
- The `resolv.conf` of each machine is replaced with the one in `files/`.
- An `ansible_local` provisioner runs `dns.yml` or `apache2.yml` inside the VM.

Ansible is installed inside each VM by Vagrant the first time; the playbooks do
not need Ansible on the host.

## Name resolution on the host

The host must resolve the two site names. Add these lines to the host file:

- Linux / macOS: `/etc/hosts`
- Windows: `C:\Windows\System32\drivers\etc\hosts`

```text
192.168.57.11 apolo.olimpo.test
192.168.57.11 atenea.olimpo.test
```

Do not use the DNS machine as the resolver of the host: its forwarders point to
`10.0.2.2`, which only exists inside the VirtualBox NAT network.

## Project layout

```text
.
├── Vagrantfile                  # two VMs, synced folders, provisioners
├── dns.yml                      # Ansible playbook for the DNS server
├── apache2.yml                  # Ansible playbook for the web server
├── ansible.cfg                  # Ansible defaults
├── inventory.yml                # host inventory (for manual ansible runs)
├── README.md                    # this file
├── doc/
│   ├── README.md                # step-by-step report with the screenshots
│   └── img/                     # screenshots
├── test/
│   └── secure.hurl              # HTTP and HTTPS checks with Hurl
└── files/
    ├── apolo.olimpo.test/       # document root of apolo.olimpo.test
    ├── atenea.olimpo.test/      # document root of atenea.olimpo.test
    ├── mercurio.olimpo.test/    # Apache virtual hosts, olimpo.cnf, resolv.conf
    └── ns1.olimpo.test/         # BIND configuration and zone files
```

`files/apolo.olimpo.test` and `files/atenea.olimpo.test` are synced into the web
machine at `/var/www/apolo.olimpo.test` and `/var/www/atenea.olimpo.test`.

## What gets provisioned

### DNS server (`dns.yml`)

- `bind9`, `bind9-dnsutils` and `curl`.
- `named.conf.options`, `named.conf.local` and `/etc/default/named`.
- Forward zone `olimpo.test`:
  - `ns1` → `192.168.57.10`
  - `mercurio` → `192.168.57.11`
  - `apolo` and `atenea` → CNAME to `mercurio.olimpo.test`
- Reverse zone `57.168.192.in-addr.arpa`:
  - `10` → `ns1.olimpo.test`
  - `11` → `mercurio.olimpo.test`

### Web server (`apache2.yml`)

Firewall:

- Installs `ufw`, allows SSH and "WWW Full" (ports 80 and 443) and enables it.

Monitoring:

- Installs `curl`.
- Enables `mod_status` with `a2enmod status`, only when the module is not
  enabled yet.
- Adds a `/server-status` location to the `apolo` virtual host, restricted to
  `192.168.57.0/24`.

Certificate:

- Copies `files/mercurio.olimpo.test/olimpo.cnf` into the VM.
- Generates `/etc/ssl/private/olimpo.test.key` and
  `/etc/ssl/certs/olimpo.test.crt` with `openssl`, only when the certificate
  does not exist yet.
- Sets the key to `root:ssl-cert 0640` and the certificate to `root:root 0644`.
- Reads the certificate and asserts that the SAN contains `*.olimpo.test` and
  `olimpo.test`.

HTTPS:

- Enables `mod_ssl`.
- Copies and enables `apolo.olimpo.test.ssl.conf` and
  `atenea.olimpo.test.ssl.conf`.
- The port 80 virtual hosts redirect every request to `https://`.

Base lab (unchanged):

- Copies and enables the `apolo` and `atenea` virtual hosts.
- Creates `/var/www/apolo.olimpo.test/privado` and protects it with
  `AuthType Basic` and `/etc/apache2/.htpasswd-apolo`.
- Creates the `solo-ip` and `solo-dominio` directories and their pages.

Finally it runs `apache2ctl configtest` and restarts Apache.

## Certificate

The certificate is generated from `files/mercurio.olimpo.test/olimpo.cnf`:

```ini
[ req ]
default_bits       = 2048
prompt             = no
default_md         = sha256
distinguished_name = dn
x509_extensions    = v3_req

[ dn ]
C            = ES
ST           = Andalucia
L            = Granada
O            = Olimpo SA
OU           = OlimpoDev
CN           = *.olimpo.test
emailAddress = webmaster@olimpo.test

[ v3_req ]
basicConstraints = CA:FALSE
keyUsage         = digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName   = @alt_names

[ alt_names ]
DNS.1 = *.olimpo.test
DNS.2 = olimpo.test
```

It is self-signed, so the browser shows a warning. That is expected in this lab
and the page is opened from the advanced options.

Because the certificate is created only when
`/etc/ssl/certs/olimpo.test.crt` does not exist, it is kept between provisions.
To generate it again after editing `olimpo.cnf`:

```bash
vagrant ssh web -c "sudo rm -f /etc/ssl/certs/olimpo.test.crt /etc/ssl/private/olimpo.test.key"
vagrant provision web --provision-with ansible_local
```

## Checking with Hurl

`test/secure.hurl` checks the redirects on port 80 and the pages on port 443:

```
GET http://apolo.olimpo.test/
HTTP 302
[Asserts]
header "Location" == "https://apolo.olimpo.test/"

GET https://apolo.olimpo.test/
[Options]
insecure: true
HTTP 200
```

(atenea is checked in the same way).

The project is mounted at `/vagrant`, so the test file is already available
inside the web machine:

```bash
vagrant ssh web -c "cd /vagrant && hurl --test --insecure test/secure.hurl"
```

Expected output:

```text
Success /vagrant/test/secure.hurl (4 request(s) in 33 ms)
Executed files:    1
Executed requests: 4 (100.0%)
Succeeded files:   1 (100.0%)
Failed files:      0 (0.0%)
```

Hurl is not packaged in Debian 12, so `apache2.yml` downloads the official
`hurl_8.1.0_amd64.deb` from GitHub and installs it with `apt`.

## Testing by hand

From the host (Linux, macOS or Windows with `curl.exe`):

```bash
curl -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/
curl -k -i --resolve apolo.olimpo.test:443:192.168.57.11 https://apolo.olimpo.test/
```

The first one answers `302` with `Location: https://apolo.olimpo.test/`; the
second one answers `200`.

Inside the web machine `curl` is installed by the playbook:

```bash
vagrant ssh web -c "curl -k -s -o /dev/null -w '%{http_code}\n' https://apolo.olimpo.test/"
```

## Monitoring

The status page is provided by `mod_status`:

```bash
vagrant ssh web -c "curl -s 'http://localhost/server-status?auto'"
```

The `?auto` parameter returns plain `key: value` metrics (`Total Accesses`,
`ReqPerSec`, `BytesPerSec`, `BusyWorkers`, `IdleWorkers`, `CPULoad`, ...). The
HTML page is available at `http://localhost/server-status` from the web machine.

Debian's `status.conf` keeps `Require local`, so the status page is only
available from the machine itself. The `apolo` virtual host overrides that
location with `Require ip 192.168.57.0/24`, but port 80 redirects every request
to HTTPS with `Redirect /`. As a result,
`curl http://apolo.olimpo.test/server-status?auto` answers `302`, and the
redirected HTTPS request gets `403` because it does not come from the local
machine. Read the metrics through `localhost` from the web machine.

Logs:

```text
/var/log/apache2/apolo.olimpo.test.access.log
/var/log/apache2/apolo.olimpo.test.error.log
/var/log/apache2/atenea.olimpo.test.access.log
/var/log/apache2/atenea.olimpo.test.error.log
```

Common metrics, run inside the web machine (`vagrant ssh web`):

```bash
# HTTP status codes
sudo awk '{print $9}' /var/log/apache2/apolo.olimpo.test.access.log | sort | uniq -c | sort -nr | head -10

# 5xx responses
sudo awk '$9 ~ /^5[0-9][0-9]$/' /var/log/apache2/apolo.olimpo.test.access.log | wc -l

# Established connections on port 80
ss -tan state established '( sport = :80 or dport = :80 )' | tail -n +2 | wc -l

# Apache processes
top -b -n 1 -u www-data
```

`apachetop` is available in Debian 12, but the playbook does not install it. To
use it:

```bash
vagrant ssh web -c "sudo apt-get install -y apachetop"
vagrant ssh web -c "sudo apachetop -f /var/log/apache2/apolo.olimpo.test.access.log"
```

## Reprovisioning

After editing the playbooks or the files in `files/`:

```bash
vagrant reload --provision                 # restart and provision both machines
vagrant provision web --provision-with ansible_local
vagrant provision dns --provision-with ansible_local
```

`vagrant up` on a machine that already exists does not run the provisioners
again; use `vagrant reload --provision` or `vagrant provision`.

Named shell provisioners: `apache2`, `mercurio-resolv`, `bind9`, `dns-resolv`.

## Stop and destroy

```bash
vagrant halt        # power off, keep the machines
vagrant up          # start them again
vagrant destroy -f  # delete both machines
```

## Troubleshooting

- **The site does not answer on 443**: check `sudo apache2ctl -M | grep ssl` and
  `sudo ss -lntp | grep 443` inside the web machine. If the module is missing,
  the `<IfModule mod_ssl.c>` block is ignored and `configtest` still says
  `Syntax OK`.
- **`apache2ctl: command not found`** when using `vagrant ssh`: the script is in
  `/usr/sbin`, so run `sudo /usr/sbin/apache2ctl configtest`.
- **The browser warns about the certificate**: expected with a self-signed
  certificate. If the error is `NET::ERR_CERT_COMMON_NAME_INVALID`, the SAN is
  missing or wrong; check it with
  `openssl x509 -in /etc/ssl/certs/olimpo.test.crt -noout -text`.
- **CRLF in the files**: `.gitattributes` forces LF. Keep the repository in LF so
  the scripts and playbooks work inside the Linux VMs.

## Notes on the assignment

- The assignment uses `sudo ufw allow "Apache Full"`. That profile does not
  exist in Debian 12 (it comes from Ubuntu), so the playbook uses
  `sudo ufw allow "WWW Full"`, which opens 80 and 443.
- The assignment mixes the names `olimpo.key` / `olimpo.crt` with
  `olimpo.test.key` / `olimpo.test.crt`, and no command creates `olimpo.crt`.
  This repository uses `olimpo.test.key` and `olimpo.test.crt` everywhere.
- The assignment suggests `Require local` for `/server-status`. That only
  allows `127.0.0.1` and `::1`, so a request to `apolo.olimpo.test` would get
  `403`. The `apolo` virtual host uses `Require ip 192.168.57.0/24` instead.
- The port 80 virtual host redirects every request with `Redirect /`, and the
  redirect is processed before the status handler. The status page is therefore
  read through `localhost` from the web machine, not through
  `http://apolo.olimpo.test/server-status`.
- `apachetop` is not installed by the playbook, so it has to be installed
  manually to follow the traffic section of the report.

## Documentation

`doc/README.md` contains the step-by-step report of the practice, with the
command, the Ansible task and the output of every check, following the sections
of the assignment.
