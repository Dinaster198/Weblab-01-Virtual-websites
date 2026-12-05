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

GET http://apolo.olimpo.test/server-status?auto
HTTP 200
[Asserts]
body contains "Total Accesses"

GET https://apolo.olimpo.test/server-status?auto
[Options]
insecure: true
HTTP 200
[Asserts]
body contains "Total Accesses"