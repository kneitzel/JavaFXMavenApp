# Quick Start

Install JDK 25, set `JAVA_HOME` to that JDK, and check it with `./mvnw -v`. The wrapper supplies Maven; a separate Maven installation must be at least 3.9.11. Maven downloads JavaFX 27.0.1.1 and its platform libraries.

- Simply download a zip file of this project and unzip it somewhere on your computer
- open the pom.xml and change the settings at the start of the document to fit with your project

**Important** The shown commands use a syntax that is used by unix and macos. If you
are using Windows then please replace the ./mvnw with mvnw only.

**Important** All commands shown should be issued in the root directory of the project (the directory where you find the pom.xml)

## How to use this project

### Start the application from commandline
```./mvnw javafx:run```

### Clean up

To clean up the project, call
```./mvnw clean```

### Build the application and image

`./mvnw clean package`

[App-Image](ImageCreation.md) · [Browser bundle with unkernel](BrowserBundle.md)

### complete build including documentation
To build the complete project from scratch and build all parts possible, you could use the following command:
```./mvnw clean install site```

- **clean** cleans everything of previous builds.
- **install** build the project (compile, build jar file, ...)
- **site** creates the html documentation of the project

## Static code analysis results

The static code analysis is done during the build of the application. The results can be found in
- ./target/pmd.xml
- ./target/spotbugsXml.xml
