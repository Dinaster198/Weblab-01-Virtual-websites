# Secure Web Access with HTTPS

## 2.1 Prerequisites

For this task we need the previous lab working properly. Once it is checked, we
start preparing the security and install a firewall, where we open the ssh, http
and https ports.

This is done with Ansible tasks in `apache2.yml`.

Commands inside the VM:

```
sudo apt install ufw
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
sudo ufw status
```

Ansible tasks:

```yaml
    - name: Install ufw
      ansible.builtin.apt:
        name: ufw
        state: present
        update_cache: true

    - name: Allow SSH through the firewall
      ansible.builtin.command: ufw allow ssh
      changed_when: false

    - name: Allow HTTP and HTTPS through the firewall
      ansible.builtin.command: ufw allow "WWW Full"     # "Apache Full" does not exist in Debian 12; its equivalent is "WWW Full"
      changed_when: false

    - name: Enable the firewall
      ansible.builtin.command: ufw --force enable
      changed_when: false
```

To check that everything is fine we use `status`:

```
vagrant@mercurio:~$ sudo ufw status
Status: active

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW       Anywhere
WWW Full                   ALLOW       Anywhere
22/tcp (v6)                ALLOW       Anywhere (v6)
WWW Full (v6)              ALLOW       Anywhere (v6)

vagrant@mercurio:~$
```

## 2.2 Creating the SSL certificate

Before we can use any SSL certificate we must first enable `mod_ssl`, an Apache
module that provides support for SSL encryption. We use `a2enmod` to enable the
module and then restart the Apache server.

Commands inside the VM:

```
sudo a2enmod ssl
sudo systemctl restart apache2
```

Ansible task:

```yaml
    - name: Enable the SSL module
      ansible.builtin.command: a2enmod ssl
      args:
        creates: /etc/apache2/mods-enabled/ssl.load
```

Then we run inside `web` the command given in the PDF:

```
sudo openssl req -x509 -nodes \
     -days 365 \
     -newkey rsa:2048 \
     -keyout /etc/ssl/private/olimpo.key \
     -out /etc/ssl/certs/olimpo.test.crt
```

And we fill in the fields:

```
Country Name (2 letter code) [AU]:ES
State or Province Name (full name) [Some-State]:Andalucia
Locality Name (eg, city) []:Granada
Organization Name (eg, company) [Internet Widgits Pty Ltd]:Olimpo SA
Organizational Unit Name (eg, section) []:OlimpoDev
Common Name (e.g. server FQDN or YOUR name) []:*.olimpo.test
Email Address []:webmaster@olimpo.test
```

Now we generate the private key and the certificate in a single step. To do that
we create the `olimpo.cnf` file inside `mercurio.olimpo.test`:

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

Then, to create the certificate, we use the following command inside the VM,
from the directory that contains `olimpo.cnf`:

```
cd /vagrant/files/mercurio.olimpo.test
sudo openssl req -x509 -nodes \
     -days 825 \
     -newkey rsa:2048 \
     -keyout /etc/ssl/private/olimpo.test.key \
     -out /etc/ssl/certs/olimpo.test.crt \
     -config olimpo.cnf
```

Ansible task:

```yaml
    - name: Generate the self-signed certificate
      ansible.builtin.command: >-
        openssl req -x509 -nodes -days 825 -newkey rsa:2048
        -keyout /etc/ssl/private/olimpo.test.key
        -out /etc/ssl/certs/olimpo.test.crt
        -config /vagrant/files/mercurio.olimpo.test/olimpo.cnf
      args:
        creates: /etc/ssl/certs/olimpo.test.crt # avoids regenerating the certificate on every provision
```

Now we check that the SAN was recorded correctly.

Command inside the `web` VM:

```
openssl x509 -in /etc/ssl/certs/olimpo.test.crt -noout -text | grep -A 2 "Subject Alternative Name"
```

```
vagrant@mercurio:~$ openssl x509 -in /etc/ssl/certs/olimpo.test.crt -noout -text | grep -A 2 "Subject Alternative Name"
            X509v3 Subject Alternative Name:
                DNS:*.olimpo.test, DNS:olimpo.test
```

Ansible tasks for the check:

