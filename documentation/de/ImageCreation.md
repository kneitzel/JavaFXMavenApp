# Anwendungsimage

Mit JDK 25 auf der Zielplattform `./mvnw clean package` ausführen. Der Build stellt das Anwendungs-JAR und die Laufzeitabhängigkeiten zusammen und ruft jpackage mit dem Typ app-image auf. Die eigenständig startbare Anwendung liegt unter `target/app/`. Zum Starten den nativen Launcher ausführen oder auf macOS das App-Bundle öffnen. Ein erneuter Paketlauf ersetzt das erzeugte Image.

[Browser-Bundle mit unkernel](BrowserBundle.md)
