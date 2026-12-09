package com.visualice.nativefixture;

import android.app.Activity;
import android.os.Bundle;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

/** Profile: a name field whose Save shows an inline error when it is empty. */
public class ProfileActivity extends Activity {
  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    LinearLayout page = Ui.page(this);
    Ui.heading(page, "Profile");
    Ui.text(page, "Ada Lovelace · ada@example.com");
    final EditText name = new EditText(this);
    name.setHint("Display name");
    name.setContentDescription("Display name");
    page.addView(name);
    final TextView saved = Ui.text(page, "");
    Ui.button(
        page,
        "Save",
        new View.OnClickListener() {
          @Override
          public void onClick(View v) {
            if (name.getText().toString().trim().isEmpty()) {
              name.requestFocus();
              name.setError("Name can't be empty");
              saved.setText("");
            } else {
              saved.setText("Saved");
            }
          }
        });
  }
}
