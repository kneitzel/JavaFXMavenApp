# Run JavaFX in the browser with unkernel

The optional Maven profile packages the JavaFX application and its Linux ARM64
runtime into a static browser bundle. Opening the page starts the application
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
