# Virtual Websites Security

## Proteger un directiorio con .htaccess

Creamos  la carpeta privado dentro de apolo.olimpo.test. Dentro de mercurio.olimpo.test en apolo añadimos lo siguiente:
Esto aplica recursivamente a lo que haya dentro de apolo.olimpo.test

```
    <Directory /var/www/apolo.olimpo.test>
        Options Indexes FollowSymLinks
        AllowOverride AuthConfig
        Require all granted
    </Directory>

```

Despues añadimos una provision para hacer la comprobacion de la configuracion y recarga de apache, lo haremos mediante ansible. Aqui podremos ver las provisiones mediante ansible y las comprobaciones. 

Apache provision:
```
---
- name: Provisionar Apache
  hosts: web
  become: true

  tasks:
    - name: Copiar configuración del sitio apolo
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/apolo.olimpo.test.conf
        dest: /etc/apache2/sites-available/
        remote_src: true

    - name: Copiar configuración del sitio atenea
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/atenea.olimpo.test.conf
        dest: /etc/apache2/sites-available/
        remote_src: true

    - name: Habilitar sitios virtuales
      ansible.builtin.command: "a2ensite {{ item }}"
      args:
        creates: "/etc/apache2/sites-enabled/{{ item }}"
      loop:
        - apolo.olimpo.test.conf
        - atenea.olimpo.test.conf

    - name: Crear carpeta privada de apolo
      ansible.builtin.file:
        path: /var/www/apolo.olimpo.test/privado
        state: directory
        owner: www-data
        group: www-data
        mode: "0755"
    - name: Install htpasswd dependencies
      ansible.builtin.apt:
        name:
          - python3-passlib
          - python3-bcrypt
        state: present

    - name: Create Apache password file
      community.general.htpasswd:
        path: /etc/apache2/.htpasswd-apolo
        name: alumno
        password: "Alumno1212"
        crypt_scheme: bcrypt
        owner: root
        group: www-data
        mode: '0640'

    - name: Copiar .htaccess
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/privado/.htaccess
        dest: /var/www/apolo.olimpo.test/privado/.htaccess
        owner: www-data
        group: www-data
        mode: "0644"

    - name: Copy private page
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/privado/index.html
        dest: /var/www/apolo.olimpo.test/privado/index.html

    - name: Create solo-ip directory
      ansible.builtin.file:
        path: /var/www/apolo.olimpo.test/solo-ip
        state: directory
        owner: www-data
        group: www-data
        mode: "0755"

    - name: Copy solo-ip page
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/solo-ip/index.html
        dest: /var/www/apolo.olimpo.test/solo-ip/index.html

    - name: Comprobar configuración de Apache
      ansible.builtin.command: apache2ctl configtest
      changed_when: false

    - name: Recargar Apache
      ansible.builtin.service:
        name: apache2
        state: reloaded

```
Tambien modificamos la ruta en el vagrant file:
```
mercurio.vm.provision "ansible_local" do |ansible|
       ansible.playbook = "apache2.yml"
    end
```
## Creacion de usuarios y configurar
Descargamos las dependencias de .htaccess y creamos el archivo de la contraseña para el usuario:
Contraseña:Alumno1212
```
 - name: Install htpasswd dependencies
      ansible.builtin.apt:
        name:
          - python3-passlib
          - python3-bcrypt
        state: present

    - name: Create Apache password file
      community.general.htpasswd:
        path: /etc/apache2/.htpasswd-apolo
        name: alumno
        password: "Alumno1212"
        hash_scheme: bcrypt
        owner: root
        group: www-data
        mode: '0640'


```
Ahora crearemos .htaccess que ira dentro de privado y le añadimos lo siguiente:

```
AuthType Basic
AuthName "Acceso privado de Apolo"
AuthUserFile /etc/apache2/.htpasswd-apolo
Require valid-user
```
Este archivo se copiara dentro de la maquina mediante una provision de ansbile:

