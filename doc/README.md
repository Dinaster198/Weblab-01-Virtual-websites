# Pruebas de monitorización apache
Para esto las haremos en la maquina de web, primero debmos generar algo de trafico, para que los logs no esten vacios, esto lo haremos mediante `curl`.
`curl -k https://apolo.olimpo.test/ >/dev/null |
curl -k https://apolo.olimpo.test/apolo1.txt >/dev/null`

## Rendimiento de solicitudes
El siguiente comando  mostrará los códigos de estado HTTP más comunes devueltos, lo que te
ayudará a identificar problemas

`awk '{print $9}' /var/log/apache2/apolo.olimpo.test.access.log | sort | uniq -c | sort -nr | head -10`

Salida:

```
vagrant@mercurio:~$ sudo awk '{print $9}' /var/log/apache2/apolo.olimpo.test.access.log | sort | uniq -c | sort -nr | head -10
      9 200
      2 404
      2 302
```
Estas son las solicitudes que gestiona nuestro servidor.

## Tiempo de respuesta

## Conexiones activas
Para verifcar las conexiones activas se utiliza el siguiente comando:
`ss -tan state established '( sport = :80 or dport = :80 )' | tail -n +2 | wc -l
`
Salida:
```
vagrant@mercurio:~$ ss -tan state established '( sport = :80 or dport = :80 )' | tail -n +2 | wc -l
0
```

## Uso de la CPU y Memoria
Monitoriza el uso de CPU y memoria en tiempo real con el comando:
`top -u www-data`.
Esto mostrará el consumo de recursos de Apache para el usuario www-data, que
normalmente ejecuta el servidor web.
Salida:
```
Tasks:  80 total,   1 running,  79 sleeping,   0 stopped,   0 zombie
%Cpu(s):  0.0 us,  0.0 sy,  0.0 ni,100.0 id,  0.0 wa,  0.0 hi,  0.0 si,  0.0 st 
MiB Mem :    960.5 total,    154.8 free,    288.0 used,    687.8 buff/cache     
MiB Swap:      0.0 total,      0.0 free,      0.0 used.    672.6 avail Mem 
 Unknown command - try 'h' for help 
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND                                                                                                                         
   2428 www-data  20   0    3412    172      0 S   0.0   0.0   0:00.22 htcacheclean                                                                                                                    
  14332 www-data  20   0 1219412  11176   6312 S   0.0   1.1   0:00.00 apache2                                                                                                                         
  14333 www-data  20   0 1219444  11652   6672 S   0.0   1.2   0:00.01 apache2  
```

## Tasas de error (códigos de estado 4xx, 5xx)
Un exceso de 4xx (errores de cliente) o 5xx (errores de servidor) puede indicar
configuraciones incorrectas, endpoints dañados o incluso ataques. 
Para identificar errores recurrentes en el servidor usamos:
`grep " 5[0-9][0-9] " /var/log/apache2/apolo.olimpo.test.access.log | wc -l`

Salida:
```
vagrant@mercurio:~$ sudo grep " 5[0-9][0-9] " /var/log/apache2/apolo.olimpo.test.access.log | wc -l
4
```
## Picos de tráfico y cuellos de botella
Monitorizar los patrones de tráfico te ayuda a predecir posibles problemas y a escalar en
consecuencia
Usa apachetop para ver estadísticas de solicitudes en tiempo real:

`apachetop -f /var/log/apache2/apolo.olimpo.test.access.log`

Salida:

```
last hit: 00:00:00         atop runtime:  0 days, 00:00:00             00:20:00
All:            0 reqs (   0.0/sec)          0.0B (    0.0B/sec)       0.0B/req
2xx:       0 ( 0.0%) 3xx:       0 ( 0.0%) 4xx:     0 ( 0.0%) 5xx:     0 ( 0.0%)
R (  1s):       0 reqs (   0.0/sec)          0.0B (    0.0B/sec)       0.0B/req
2xx:       0 ( 0.0%) 3xx:       0 ( 0.0%) 4xx:     0 ( 0.0%) 5xx:     0 ( 0.0%)


```
## Supervision de registros apache
Los registros son tu primera línea de defensa al depurar problemas de rendimiento de
Apache. Los dos archivos de registro principales son:

