# JavaFX im Browser mit unkernel starten

> Archivierter Versuch. Führe die folgenden Befehle im [damaligen Checkout](https://github.com/kneitzel/JavaFXMavenApp/tree/932f93c60d53dcfeaf3533c4f4d259dab08e1fa2) aus. Für die aktuelle Vorlage gilt die [Anleitung zum Desktop-App-Image](ImageCreation.md).

Im Versuch verpackte ein Maven-Profil die JavaFX-Anwendung und ihre
Linux-ARM64-Laufzeit in ein statisch auslieferbares Browser-Bundle. Beim Öffnen der Seite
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

## JDK-25-Startcaches vergleichen

Verwende für die experimentellen Varianten das Docker-Ziel `aot-builder`.
Führe den Maven-Befehl von oben mit dem Image `javafx-unkernel-aot-builder` und
zusätzlich mit `-Dunkernel.aot=true` aus.

```sh
docker build --platform linux/arm64 --target aot-builder -t javafx-unkernel-aot-builder \
  -f packaging/unkernel/Dockerfile packaging/unkernel
```

Der Build trainiert die gepackte JavaFX-App unter Xvfb. Er erzeugt die
Vergleichsvariante unter `target/unkernel/`, die Variante mit JDK-Klassenarchiv
unter `cds/` und den trainierten App-Cache unter `aot/`. Liefere das
Stammverzeichnis wie oben aus und öffne die passende URL. Die Cache-Varianten
verlangen, dass HotSpot ihre Archive lädt. Bei einem inkompatiblen Archiv
zeigt die Seite einen Startfehler. Erzeuge die Archive nach Änderungen am
App-Image oder JDK neu.

## Kleineres Gast-Image für das JavaFX-Beispiel bauen

Ergänze den AOT-Baubefehl um `-Dunkernel.slim=true`. Die kleinere Variante
liegt unter `target/unkernel/slim/`. Liefere das Bundle aus und öffne
`/slim/`.

Die Variante ist auf JavaFX-Controls und FXML des Beispiels zugeschnitten.
WebView, JavaFX Media sowie ungenutzte JDK-Module und Debian-Werkzeuge
entfallen. GTK, Xwayland und die DejaVu-Schriften bleiben enthalten. Der
Build trainiert den AOT-Cache für das reduzierte App-Image neu und packt
den Gast mit größeren EROFS-Kompressionsclustern. Verwende den vollständigen
Gast für Anwendungen, die die ausgelassenen APIs oder Werkzeuge brauchen.

## Browser-Bundle mit Native Image bauen

Das Maven-Profil `unkernel-native` nutzt das Linux-ARM64-Containerziel
`native-builder`. Darin liegen GraalVM Community Edition 25.6.5.1 und die
GTK-Entwicklungsbibliotheken. Der Compiler lief im Versuch mit zwei
Threads und erreichte 2,45 GiB RSS.

```sh
docker build --platform linux/arm64 --target native-builder -t javafx-unkernel-native-builder \
  -f packaging/unkernel/Dockerfile packaging/unkernel
docker run --rm --platform linux/arm64 \
  --mount "type=bind,src=$PWD,dst=/workspace" \
  --mount type=volume,source=javafx-unkernel-maven,destination=/root/.m2 \
  --mount type=volume,source=javafx-unkernel-downloads,destination=/root/.cache/javafx-unkernel \
  javafx-unkernel-native-builder ./mvnw -B -ntp -Punkernel-native clean verify
```

Nach dem Ausliefern von `target/unkernel/` startet `/native/` das native
Linux-ARM64-Programm über dieselbe Xwayland-Grafikkette. Maven erzeugt
auch das Desktop-Image unter `target/app/` und das JVM-Browser-Bundle
unter `/`. Der native Gast verwendet JavaFX 27.0.1 mit den passenden
StaticFX-Bibliotheken für die JavaFX-Controls und FXML des Beispiels.
Bei neuen Ansichten oder geänderten reflektiven Zugriffen müssen die
[Reachability-Metadaten](../../packaging/unkernel/native/reachability-metadata.json)
zum Code passen. [Versionszuordnung bei StaticFX](https://github.com/HebiRobotics/staticfx#versions)

### Kaltstartmessung

Der Prototyp verwendete dasselbe App-JAR in beiden Gästen. Die
JDK-28-Referenz nutzte JavaFX 27.0.1.1 und einen trainierten AOT-Cache mit
Maschinencode. Gemessen wurde von der Navigation samt Download bis zum
ersten bestätigten Klick auf einem Apple M1 mit frischen Edge-Profilen.
Je Variante gab es drei Loopback-Läufe und zwei Läufe mit 100 Mbit/s
und 20 ms zusätzlicher Latenz pro Anfrage.

| Messgröße | JDK 28 AOT | GraalVM Native Image |
| --- | ---: | ---: |
| EROFS-Gast-Image | 166,44 MiB | 134,09 MiB |
| Median des Kaltstarts im Loopback | 11,34 s | 5,34 s |
| HTTP-Nutzdaten bis zum ersten Klick im Loopback | 137.100.848 B | 124.153.163 B |
| Median des Kaltstarts bei 100 Mbit/s | 23,23 s | 16,39 s |
| Mediane HTTP-Nutzdaten bis zum ersten Klick bei 100 Mbit/s | 137.100.848 B | 123.759.947 B |

Zähler, Texteingabe und Resize funktionierten in allen Messläufen.
Native Image verkleinerte das Gast-Image um 19,4 %. Der bestätigte Klick
war im Median 6,00 s früher im Loopback und 6,84 s früher bei 100 Mbit/s.
