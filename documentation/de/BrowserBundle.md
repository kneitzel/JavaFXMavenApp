# JavaFX im Browser mit unkernel starten

Das optionale Maven-Profil verpackt die JavaFX-Anwendung und ihre Linux-ARM64-
Runtime in ein statisch auslieferbares Browser-Bundle. Beim Öffnen der Seite
startet die Anwendung in einem Debian-Gast. Das JavaFX-Fenster füllt den
Browserinhalt und folgt dessen Größe.

## Browser-Bundle bauen

Verwende eine Docker-Umgebung, die Linux-ARM64-Container ausführen kann. Führe
die Befehle im Hauptverzeichnis des Projekts aus. Der Builder verwendet JDK 25
und den Maven Wrapper.

```sh
docker build --platform linux/arm64 -t javafx-unkernel-builder \
  -f packaging/unkernel/Dockerfile packaging/unkernel
docker run --rm --platform linux/arm64 \
  --mount "type=bind,src=$PWD,dst=/workspace" \
  --mount type=volume,source=javafx-unkernel-maven,destination=/root/.m2 \
  --mount type=volume,source=javafx-unkernel-downloads,destination=/root/.cache/javafx-unkernel \
  javafx-unkernel-builder ./mvnw -B -ntp -Punkernel clean verify
```

Maven erzeugt während `package` das `jpackage`-App-Image unter `target/app/`.
Das Profil `unkernel` erzeugt während `verify` unter `target/unkernel/`
das EROFS-Gast-Image, die Startseite, Kernel, wland, Versions- und Paketlisten
sowie `SHA256SUMS`. Der Build benötigt Zugriff auf die Debian-Paketquellen
und auf die festgelegten Downloads für unkernel und wland.

## Bundle ausliefern und öffnen

Liefere den Inhalt von `target/unkernel/` per HTTP auf Loopback oder per HTTPS
aus. Der Server muss Byte-Range-Anfragen für `app.erofs` unterstützen und
WebAssembly als `application/wasm` ausliefern. Caddy kann das Bundle lokal
bereitstellen.

```sh
docker run --rm -p 127.0.0.1:8080:80 \
  --mount "type=bind,src=$PWD/target/unkernel,dst=/usr/share/caddy,readonly" \
  caddy:2-alpine
```

Öffne die [lokale Anwendung](http://127.0.0.1:8080/) in einem Browser mit
WebAssembly-JSPI-Unterstützung. Die Seite zeigt beim Start die aktuelle Phase
und die verstrichene Zeit. Wenn der Server die Downloadgröße meldet, zeigt
sie auch den Fortschritt des Kernel-Downloads. Nach dem Beenden der App oder
einem Startfehler bietet die Seite einen Neustart an.

Der Browser-Gast verwendet Prism-Softwarerendering und die erste
HotSpot-Kompilierungsstufe für einen schnelleren Start auf der emulierten CPU.
Die Startzeit hängt vom Gerät und von der Verbindung ab. Start, Bedienung und
Größenänderungen wurden mit Microsoft Edge geprüft. Der Desktop-Build steht in
[Anwendungsimage](ImageCreation.md).
