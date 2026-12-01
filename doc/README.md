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

    - name: Copiar .htaccess
      ansible.builtin.copy:
        src: /vagrant/files/apolo.olimpo.test/privado/.htaccess
        dest: /var/www/apolo.olimpo.test/privado/.htaccess
        owner: www-data
        group: www-data
        mode: "0644"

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