```
    - name: Copiar .htaccess
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/privado/.htaccess
        dest: /var/www/apolo.olimpo.test/privado/.htaccess
        owner: www-data
        group: www-data
        mode: "0644"

```

Ahora crearemos una pagina de prueba en el directorio que hemos creado protegido, lo llamaremos index.html que contendra:

``<h1>Contenido privado de Apolo</h1> ``

Y creamo respectivamente la tarea para ansible para copiar dicho archivo.

```
- name: Copy private page
  ansible.builtin.copy:
    src: /vagrant/files/apolo.olimpo.test/privado/index.html
    dest: /var/www/apolo.olimpo.test/privado/index.html

```
## Comprobar acceso 
En linux usariamos el comando sin credenciales:
``curl -i http://apolo.olimpo.test/privado/`` 
Con usuario creado y su contraseña:
``curl -i -u alumno http://apolo.olimpo.test/privado/``
En windows usariamos el comando sin credenciales:
``curl.exe -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/privado/``

```
PS C:\WINDOWS\System32> curl.exe -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/privado/
HTTP/1.1 401 Unauthorized
Date: Tue, 01 Dec 2026 17:30:55 GMT
Server: Apache/2.4.71 (Debian)
WWW-Authenticate: Basic realm="Acceso privado de Apolo"
Content-Length: 504
Content-Type: text/html; charset=iso-8859-1

<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01//EN" "http://www.w3.org/TR/html4/strict.dtd">
<html><head>
<title>401 Unauthorized</title>
</head><body>
<h1>Unauthorized</h1>
<p>This server could not verify that you
are authorized to access the document
requested.  Either you supplied the wrong
credentials (e.g., bad password), or your
browser doesn't understand how to supply
the credentials required.</p>
<hr>
<address>Apache/2.4.71 (Debian) Server at apolo.olimpo.test Port 80</address>
</body></html>
PS C:\WINDOWS\System32>

```


Con usuario creado y su contraseña:
``curl.exe -i --resolve apolo.olimpo.test:80:192.168.57.11 -u alumno http://apolo.olimpo.test/privado/``
```
PS C:\WINDOWS\System32> curl.exe -i --resolve apolo.olimpo.test:80:192.168.57.11 -u alumno http://apolo.olimpo.test/privado/
Enter host password for user 'alumno':
HTTP/1.1 200 OK
Date: Tue, 01 Dec 2026 17:45:18 GMT
Server: Apache/2.4.71 (Debian)
Last-Modified: Tue, 01 Dec 2026 17:15:09 GMT
ETag: "24-66195ab26cd5b"
Accept-Ranges: bytes
Content-Length: 36
Content-Type: text/html

<h1>Contenido privado de Apolo</h1>

```

## Restringir acceso a una pagina por IP
Primero crearemos la pagina para ello crearemos una carpeta en apolo llamada `solo-ip` y dentro de esta creamos la pagina `index.html`. Dentro de esta añadimos.
``Acceso permitido desde esta IP``. Para que esto se haga automaticamente se añade al la provision lo siguiente:
```
 - name: Create solo-ip directory
      ansible.builtin.file:
        path: /var/www/apolo.olimpo.test/solo-ip
        state: directory
        owner: www-data
        group: www-data
        mode: "0755"

    - name: Copy solo-ip page
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/solo-ip/index.html
        dest: /var/www/apolo.olimpo.test/solo-ip/index.html

```

## Configurar la restriccion
Ahora configuraremos apche para que la pagina del directorio solo-ip no sea accesible desde el host (192.168.57.1), pero siga disponible para el resto de las IPs. Para ello añadiremos a "apolo.olimpo.test" lo siguiente:

Esto hara que permita a todos menos a la IP que seleccionemos.
```
   <Directory /var/www/apolo.olimpo.test/solo-ip>
        <RequireAll>
            Require all granted
            Require not ip 192.168.57.1
        </RequireAll>
    </Directory>


```
## Comprobar el acceso desde el host
Para hacer la comprobacion usaremos: `curl.exe -i -H 'Host: apolo.olimpo.test' http://192.168.57.11/solo-ip/`  "Usamos .exe por ser en Windows, si es en linux no se usa el .exe"


