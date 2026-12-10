package de.kneitzel;

import javafx.event.ActionEvent;
import javafx.fxml.FXML;
import javafx.fxml.Initializable;
import javafx.scene.control.TextField;
import lombok.Getter;

import java.net.URL;
import java.util.ResourceBundle;

/** Handles clicks in the example window and displays the count since loading the view. */
public class MainWindow implements Initializable {
    /** Creates the counter controller before the FXML loader injects its controls. */
    public MainWindow() {}


    /**
     * Number of button activations since this controller was created.
     *
     * @return the current click count
     */
    @Getter
    private int counter = 0;

    /** Output field supplied by the FXML loader. */
    @FXML
    private TextField textField;

    /** {@inheritDoc} Initializes the counter display after field injection. */
    @Override
    public void initialize(URL location, ResourceBundle resources) {
        displayCounter();
    }

    /** Updates the text field after initialization or a button activation. */
    private void displayCounter() {
        textField.setText("Click counter: " + getCounter());
    }

    /**
     * Increments the counter and refreshes its display.
     * @param actionEvent activation delivered by the FXML button
     */
    @FXML
    private void onButtonClick(ActionEvent actionEvent) {
        counter++;
        displayCounter();
    }
}
