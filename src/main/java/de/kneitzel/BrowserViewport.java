package de.kneitzel;

import javafx.application.Platform;
import javafx.stage.Stage;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.Objects;

/**
 * The browser viewport in logical pixels, supplied once at launch and then over the resize pipe.
 *
 * @param width the viewport width
 * @param height the viewport height
 */
record BrowserViewport(int width, int height) {

    /** Name of the JavaFX launcher argument that selects browser window mode. */
    static final String ARGUMENT = "browser-viewport";

    /**
     * Parses a viewport sent by the launcher.
     *
     * @param value viewport dimensions in width-by-height form, such as {@code 1280x800}
     * @return the dimensions, or {@code null} if the value is invalid
     */
    static BrowserViewport parse(String value) {
        String[] parts = value.split("x", -1);
        if (parts.length != 2) {
            return null;
        }
        try {
            int width = Integer.parseInt(parts[0]);
            int height = Integer.parseInt(parts[1]);
            return width > 0 && height > 0 ? new BrowserViewport(width, height) : null;
        } catch (NumberFormatException ignored) {
            return null;
        }
    }

    /**
     * Sizes the stage on the JavaFX application thread.
     *
     * @param stage the main application window
     */
    void applyTo(Stage stage) {
        stage.setWidth(width);
        stage.setHeight(height);
    }

    /**
     * Reads viewport changes in the background and sends each valid size to the JavaFX thread.
     *
     * @param stage the main application window
     */
    static void followBrowser(Stage stage) {
        Thread.ofVirtual().name("browser-viewport").start(() -> {
            try (BufferedReader input = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8))) {
                input.lines()
                        .map(BrowserViewport::parse)
                        .filter(Objects::nonNull)
                        .forEach(size -> Platform.runLater(() -> size.applyTo(stage)));
            } catch (IOException | java.io.UncheckedIOException exception) {
                System.getLogger(BrowserViewport.class.getName())
                        .log(System.Logger.Level.WARNING, "Browser viewport input closed", exception);
            }
        });
    }
}