Y nos dara error porque esta bloqueada la IP.

```
PS C:\WINDOWS\System32> curl.exe -i -H 'Host: apolo.olimpo.test' http://192.168.57.11/solo-ip/
HTTP/1.1 403 Forbidden
Date: Tue, 01 Dec 2026 18:48:10 GMT
Server: Apache/2.4.71 (Debian)
Content-Length: 54
Content-Type: text/html; charset=iso-8859-1

You do not have permission to access apolo.olimpo.test

```

## Comprobar el acceso desde el dns
Para esto descargamos primero curl en la maquina DNS, hacemos una tarea para ansible.
```
    - name: Instalar curl
      ansible.builtin.apt:
        name: curl
        state: present
        update_cache: true

```
Y despues usamos el comando:
``curl -i http://apolo.olimpo.test/solo-ip/``

Salida:
```
vagrant@ns1:~$ curl -i http://apolo.olimpo.test/solo-ip/
HTTP/1.1 200 OK
Date: Tue, 01 Dec 2026 18:55:44 GMT
Server: Apache/2.4.71 (Debian)
Last-Modified: Tue, 01 Dec 2026 18:05:31 GMT
ETag: "27-661965f3cff5b"
Accept-Ranges: bytes
Content-Length: 39
Content-Type: text/html


```

## Restringir el acceso a una pagina por dominio

Aqui restringiremos una página para que no se pueda acceder desde equipos cuyo nombre de dominio
sea olimpo.test. En particular, el servidor DNS (192.168.57.10, ns1.olimpo.test) deberá recibir una respuesta 403
Forbidden.

Primero crearemos una pagina en apolo, para ello creamos un directorio "solo-dominio" y dentro de este creamos una pagina "index.html". Dentro de este añadimos `Acceso permitido`.

Y mediante ansible creamos la carpeta y luego copiamos la pagina a esta.
```
    - name: Create solo-dominio directory
      ansible.builtin.file:
        path:  /var/www/apolo.olimpo.test/solo-dominio
        state: directory

    - name: Copy solo-dominio page
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/solo-dominio/index.html
        dest: /var/www/apolo.olimpo.test/solo-dominio/index.html

```
## Comprobacion resolucion inversa y directa

Para esto entramos en la maquina web y ejecutamos el comando ``dig -x 192.168.57.10 +short y dig ns1.olimpo.test +short ``

```
#Inversa
vagrant@mercurio:~$ dig -x 192.168.57.10 +short
ns1.olimpo.test.
#Directa
vagrant@mercurio:~$ dig ns1.olimpo.test +short
192.168.57.10

```
## Configurar y probar restriccion

Para configurar la restriccion seria similiar a la ip debemos añadir alfinal de "apolo.olimpo.test" lo siguiente:

Esto deniega a todo cliente cuya IP resuelva inversamente a un nombre dentro de olimpo.test
```
    <Directory /var/www/apolo.olimpo.test/solo-dominio>
        <RequireAll>
            Require all granted
            Require not host olimpo.test
        </RequireAll>
    </Directory>

```
Una vez provisionado hacemos las comprobaciones:

### Maquina web
Usamos el comando `getent hosts 192.168.57.10`


```
vagrant@mercurio:~$ getent hosts 192.168.57.10
192.168.57.10   ns1.olimpo.test
```

### Maquina dns

Usamos el comando `curl -i http://apolo.olimpo.test/solo-dominio/`
```
vagrant@ns1:~$ curl -i http://apolo.olimpo.test/solo-dominio/
HTTP/1.1 403 Forbidden
Date: Tue, 01 Dec 2026 19:38:09 GMT
Server: Apache/2.4.71 (Debian)
Content-Length: 54
Content-Type: text/html; charset=iso-8859-1

You do not have permission to access apolo.olimpo.tes

```

### Desde el host