### Registros de accesso (access.log)
Lugar de almacenamiento: `/var/log/apache2/apolo.olimpo.test.access.log
Comando para ver registro:`tail -f /var/log/apache2/apolo.olimpo.test.access.log
`
Salida:
```
vagrant@mercurio:~$ sudo tail -f /var/log/apache2/apolo.olimpo.test.access.log
192.168.57.1 - - [03/Dec/2026:21:09:13 +0000] "GET /icons/blank.gif HTTP/1.1" 200 453 "https://apolo.olimpo.test/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:161.0) Gecko/20100101 Firefox/161.0"
192.168.57.1 - - [03/Dec/2026:21:09:13 +0000] "GET /icons/text.gif HTTP/1.1" 200 858 "https://apolo.olimpo.test/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:161.0) Gecko/20100101 Firefox/161.0"
192.168.57.1 - - [03/Dec/2026:21:09:13 +0000] "GET /icons/folder.gif HTTP/1.1" 200 530 "https://apolo.olimpo.test/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:161.0) Gecko/20100101 Firefox/161.0"
192.168.57.1 - - [03/Dec/2026:21:09:13 +0000] "GET /favicon.ico HTTP/1.1" 404 558 "https://apolo.olimpo.test/" "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:161.0) Gecko/20100101 Firefox/161.0"
192.168.57.11 - - [03/Dec/2026:21:37:51 +0000] "GET / HTTP/1.1" 302 528 "-" "hurl/8.1.0"
192.168.57.11 - - [03/Dec/2026:21:37:51 +0000] "GET / HTTP/1.1" 200 3995 "-" "hurl/8.1.0"
192.168.57.11 - - [03/Dec/2026:21:45:14 +0000] "GET / HTTP/1.1" 302 528 "-" "hurl/8.1.0"
192.168.57.11 - - [03/Dec/2026:21:45:14 +0000] "GET / HTTP/1.1" 200 3995 "-" "hurl/8.1.0"
192.168.57.11 - - [03/Dec/2026:23:58:33 +0000] "GET /apolo1.txt HTTP/1.1" 200 2085 "-" "curl/7.88.1"
192.168.57.11 - - [03/Dec/2026:23:58:33 +0000] "GET / HTTP/1.1" 200 3995 "-" "curl/7.88.1"

```

### Registros de errores (error.log)
Lugar de almacenamiento: `/var/log/apache2/apolo.olimpo.test.error.log
`

Comando para ver registro:`tail -f /var/log/apache2/apolo.olimpo.test.error.log
`

Salida:
```
vagrant@mercurio:~$ sudo tail -f /var/log/apache2/apolo.olimpo.test.error.log
[Thu Dec 03 21:02:20.809547 2026] [authz_host:error] [pid 5421:tid 5444] [client 192.168.57.1:64916] AH01753: access check of 'olimpo.test' to /solo-dominio/ failed, reason: unable to get the remote host name
[Thu Dec 03 21:02:20.810601 2026] [authz_core:error] [pid 5421:tid 5444] [client 192.168.57.1:64916] AH01630: client denied by server configuration: /var/www/apolo.olimpo.test/solo-ip/


```

## Grep para problemas especificos
Buscar errores 5xx:
`grep " 5[0-9][0-9] " /var/log/apache2/apolo.olimpo.test.access.log
`


## Buscar trafico de bots
Comando para buscar trafico de bots: `grep -i "bot" /var/log/apache2/apolo.olimpo.test.access.log
`

## Configuracion inicial
Partimos de la configuración de red y de la configuración del servidor web de la
actividad previa.

### Configuración del módulo status de Apache

Lo primero seria habilitar el modulo status: `sudo a2enmod status
`
Tarea ansible:
```
    - name: Enable the status module
      ansible.builtin.command: a2enmod status
      args: #comprueba si existe el archivo, si no exite lo se realiza la tarea.
        creates: /etc/apache2/mods-enabled/status.load
```

Configura la ubicación en el archivo de configuración del sitio, modificamos apolo.olimpo.test.conf y añadimos:
```
<Location "/server-status">
    SetHandler server-status
    Require ip 192.168.57.0/24   #red especifca podemos usar require local para solo accesode la maquina local
</Location>


```
Despues reiniciamos apache para aplicar cambios. `sudo systemctl restart apache2`
 
Ahora verificamos que la pagina de estado esta disponible navegando a: `http://apolo.olimpo.test/server-status` o usando curl `curl "http://apolo.olimpo.test/server-status?auto"
`

Salida curl:

```
vagrant@mercurio:~$ curl "http://apolo.olimpo.test/server-status?auto"
<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01//EN" "http://www.w3.org/TR/html4/strict.dtd">
<html><head>
<title>302 Found</title>
</head><body>
<h1>Found</h1>
<p>The document has moved <a href="https://apolo.olimpo.test/server-status?auto">here</a>.</p>
<hr>
<address>Apache/2.4.71 (Debian) Server at apolo.olimpo.test Port 80</address>
</body></html>

```

Salida web:

![web-status](img/image.png)