# Application image

Run `./mvnw clean package` with JDK 25 on the target platform. The build stages the application JAR and runtime dependencies and invokes jpackage with the app-image type. The self-contained application is in `target/app/`. Start its native launcher, or open the app bundle on macOS. Subsequent package builds replace the generated image.

[Browser bundle with unkernel](BrowserBundle.md)