Usamos el comando `curl.exe -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/solo-dominio/`
```
PS C:\WINDOWS\System32> curl.exe -i --resolve apolo.olimpo.test:80:192.168.57.11 http://apolo.olimpo.test/solo-dominio/
HTTP/1.1 200 OK
Date: Tue, 01 Dec 2026 19:39:31 GMT
Server: Apache/2.4.71 (Debian)
Last-Modified: Tue, 01 Dec 2026 19:14:45 GMT
ETag: "19-6619756d955c1"
Accept-Ranges: bytes
Content-Length: 25
Content-Type: text/html

<h1>Acceso permitido</h1>

```

## ESTADO FINAL DE ARCHIVOS

### Provisiones 

Apache:
```
---
- name: Provisionar Apache
  hosts: web
  become: true

  tasks:
    - name: Copiar configuración del sitio apolo
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/apolo.olimpo.test.conf
        dest: /etc/apache2/sites-available/
        remote_src: true

    - name: Copiar configuración del sitio atenea
      ansible.builtin.copy:
        src: /vagrant/files/mercurio.olimpo.test/atenea.olimpo.test.conf
        dest: /etc/apache2/sites-available/
        remote_src: true

    - name: Habilitar sitios virtuales
      ansible.builtin.command: "a2ensite {{ item }}"
      args:
        creates: "/etc/apache2/sites-enabled/{{ item }}"
      loop:
        - apolo.olimpo.test.conf
        - atenea.olimpo.test.conf

    - name: Crear carpeta privada de apolo
      ansible.builtin.file:
        path: /var/www/apolo.olimpo.test/privado
        state: directory
        owner: www-data
        group: www-data
        mode: "0755"
    - name: Install htpasswd dependencies
      ansible.builtin.apt:
        name:
          - python3-passlib
          - python3-bcrypt
        state: present

    - name: Create Apache password file
      community.general.htpasswd:
        path: /etc/apache2/.htpasswd-apolo
        name: alumno
        password: "Alumno1212"
        crypt_scheme: bcrypt
        owner: root
        group: www-data
        mode: '0640'

    - name: Copiar .htaccess
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/privado/.htaccess
        dest: /var/www/apolo.olimpo.test/privado/.htaccess
        owner: www-data
        group: www-data
        mode: "0644"

    - name: Copy private page
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/privado/index.html
        dest: /var/www/apolo.olimpo.test/privado/index.html

    - name: Create solo-ip directory
      ansible.builtin.file:
        path: /var/www/apolo.olimpo.test/solo-ip
        state: directory
        owner: www-data
        group: www-data
        mode: "0755"

    - name: Copy solo-ip page
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/solo-ip/index.html
        dest: /var/www/apolo.olimpo.test/solo-ip/index.html

    - name: Create solo-dominio directory
      ansible.builtin.file:
        path:  /var/www/apolo.olimpo.test/solo-dominio
        state: directory

    - name: Copy solo-dominio page
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/solo-dominio/index.html
        dest: /var/www/apolo.olimpo.test/solo-dominio/index.html

    - name: Comprobar configuración de Apache
      ansible.builtin.command: apache2ctl configtest
      changed_when: false

    - name: Recargar Apache
      ansible.builtin.service:
        name: apache2
        state: reloaded

```
DNS:
```
---
- name: Provisionar DNS
  hosts: dns
  become: true
  tasks:
    - name: Instalar Bind
      ansible.builtin.apt:
        name: bind9
        state: present
        update_cache: true
        
    - name: Instalar curl
      ansible.builtin.apt:
        name: curl
        state: present
        update_cache: true

    - name: Copiar opciones de Bind
      ansible.builtin.copy:
        src: files/ns1.olimpo.test/named.conf.options
        dest: /etc/bind/named.conf.options
        owner: root
        group: bind
        mode: "0644"

    - name: Copiar configuración de inicio de named
      ansible.builtin.copy:
        src: files/ns1.olimpo.test/named
        dest: /etc/default/named
        owner: root
        group: bind
        mode: "0644"

    - name: Copiar configuración local de zonas
      ansible.builtin.copy:
        src: files/ns1.olimpo.test/named.conf.local
        dest: /etc/bind/named.conf.local
        owner: root
        group: bind
        mode: "0644"

    - name: Copiar zona directa
      ansible.builtin.copy:
        src: files/ns1.olimpo.test/olimpo.test.dns
        dest: /var/lib/bind/olimpo.test.dns
        owner: root
        group: bind
        mode: "0644"

    - name: Copiar zona inversa
      ansible.builtin.copy:
        src: files/ns1.olimpo.test/192.168.57.dns
        dest: /var/lib/bind/192.168.57.dns
        owner: root
        group: bind
        mode: "0644"

    - name: Reiniciar Bind
      ansible.builtin.service:
        name: bind9
        state: restarted


    - name: Reiniciar Named
      ansible.builtin.service:
        name: named
        state: restarted


```
Vagrantfile:
```
# coding: utf-8
# -*- mode: ruby -*-
# vi: set ft=ruby :

Vagrant.configure("2") do |config|

  config.vm.box = "debian/bookworm64"
  config.ssh.insert_key = false
  
  config.vm.provider "virtualbox" do |vb|
    vb.gui = false
    vb.linked_clone = true
    vb.memory = "1024"
  end

  # Común a todas las máquinas
  
  config.vm.provision "shell", inline: <<-SHELL
    apt-get update -y
  SHELL

  # ns1.olimpo.test
  
  config.vm.define "dns" do |dns|

    dns.vm.hostname = "ns1.olimpo.test"
    
    dns.vm.network :private_network, ip: "192.168.57.10",
                   hostname: true

    # Instalar servidor DNS
    
    dns.vm.provision "bind9", type: "shell",
                     inline: "apt-get install -y bind9 bind9-dnsutils"

    dns.vm.provision "dns-resolv", type: "shell",
                     inline: "cp -v /vagrant/files/ns1.olimpo.test/resolv.conf /etc"

    # Configurar servidor DNS
    
    dns.vm.provision "ansible_local" do |ansible|
      ansible.playbook = "dns.yml"
    end
    
  end # dns

  # mercurio.olimpo.test

  config.vm.define "web" do |mercurio|
    
    mercurio.vm.hostname = "mercurio.olimpo.test"
    
    mercurio.vm.network :private_network, ip: "192.168.57.11",
                        hostname: true

                            # Instalar servidor web
    
    mercurio.vm.provision "shell", name: "apache2",
                          inline: "apt-get install -y apache2"

    mercurio.vm.provision "shell", name: "mercurio-resolv",
                          inline: "cp -v /vagrant/files/mercurio.olimpo.test/resolv.conf /etc"
    


    # Ficheros del servidor apolo
    
    mercurio.vm.synced_folder "files/apolo.olimpo.test", "/var/www/apolo.olimpo.test",
                              group: "www-data", owner: "www-data"

    # Ficheros del servidor atenea
    
    mercurio.vm.synced_folder "files/atenea.olimpo.test", "/var/www/atenea.olimpo.test",
                              group: "www-data", owner: "www-data"

    # Configurar servidor web
    
    mercurio.vm.provision "ansible_local" do |ansible|
       ansible.playbook = "apache2.yml"
    end

  end # mercurio
   
end 


```

Ansible.cfg;
```
[defaults]
remote_user = vagrant
inventory = inventory.yml
host_key_checking = False

```

Apolo.olimpo.test:
```
<VirtualHost *:80>

    ServerName apolo.olimpo.test

    DocumentRoot /var/www/apolo.olimpo.test

    ErrorDocument 403 "You do not have permission to access apolo.olimpo.test"
    ErrorDocument 404 /messages/404.html

    ErrorLog ${APACHE_LOG_DIR}/apolo.olimpo.test.error.log
    CustomLog ${APACHE_LOG_DIR}/apolo.olimpo.test.access.log combined

    <Directory /var/www/apolo.olimpo.test>
        Options Indexes FollowSymLinks
        AllowOverride AuthConfig
        Require all granted
    </Directory>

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

</VirtualHost>

```