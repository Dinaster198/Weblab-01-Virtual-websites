# Weblab 2: Virtual Hosts, Authentication and Access Control

Vagrant lab with two Debian 12 virtual machines: a DNS server (BIND9) and a web
server (Apache 2.4). Both websites, `apolo.olimpo.test` and `atenea.olimpo.test`,
are served from the same web machine through virtual hosts.

The lab covers three ways of protecting a resource:

- HTTP Basic authentication with `.htaccess` and an `htpasswd` file.
- Restricting a page by client IP address.
- Restricting a page by client domain name (reverse DNS).

## Requirements

- VirtualBox 6.1 or newer
- Vagrant 2.3 or newer
- Internet access (to download the `debian/bookworm64` box and packages)
- A Linux, macOS or Windows host

## Machines

| Machine | Hostname | IP address | Service |
|---|---|---|---|
| `dns` | `ns1.olimpo.test` | `192.168.57.10` | BIND9 |
| `web` | `mercurio.olimpo.test` | `192.168.57.11` | Apache 2.4 |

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

If you prefer not to touch the hosts file, every `curl` command below uses
`--resolve` and works without it.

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
│   ├── README.md                # step-by-step lab report
│   └── img/                     # screenshots
└── files/
    ├── apolo.olimpo.test/       # document root of apolo.olimpo.test
    ├── atenea.olimpo.test/      # document root of atenea.olimpo.test
    ├── mercurio.olimpo.test/    # Apache virtual host files and resolv.conf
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

- Copies and enables the `apolo` and `atenea` virtual hosts.
- Creates `/var/www/apolo.olimpo.test/privado` and protects it with
  `AuthType Basic` and `/etc/apache2/.htpasswd-apolo`.
- Creates the `solo-ip` and `solo-dominio` directories and their pages.
- Runs `apache2ctl configtest` and reloads Apache.

Virtual host rules added to `apolo.olimpo.test`:

```apache
<Directory /var/www/apolo.olimpo.test/solo-ip>
    <RequireAll>
        Require all granted
        Require not ip 192.168.57.1
    </RequireAll>
</Directory>

<Directory /var/www/apolo.olimpo.test/solo-dominio>
    <RequireAll>
        Require all granted
        Require not host olimpo.test
    </RequireAll>
</Directory>
```

## Access matrix

| URL | From the host (`192.168.57.1`) | From the DNS VM (`192.168.57.10`) |
|---|---|---|
| `http://apolo.olimpo.test/` | 200 | 200 |
| `http://apolo.olimpo.test/solo-ip/` | **403** (IP denied) | 200 |
| `http://apolo.olimpo.test/solo-dominio/` | 200 | **403** (domain denied) |
| `http://apolo.olimpo.test/privado/` | **401** without credentials | 401 without credentials |
| `http://apolo.olimpo.test/privado/` with credentials | 200 | 200 |
| `http://atenea.olimpo.test/` | 403 (no index page) | 403 |
| `http://atenea.olimpo.test/atenea.html` | 200 | 200 |

Why the difference:

- `solo-ip` denies the host address explicitly with `Require not ip`.
- `solo-dominio` denies any client whose IP reverse-resolves to a name inside
  `olimpo.test`. The host has no PTR record, so it is allowed.
- `privado` uses Basic authentication: 401 until valid credentials are sent.

## Credentials

```text
user:     alumno
password: Alumno1212
```

They are created by the `community.general.htpasswd` task in `apache2.yml`
(bcrypt hash, file `/etc/apache2/.htpasswd-apolo`, mode `0640 root:www-data`).
Change the password there and reprovision the web machine.

## Testing

### From the host

Linux / macOS:

```bash
curl -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/
curl -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/solo-ip/
curl -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/solo-dominio/
curl -i --resolve apolo.olimpo.test:80:192.168.57.11 -u alumno:Alumno1212 http://apolo.olimpo.test/privado/
```

Windows uses `curl.exe` with the same arguments.

### From the DNS machine

```bash
vagrant ssh dns
curl -i http://apolo.olimpo.test/solo-ip/
curl -i http://apolo.olimpo.test/solo-dominio/
```

### Check the virtual host configuration

```bash
vagrant ssh web -c 'sudo /usr/sbin/apache2ctl configtest'
```

Expected output: `Syntax OK`.

Apache logs:

```text
/var/log/apache2/apolo.olimpo.test.access.log
/var/log/apache2/apolo.olimpo.test.error.log
```

## Reprovisioning

After editing the playbooks or the files in `files/`:

```bash
vagrant provision                      # both machines
vagrant provision web --provision-with ansible_local
vagrant provision dns --provision-with ansible_local
```

Named shell provisioners: `apache2`, `mercurio-resolv`, `bind9`, `dns-resolv`.

## Stop and destroy

```bash
vagrant halt        # power off, keep the machines
vagrant up          # start them again
vagrant destroy -f  # delete both machines
```

## Troubleshooting

- **`apache2ctl: command not found`** when using `vagrant ssh`: the script is in
  `/usr/sbin`, so run `sudo /usr/sbin/apache2ctl configtest`.
- **`Could not open password file`** in the Apache error log: the `htpasswd` task
  did not run. Reprovision the web machine.
- **`Require host` does not work**: the web machine must be able to reverse
  resolve the client IP. Check `getent hosts 192.168.57.10` on the web machine and
  that `/etc/resolv.conf` points to `192.168.57.10`.
- **CRLF in the files**: `.gitattributes` forces LF. Keep the repository in LF so
  the scripts and playbooks work inside the Linux VMs.

## Documentation

`doc/README.md` contains the detailed step-by-step report of the lab, including
the commands used and the output of every check.
