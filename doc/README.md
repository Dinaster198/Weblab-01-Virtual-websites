# Virtual Websites Security

## 2.1 Pre-requisitos
Para esta tarea necesitamos tener el anterior laboratorio funcionando correctamente. 
Una vez comprobado empezaremos preparando la seguridad e instalaremos un cortafuegos en el cual abriremos los puertos de ssh, http y https.
Esto lo realizaremos con una tarea de ansbile en apache2.yml:
Comando dentro de la VM:
``
sudo apt install ufw|
sudo ufw allow ssh|
sudo ufw allow 80/tcp|
sudo ufw allow 443/tcp|
sudo ufw enable|
sudo ufw status
``

```
    - name: Install ufw
      ansible.builtin.apt:
        name: ufw
        state: present
        update_cache: true

    - name: Allow SSH through the firewall
      ansible.builtin.command: ufw allow ssh
      changed_when: false

    - name: Allow HTTP and HTTPS through the firewall
      ansible.builtin.command: ufw allow "WWW Full"     #apache full no existe el perfil en debian12 su equivalente es WWW Full
      changed_when: false

    - name: Enable the firewall
      ansible.builtin.command: ufw --force enable
      changed_when: false
```
Para comprobar que esta todo bien usamos status:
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
## Creacion del certificado SSL
Antes de poder utilizar cualquier certificado SSL, primero debemos habilitar mod_ssl, un módulo de Apache que proporciona compatibilidad con el cifrado SSL. Utiliza el comando a2enmod para activar el módulo, luego reinicia el servidor Apache.
Los comandos dentro de la VM:

``sudo a2enmod ssl |
sudo systemctl restart apache2
``

Usamos ansible para provisionar la tarea

```
    - name: Enable the SSL module
      ansible.builtin.command: a2enmod ssl
      args:
        creates: /etc/apache2/mods-enabled/ssl.load

```
Despues ejecutamos dentro de web el comando dado por el pdf:
`
sudo openssl req -x509 -nodes \
     -days 365 \
     -newkey rsa:2048 \
     -keyout /etc/ssl/private/olimpo.key \
     -out /etc/ssl/certs/olimpo.test.crt
`

Y rellenamos los campos:

```
Country Name (2 letter code) [AU]:ES
State or Province Name (full name) [Some-State]:Andalucia
Locality Name (eg, city) []:Granada
Organization Name (eg, company) [Internet Widgits Pty Ltd]:Olimpo SA
Organizational Unit Name (eg, section) []:OlimpoDev
Common Name (e.g. server FQDN or YOUR name) []:*.olimpo.test
Email Address []:webmaster@olimpo.test

```

Ahora generearemos la clave privada y el cretificado en un solo paso, para ello creamos el archivo `olimpo.cnf` dentro de "mercurio.olimpo.test".
```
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

Despues para crear el certificado usamos el comando:
Dentro de la VM:

``
sudo openssl req -x509 -nodes \
-days 365 \
-newkey rsa:2048 \
-keyout /etc/ssl/private/olimpo.key \
-out /etc/ssl/certs/olimpo.test.crt
``

Tarea ansible:
```
    - name: Generate the self-signed certificate
      ansible.builtin.command: >-
        openssl req -x509 -nodes -days 825 -newkey rsa:2048
        -keyout /etc/ssl/private/olimpo.test.key
        -out /etc/ssl/certs/olimpo.test.crt
        -config /vagrant/files/mercurio.olimpo.test/olimpo.cnf
      args:
        creates: /etc/ssl/certs/olimpo.test.crt #evita regenerar el certificado en cada provision

```

Ahora verificaremos que el SAN quedo grabado correctamente: 
Comando en la VM de web: ``openssl x509 -in /etc/ssl/certs/olimpo.test.crt -noout -text | grep -A 2 "Subject Alternative Name"``

```
vagrant@mercurio:~$ openssl x509 -in /etc/ssl/certs/olimpo.test.crt -noout -text | grep -A 2 "Subject Alternative Name"
            X509v3 Subject Alternative Name: 
                DNS:*.olimpo.test, DNS:olimpo.test
            X509v3 Subject Key Identifier: 

```

Tarea de ansible para la comprobacion:
```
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

## 2.3 Aseugrar los ficheros de claves