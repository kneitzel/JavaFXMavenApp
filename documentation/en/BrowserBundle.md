# Run JavaFX in the browser with unkernel

> Archived experiment. Reproduce the build from the [experimental checkout](https://github.com/kneitzel/JavaFXMavenApp/tree/932f93c60d53dcfeaf3533c4f4d259dab08e1fa2). For the current template, see [desktop application packaging](ImageCreation.md).

The experiment used a Maven profile to package the JavaFX application and
its Linux ARM64 runtime into a static browser bundle. Opening the page starts the application
in a Debian guest. The app fills the viewport, and its JavaFX stage follows
changes to the browser size.

## Build the browser bundle

Use a Docker environment that can run Linux ARM64 containers. Run the commands
from the repository root. The builder uses JDK 25 and the Maven wrapper.

```sh
docker build --platform linux/arm64 -t javafx-unkernel-builder \
  -f packaging/unkernel/Dockerfile packaging/unkernel
docker run --rm --platform linux/arm64 \
  --mount "type=bind,src=$PWD,dst=/workspace" \
  --mount type=volume,source=javafx-unkernel-maven,destination=/root/.m2 \
  --mount type=volume,source=javafx-unkernel-downloads,destination=/root/.cache/javafx-unkernel \
  javafx-unkernel-builder ./mvnw -B -ntp -Punkernel clean verify
```

Maven creates the `jpackage` app image in `target/app/` during `package`.
The `unkernel` profile runs during `verify` and creates `target/unkernel/`
with the EROFS guest image, browser launcher, kernel, wland, version and package
lists, and `SHA256SUMS`. Building the bundle requires access to the Debian
repositories and the pinned unkernel and wland downloads.

## Serve and open the bundle

Serve the contents of `target/unkernel/` over HTTP on loopback or HTTPS. The
server must support byte-range requests for `app.erofs` and serve WebAssembly
as `application/wasm`. Caddy can serve the bundle locally.

```sh
docker run --rm -p 127.0.0.1:8080:80 \
  --mount "type=bind,src=$PWD/target/unkernel,dst=/usr/share/caddy,readonly" \
  caddy:2-alpine
```

Open [the local app](http://127.0.0.1:8080/) in a browser with WebAssembly
JSPI support. The launcher shows the startup phase, elapsed time, and kernel
download progress when the server reports a size. It offers a restart button
after the app closes or startup fails.

The browser guest uses Prism software rendering and HotSpot's first compilation
tier to shorten startup on the emulated CPU. Start time depends on the device
and connection. Microsoft Edge was used to verify launch, input, and resizing.
For the desktop build, see [Application image](ImageCreation.md).

## Compare JDK 25 startup caches

Build the experimental variants with the `aot-builder` Docker target. Use the
same Maven command as above with the `javafx-unkernel-aot-builder` image and
add `-Dunkernel.aot=true`.

```sh
docker build --platform linux/arm64 --target aot-builder -t javafx-unkernel-aot-builder \
  -f packaging/unkernel/Dockerfile packaging/unkernel
```

The build trains the packaged JavaFX app under Xvfb. It produces a matching
control at `target/unkernel/`, a JDK class archive variant under `cds/`, and
the trained application cache under `aot/`. Serve the root directory as usual
and open the corresponding URL. The cached variants require HotSpot to load
their archives, so an incompatible artifact causes a visible startup error.
Rebuild the archives when the packaged app or JDK changes.

## Build the smaller JavaFX sample guest

Add `-Dunkernel.slim=true` to the AOT build command. The smaller variant is
under `target/unkernel/slim/`. Serve the bundle and open `/slim/` to run it.

This variant targets the example's JavaFX controls and FXML. It omits
WebView, JavaFX Media, and unused JDK modules and Debian utilities. It
keeps the GTK/Xwayland display stack and DejaVu fonts, retrains the AOT
cache for the smaller app image, and packs the guest with larger EROFS
compression clusters. Use the full guest for applications that need the
omitted APIs or tools.

## Build the Native Image browser bundle

Use the `unkernel-native` profile in the Linux ARM64 `native-builder`
container. The builder includes GraalVM Community Edition 25.6.5.1 and
the GTK build libraries. The compiler used two threads and peaked at
2.45 GiB RSS in the prototype build.

```sh
docker build --platform linux/arm64 --target native-builder -t javafx-unkernel-native-builder \
  -f packaging/unkernel/Dockerfile packaging/unkernel
docker run --rm --platform linux/arm64 \
  --mount "type=bind,src=$PWD,dst=/workspace" \
  --mount type=volume,source=javafx-unkernel-maven,destination=/root/.m2 \
  --mount type=volume,source=javafx-unkernel-downloads,destination=/root/.cache/javafx-unkernel \
  javafx-unkernel-native-builder ./mvnw -B -ntp -Punkernel-native clean verify
```

Serve `target/unkernel/` and open `/native/`. Maven also builds the desktop
image under `target/app/` and the JVM browser bundle at `/`. The `/native/`
guest runs a Linux ARM64 executable through the same Xwayland browser stack.
It uses JavaFX 27.0.1 with the matching StaticFX libraries and supports the
sample's controls and FXML. When adding views or changing reflective calls,
update the [reachability metadata](../../packaging/unkernel/native/reachability-metadata.json)
and test the resulting native bundle. [StaticFX version matching](https://github.com/HebiRobotics/staticfx#versions)

### Cold-start benchmark

The prototype used the same application JAR in both guests. The JDK 28
reference used JavaFX 27.0.1.1 and a trained AOT machine-code archive.
Times include download and end at the first confirmed click. The test
used fresh Edge profiles on an Apple M1, with three runs per variant on
loopback and two at 100 Mbit/s with 20 ms of added latency per request.

| Metric | JDK 28 AOT | GraalVM Native Image |
| --- | ---: | ---: |
| EROFS guest image | 166.44 MiB | 134.09 MiB |
| Median cold start on loopback | 11.34 s | 5.34 s |
| HTTP bytes through first click on loopback | 137,100,848 | 124,153,163 |
| Median cold start at 100 Mbit/s | 23.23 s | 16.39 s |
| Median HTTP bytes through first click at 100 Mbit/s | 137,100,848 | 123,759,947 |

The counter, text entry, and stage resizing passed in every timed run.
Native Image reduced the guest size by 19.4% and the median time to the
first click by 6.00 s on loopback and 6.84 s on the throttled connection.