```yaml
    - name: Read the certificate
      ansible.builtin.command: >-
        openssl x509 -in /etc/ssl/certs/olimpo.test.crt -noout -text
      register: olimpo_certificate
      changed_when: false

    - name: Check the Subject Alternative Name
      ansible.builtin.assert:
        that:
          - "'DNS:*.olimpo.test' in olimpo_certificate.stdout"
          - "'DNS:olimpo.test' in olimpo_certificate.stdout"
        success_msg: "SAN correcto: *.olimpo.test, olimpo.test"
        fail_msg: "El certificado no contiene el SAN esperado"
```

## 2.3 Securing the key files

We secure the files with more restrictive permissions. We change the user and
group of the certificates and their access permissions.

Command inside the VM:

```
sudo chown root:ssl-cert /etc/ssl/private/olimpo.test.key
sudo chmod 640 /etc/ssl/private/olimpo.test.key
sudo chown root:root /etc/ssl/certs/olimpo.test.crt
sudo chmod 644 /etc/ssl/certs/olimpo.test.crt
```

Ansible tasks:

```yaml
    - name: Protect the private key
      ansible.builtin.file:
        path: /etc/ssl/private/olimpo.test.key
        owner: root
        group: ssl-cert
        mode: "0640"

    - name: Set the certificate permissions
      ansible.builtin.file:
        path: /etc/ssl/certs/olimpo.test.crt
        owner: root
        group: root
        mode: "0644"
```

## 2.4 Configuring Apache to use SSL

To enable our virtual host we need a configuration file. We make a copy of
`/etc/apache2/sites-available/default-ssl.conf` to create
`apolo.olimpo.test.ssl.conf` and we edit it. The file is kept in
`mercurio.olimpo.test`.

```apache
<IfModule mod_ssl.c>
    <VirtualHost _default_:443>
        ServerAdmin webmaster@olimpo.test
        ServerName apolo.olimpo.test
        DocumentRoot /var/www/apolo.olimpo.test

        ErrorLog ${APACHE_LOG_DIR}/apolo.olimpo.test.error.log
        CustomLog ${APACHE_LOG_DIR}/apolo.olimpo.test.access.log combined

        SSLEngine on
        SSLCertificateFile /etc/ssl/certs/olimpo.test.crt
        SSLCertificateKeyFile /etc/ssl/private/olimpo.test.key

        <Directory /var/www/apolo.olimpo.test>
            SSLRequireSSL
        </Directory>
    </VirtualHost>
</IfModule>
```

Ansible task that copies the file into the VM:

```yaml
    - name: Copy the SSL configuration of apolo
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/apolo.olimpo.test.ssl.conf
        dest: /etc/apache2/sites-available/
        remote_src: true
        owner: root
        group: root
        mode: "0644"
```

## 2.5 Enabling the changes in Apache

We need to enable the ssl module for the secure pages.

Command: `sudo a2enmod ssl`

Next we enable our virtual host with SSL.

Command: `sudo a2ensite apolo.olimpo.test.ssl.conf`

The `apache2ctl configtest` command tests whether there are configuration
errors.

Command: `sudo apache2ctl configtest`

And we restart the server to apply the changes.

Command: `sudo systemctl reload apache2`

Ansible task to enable SSL in the virtual hosts:

```yaml
    - name: Enable the SSL virtual hosts
      ansible.builtin.command: "a2ensite {{ item }}"
      args:
        creates: "/etc/apache2/sites-enabled/{{ item }}"
      loop:
        - apolo.olimpo.test.ssl.conf
```

We also enable the SSL module:

```yaml
    - name: Enable the SSL module
      ansible.builtin.command: a2enmod ssl
      args:
        creates: /etc/apache2/mods-enabled/ssl.load
```

Screenshot of the page working over https:

![https.work](img/image1.png)
![alt text](img/image.png)

## 2.6 Redirecting HTTP to HTTPS

Currently our configuration only answers HTTPS requests on port 443. It is good
practice to answer on port 80 as well, even when all the traffic must be
encrypted. We configure a VirtualHost to serve these unencrypted requests and
redirect them to HTTPS.

To do that we modify `apolo.olimpo.test.conf` and add the redirect:

```apache
    ServerName apolo.olimpo.test

    Redirect / https://apolo.olimpo.test/

    DocumentRoot /var/www/apolo.olimpo.test
```

We run configtest and reload apache2:

```
vagrant@mercurio:~$ sudo apachectl configtest
Syntax OK
vagrant@mercurio:~$ sudo systemctl reload apache2
```

## 2.7 Configuring atenea.olimpo.test

