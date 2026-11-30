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
Ahora crearemos .htaccess que ira dentro de privado y le añadimos lo siguiente:

```
<Directory /var/www/apolo.olimpo.test/privado>
AuthType Basic
AuthName "Acceso privado de Apolo"
AuthUserFile /etc/apache2/.htpasswd-apolo
Require valid-user

echo "Contenido privado de Apolo" | sudo tee
/var/www/apolo.olimpo.test/privado/index.htm

</Directory>

```