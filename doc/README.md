# Apache monitoring tests
For this we will work on the web machine. First we must generate some traffic so that the logs are not empty; we will do this with `curl`.
`curl -k https://apolo.olimpo.test/ >/dev/null |
curl -k https://apolo.olimpo.test/apolo1.txt >/dev/null`

## Request performance
The following command will show the most common HTTP status codes returned, which will
help you identify problems

`awk '{print $9}' /var/log/apache2/apolo.olimpo.test.access.log | sort | uniq -c | sort -nr | head -10`

Output:

```
vagrant@mercurio:~$ sudo awk '{print $9}' /var/log/apache2/apolo.olimpo.test.access.log | sort | uniq -c | sort -nr | head -10
      9 200
      2 404
      2 302
```
These are the requests handled by our server.

## Response time

## Active connections
To check the active connections, the following command is used:
`ss -tan state established '( sport = :80 or dport = :80 )' | tail -n +2 | wc -l
`
Output:
```
vagrant@mercurio:~$ ss -tan state established '( sport = :80 or dport = :80 )' | tail -n +2 | wc -l
0
```

## CPU and memory usage
Monitor CPU and memory usage in real time with the command:
`top -u www-data`.
This will show the resource consumption of Apache for the www-data user, which
normally runs the web server.
Output:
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

## Error rates (4xx, 5xx status codes)
An excess of 4xx (client errors) or 5xx (server errors) can indicate
incorrect configurations, broken endpoints or even attacks. 
To identify recurring errors on the server we use:
`grep " 5[0-9][0-9] " /var/log/apache2/apolo.olimpo.test.access.log | wc -l`

Output:
```
vagrant@mercurio:~$ sudo grep " 5[0-9][0-9] " /var/log/apache2/apolo.olimpo.test.access.log | wc -l
4
```
## Traffic peaks and bottlenecks
Monitoring traffic patterns helps you predict possible problems and scale
accordingly
Use apachetop to see request statistics in real time:

`apachetop -f /var/log/apache2/apolo.olimpo.test.access.log`

Output:

```
last hit: 00:00:00         atop runtime:  0 days, 00:00:00             00:20:00
All:            0 reqs (   0.0/sec)          0.0B (    0.0B/sec)       0.0B/req
2xx:       0 ( 0.0%) 3xx:       0 ( 0.0%) 4xx:     0 ( 0.0%) 5xx:     0 ( 0.0%)
R (  1s):       0 reqs (   0.0/sec)          0.0B (    0.0B/sec)       0.0B/req
2xx:       0 ( 0.0%) 3xx:       0 ( 0.0%) 4xx:     0 ( 0.0%) 5xx:     0 ( 0.0%)


```
## Apache log monitoring
Logs are your first line of defense when debugging Apache performance problems.
The two main log files are:

### Access logs (access.log)
Storage location: `/var/log/apache2/apolo.olimpo.test.access.log
Command to view the log:`tail -f /var/log/apache2/apolo.olimpo.test.access.log
`
Output:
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

### Error logs (error.log)
Storage location: `/var/log/apache2/apolo.olimpo.test.error.log
`

Command to view the log:`tail -f /var/log/apache2/apolo.olimpo.test.error.log
`

Output:
```
vagrant@mercurio:~$ sudo tail -f /var/log/apache2/apolo.olimpo.test.error.log
[Thu Dec 03 21:02:20.809547 2026] [authz_host:error] [pid 5421:tid 5444] [client 192.168.57.1:64916] AH01753: access check of 'olimpo.test' to /solo-dominio/ failed, reason: unable to get the remote host name
[Thu Dec 03 21:02:20.810601 2026] [authz_core:error] [pid 5421:tid 5444] [client 192.168.57.1:64916] AH01630: client denied by server configuration: /var/www/apolo.olimpo.test/solo-ip/


```

## Grep for specific problems
Search for 5xx errors:
`grep " 5[0-9][0-9] " /var/log/apache2/apolo.olimpo.test.access.log
`


## Search for bot traffic
Command to search for bot traffic: `grep -i "bot" /var/log/apache2/apolo.olimpo.test.access.log
`

## Initial configuration
We start from the network configuration and the web server configuration of the
previous activity.

### Apache status module configuration

The first thing would be to enable the status module: `sudo a2enmod status
`
Ansible task:
```
    - name: Enable the status module
      ansible.builtin.command: a2enmod status
      args: #checks whether the file exists; if it does not exist, the task is run.
        creates: /etc/apache2/mods-enabled/status.load
```

Configure the location in the site configuration file: we modify apolo.olimpo.test.conf and add:
```
<Location "/server-status">
    SetHandler server-status
    Require ip 192.168.57.0/24   #specific network; we can use require local to allow access only from the local machine
</Location>


```
Then we restart apache to apply the changes. `sudo systemctl restart apache2`
 
Now we verify that the status page is available by browsing to: `http://apolo.olimpo.test/server-status` or using curl `curl "http://apolo.olimpo.test/server-status?auto"
`

curl output:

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

Web output:

![web-status](img/image.png)