Now we do the same for atenea. We create `atenea.olimpo.test.ssl.conf`:

```apache
<IfModule mod_ssl.c>
    <VirtualHost _default_:443>
        ServerAdmin webmaster@olimpo.test
        ServerName atenea.olimpo.test
        DocumentRoot /var/www/atenea.olimpo.test

        ErrorLog ${APACHE_LOG_DIR}/atenea.olimpo.test.error.log
        CustomLog ${APACHE_LOG_DIR}/atenea.olimpo.test.access.log combined

        SSLEngine on
        SSLCertificateFile /etc/ssl/certs/olimpo.test.crt
        SSLCertificateKeyFile /etc/ssl/private/olimpo.test.key

        <Directory /var/www/atenea.olimpo.test>
            SSLRequireSSL
        </Directory>
    </VirtualHost>
</IfModule>
```

Then we add the redirect in `atenea.olimpo.test.conf`:

```apache
    ServerName atenea.olimpo.test
    Redirect / https://atenea.olimpo.test/
    DocumentRoot /var/www/atenea.olimpo.test
```

We create the Ansible task that copies the SSL configuration of atenea:

```yaml
    - name: Copy the SSL configuration of atenea
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/atenea.olimpo.test.ssl.conf
        dest: /etc/apache2/sites-available/
        remote_src: true
        owner: root
        group: root
        mode: "0644"
```

And we modify the Ansible task that enables SSL and add atenea:

```yaml
    - name: Enable the SSL virtual hosts
      ansible.builtin.command: "a2ensite {{ item }}"
      args:
        creates: "/etc/apache2/sites-enabled/{{ item }}"
      loop:
        - apolo.olimpo.test.ssl.conf
        - atenea.olimpo.test.ssl.conf
```

Check:

```
vagrant@mercurio:~$ sudo a2ensite atenea.olimpo.test.ssl.conf
Site atenea.olimpo.test.ssl already enabled
vagrant@mercurio:~$ sudo apache2ctl configtest
Syntax OK
vagrant@mercurio:~$ sudo systemctl reload apache2
```

Atenea website:

![atenea-web](img/image%20copy.png)
![atenea-web](img/image%20copy%202.png)

## Checking the configuration with Hurl

Hurl runs HTTP requests written in a text file and checks the status code and
the headers.

Hurl is not packaged in Debian 12, so the official `.deb` is downloaded and
installed by Ansible:

```yaml
    - name: Download Hurl
      ansible.builtin.get_url:
        url: https://github.com/Orange-OpenSource/hurl/releases/download/8.1.0/hurl_8.1.0_amd64.deb
        dest: /tmp/hurl_8.1.0_amd64.deb
        mode: "0644"

    - name: Install Hurl
      ansible.builtin.apt:
        deb: /tmp/hurl_8.1.0_amd64.deb
```

The test file is `test/secure.hurl`, in the repository. Vagrant mounts the
project root at `/vagrant` inside the VM, so the file is already available there
and it does not need to be copied:

```
GET http://apolo.olimpo.test/
HTTP 302
[Asserts]
header "Location" == "https://apolo.olimpo.test/"

GET https://apolo.olimpo.test/
[Options]
insecure: true
HTTP 200

GET http://atenea.olimpo.test/
HTTP 302
[Asserts]
header "Location" == "https://atenea.olimpo.test/"

GET https://atenea.olimpo.test/
[Options]
insecure: true
HTTP 200
```

What each block does:

- The port 80 virtual host must answer with a `302` redirect.
- `[Asserts]` with `header "Location"` checks that the redirect points to the
  HTTPS URL.
- The port 443 virtual host must serve the site with `200`.
- `insecure: true` accepts the self-signed certificate, which is not issued by
  a trusted certification authority.

We run the tests inside the web machine, from the shared folder:

```
vagrant@mercurio:~$ cd /vagrant
vagrant@mercurio:/vagrant$ hurl --test --insecure test/secure.hurl
Success /vagrant/test/secure.hurl (4 request(s) in 33 ms)
--------------------------------------------------------------------------------
Executed files:    1
Executed requests: 4 (117.6/s)
Succeeded files:   1 (100.0%)
Failed files:      0 (0.0%)
```

The name resolution uses the DNS machine, because `/etc/resolv.conf` points to
`192.168.57.10`, so no extra option is needed to resolve the site names.

Screenshot of the successful run for the report.
