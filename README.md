# JavaFX Maven Project

Example Maven Project for a JavaFX Application.

This projects includes multiple plugins:
- Build of an App-Image using JPackage during the Maven package phase
- Build of an fat jar (Profile: fatjar)
- Use of Maven Wrapper
- Static code analysis with PMD and Spotbugs
- Check of dependency updates during build
- JavaFX plugin to start application

Verified on macOS (Apple Silicon) with OpenJDK 25.0.5.1 and the Maven wrapper.

## Lombok example

[MainWindow](src/main/java/de/kneitzel/MainWindow.java) uses `@Getter` to
generate `getCounter()`, which the controller calls when refreshing the
display. The FXML button handler updates the counter explicitly. Maven runs
Lombok during compilation and includes the generated accessor in the Javadoc.

## Requirements

Install JDK 25 and point `JAVA_HOME` at it. Run `./mvnw -v` to confirm Maven is using JDK 25. The wrapper supplies Maven; if you use your own installation, use Maven 3.9.11 or later.

Maven downloads JavaFX 27.0.1.1 and its platform libraries. [JavaFX 27 requires JDK 25 or later](https://openjfx.io/highlights/27/). Start the application with `./mvnw javafx:run`.

**[Documentation in English](documentation/en/_Index.md)**

**[Dokumentation in Deutsch](documentation/de/_Index.md)**

**Important: ChatGPT was utilized to generate the documentation based on 
predefined content specifications, as it represents the fastest way to produce 
comprehensive documentation.**

## Archived browser experiment

Desktop builds use the JVM and the `jpackage` app image. The unkernel and
GraalVM Native Image experiment is archived at the `native-image-test` tag.
See the historical [English guide](documentation/en/BrowserBundle.md)
and [German guide](documentation/de/BrowserBundle.md).

## License

This project is licensed under the [MIT License](LICENSE.md). Earlier versions were published under the Unlicense.
