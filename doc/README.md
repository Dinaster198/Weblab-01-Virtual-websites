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

## 2.3 Asegurar los ficheros de claves
Aseguraremos los ficheros con permisos más restrictivos. Cambiaremos el usuario y grupo de pertenencia de los certificados y los permisos de acceso.
Comando para la VM:

``
sudo chown root:ssl-cert /etc/ssl/private/olimpo.test.key |
sudo chmod 640 /etc/ssl/private/olimpo.test.key |
sudo chown root:root /etc/ssl/certs/olimpo.test.crt |
sudo chmod 644 /etc/ssl/certs/olimpo.test.crt |
``
Tarea de ansible:

```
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

## Configurar Apache para usar SSl
Para activar nuestro sitio virtual necesitamos un fichero de configuración. Haremos una copia del fichero /etc/apache2/sites-available/default-ssl.conf para crear nuestra apolo.olimpo.test.ssl.conf. Editaremos el fichero apolo.olimpo.test.ssl.conf. Esto ira en "mercurio.olimpo.test".
```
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
Tarea de ansible que copia el archivo a la VM:
```
    - name: Copy the SSL configuration of apolo
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/apolo.olimpo.test.ssl.conf
        dest: /etc/apache2/sites-available/
        remote_src: true
        owner: root
        group: root
        mode: "0644"

```
## Habilitar cambios en Apache
Necesitamos habilitar el módulo ssl para las páginas seguras.

Comando: `sudo a2enmod ssl`

Lo siguiente es habilitar nuestro servidor virtual con SSL.

Comando:`sudo a2ensite apolo.olimpo.test.ssl.conf`

Mediante el comando apache2ctl configtest permite probar si hay fallos de configuración.

Comando: `sudo apache2ctl configtest`

Y reinciamos el servidor para aplicar los cambios.

Comando: `sudo systemctl reload apache2`

Tarea ansible para habilitar el SSL en host virtuales:

```
    - name: Enable the SSL virtual hosts
      ansible.builtin.command: "a2ensite {{ item }}"
      args:
        creates: "/etc/apache2/sites-enabled/{{ item }}"
      loop:
        - apolo.olimpo.test.ssl.conf

```
Tambien habilitamos el modulo SSL:
```
    - name: Enable the SSL module
      ansible.builtin.command: a2enmod ssl
      args:
        creates: /etc/apache2/mods-enabled/ssl.load

```
Captura de la pagina funcionando con https:
![https.work](img/image1.png)
![alt text](img/image.png)

## Redirigir HTTP a HTTPS
Actualmente, nuestra configuración solo responde a solicitudes HTTPS en el puerto 443.
Es una buena práctica responder también en el puerto 80, incluso si se desea forzar que
todo el tráfico esté cifrado. Vamos a configurar un VirtualHost para atender estas
solicitudes no cifradas y redirigirlas a HTTPS.

Para esto vamos a modificar "apolo.olimpo.test.conf":

Añadimos redirect.
```

    ServerName apolo.olimpo.test

    Redirect / https://apolo.olimpo.test/

    DocumentRoot /var/www/apolo.olimpo.test

```
Ejecutamos configtest y reload de apache2:

```
vagrant@mercurio:~$ sudo apachectl configtest
sudo systemctl reload apache2
Syntax OK
vagrant@mercurio:~$ 
```


## Configuracion de atenea
Ahora lo mismo pero para Atenea, creamos atenea.olimpo.test.ssl.conf
```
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
Despues añadimos el redirect en "atenea.olimpo.test.conf"
```
    ServerName atenea.olimpo.test
    Redirect / https://atenea.olimpo.test/
    DocumentRoot /var/www/atenea.olimpo.test

```
Creamos la tarea de ansible para copiar la configuracion SSl de atenea:
```
    - name: Copy the SSL configuration of atenea
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/atenea.olimpo.test.ssl.conf
        dest: /etc/apache2/sites-available/
        remote_src: true
        owner: root
        group: root
        mode: "0644"

```
Y modifcamos la tarea de ansible de activacion de SSL y añadimos a atenea.
```
    - name: Enable the SSL virtual hosts
      ansible.builtin.command: "a2ensite {{ item }}"
      args:
        creates: "/etc/apache2/sites-enabled/{{ item }}"
      loop:
        - apolo.olimpo.test.ssl.conf
        - atenea.olimpo.test.ssl.conf
```

Comprobacion:
```
vagrant@mercurio:~$ sudo a2ensite atenea.olimpo.test.ssl.conf
Site atenea.olimpo.test.ssl already enabled
vagrant@mercurio:~$ sudo apache2ctl configtest
Syntax OK
vagrant@mercurio:~$ sudo systemctl reload apache2
```
Atenea web:
![atenea-web](img/image%20copy.png)
![atenea-web](img/image%20copy%202.png)

## Comprobaciones con HURL
Para esto creamos la tarea de ansibles de descargar hurl y installar.

```
    - name: Download Hurl
      ansible.builtin.get_url:
        url: https://github.com/Orange-OpenSource/hurl/releases/download/8.1.0/hurl_8.1.0_amd64.deb
        dest: /tmp/hurl_8.1.0_amd64.deb
        mode: "0644"

    - name: Install Hurl
      ansible.builtin.apt:
        deb: /tmp/hurl_8.1.0_amd64.deb

```

Despues creamos el archivo secure.hurl.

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
Una vez provisionado entramos en la maquina web despues en vagrant y despues en la carpeta test y ejecutamos el siguiente comando:
``hurl --test --insecuresecure.hurl
``

```
vagrant@mercurio:/vagrant/test$ hurl --test --insecure secure.hurl
Success secure.hurl (4 request(s) in 30 ms)
--------------------------------------------------------------------------------
Executed files:    1
Executed requests: 4 (129.0/s)
Succeeded files:   1 (100.0%)
Failed files:      0 (0.0%)
Duration:          31 ms (0h:0m:0s:31ms)

vagrant@mercurio:/vagrant/test$ 
```