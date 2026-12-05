# Weblab 4: Apache Monitoring

Monitoring practice for the Apache 2.4 web server (`mercurio.olimpo.test`,
`192.168.57.11`) of the previous Vagrant lab. The web machine is provisioned
with `apache2.yml`; the commands below are run inside it with `vagrant ssh web`.

## Apache status module

`apache2.yml` installs `curl` and enables `mod_status`:

```yaml
- name: Enable the status module
  ansible.builtin.command: a2enmod status
  args:
    creates: /etc/apache2/mods-enabled/status.load
```

The `apolo` virtual host adds the status location:

```apache
<Location "/server-status">
    SetHandler server-status
    Require ip 192.168.57.0/24
</Location>
```

Read the metrics from the web machine:

```bash
vagrant ssh web -c "curl -s 'http://localhost/server-status?auto'"
```

`?auto` returns `key: value` metrics such as `Total Accesses`, `ReqPerSec`,
`BytesPerSec`, `BusyWorkers`, `IdleWorkers` and `CPULoad`.

## Metrics

Run these inside the web machine (`vagrant ssh web`).

### Request performance

```bash
sudo awk '{print $9}' /var/log/apache2/apolo.olimpo.test.access.log | sort | uniq -c | sort -nr | head -10
```

### Active connections

```bash
ss -tan state established '( sport = :80 or dport = :80 )' | tail -n +2 | wc -l
```

### CPU and memory

```bash
top -b -n 1 -u www-data
```

### Error rates

```bash
# 5xx responses
sudo awk '$9 ~ /^5[0-9][0-9]$/' /var/log/apache2/apolo.olimpo.test.access.log | wc -l

# 4xx responses
sudo awk '$9 ~ /^4[0-9][0-9]$/' /var/log/apache2/apolo.olimpo.test.access.log | wc -l
```

The assignment uses `grep " 5[0-9][0-9] " ...`; with the `combined` log format
that pattern can also match the response size, so the `awk` version above checks
the status field only.

### Traffic peaks and bottlenecks

`apachetop` is available in Debian 12, but the playbook does not install it:

```bash
vagrant ssh web -c "sudo apt-get install -y apachetop"
vagrant ssh web -c "sudo apachetop -f /var/log/apache2/apolo.olimpo.test.access.log"
```

## Logs

```bash
vagrant ssh web -c "sudo tail -f /var/log/apache2/apolo.olimpo.test.access.log"
vagrant ssh web -c "sudo tail -f /var/log/apache2/apolo.olimpo.test.error.log"
```

Log files of the virtual hosts:

```text
/var/log/apache2/apolo.olimpo.test.access.log
/var/log/apache2/apolo.olimpo.test.error.log
/var/log/apache2/atenea.olimpo.test.access.log
/var/log/apache2/atenea.olimpo.test.error.log
```

Search for 5xx errors and bot traffic:

```bash
sudo grep " 5[0-9][0-9] " /var/log/apache2/apolo.olimpo.test.access.log
sudo grep -i "bot" /var/log/apache2/apolo.olimpo.test.access.log
```

## Notes

- Debian's `status.conf` uses `Require local`, so the status page is only
  available from the machine itself. The `apolo` virtual host overrides it with
  `Require ip 192.168.57.0/24`.
- The port 80 virtual host redirects every request with `Redirect /`, and the
  redirect runs before the status handler. Therefore
  `curl http://apolo.olimpo.test/server-status?auto` answers `302`, and the
  redirected HTTPS request gets `403` because it does not come from the local
  machine. Read the metrics through `localhost` from the web machine.

## Documentation

`doc/README.md` contains the step-by-step report of the practice.
