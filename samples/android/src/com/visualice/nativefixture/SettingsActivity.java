package com.visualice.nativefixture;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.Switch;

/** Settings: a switch, and a sign-out button that asks first. */
public class SettingsActivity extends Activity {
  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    LinearLayout page = Ui.page(this);
    Ui.heading(page, "Settings");
    Switch notifications = new Switch(this);
    notifications.setText("Notifications");
    notifications.setChecked(true);
    page.addView(notifications);
    Switch dark = new Switch(this);
    dark.setText("Dark theme");
    page.addView(dark);
    Ui.button(
        page,
        "Sign out",
        new View.OnClickListener() {
          @Override
          public void onClick(View v) {
            new AlertDialog.Builder(SettingsActivity.this)
                .setTitle("Sign out?")
                .setMessage("You'll need your password to sign back in.")
                .setNegativeButton("Cancel", null)
                .setPositiveButton("Sign out", null)
                .show();
          }
        });
  }
}
