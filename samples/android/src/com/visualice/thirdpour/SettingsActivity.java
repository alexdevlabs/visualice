package com.visualice.thirdpour;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.os.Bundle;
import android.view.MenuItem;
import android.widget.LinearLayout;
import android.widget.Switch;
import android.widget.TextView;

/** Two switches, About (reached only from here), and a sign-out button that asks first. */
public class SettingsActivity extends Activity {
  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    Ui.style(this, "Settings", true);
    LinearLayout page = Ui.column(this);
    page.addView(toggle("Notifications"));
    page.addView(toggle("Metric units"));
    Ui.label(page, "");
    Ui.row(page, "About", null, v -> startActivity(new Intent(this, AboutActivity.class)));
    Ui.label(page, "");
    LinearLayout signOut =
        Ui.row(
            page,
            "Sign out",
            null,
            v ->
                new AlertDialog.Builder(this)
                    .setTitle("Sign out?")
                    .setMessage("You'll need your password to sign back in.")
                    .setNegativeButton("Cancel", null)
                    .setPositiveButton("Sign out", (d, w) -> signOut())
                    .show());
    ((TextView) signOut.getChildAt(0)).setTextColor(Ui.RED);
    setContentView(Ui.scroll(page));
  }

  private Switch toggle(String label) {
    Switch toggle = new Switch(this);
    toggle.setText(label);
    toggle.setTextSize(17);
    toggle.setChecked(true);
    int[][] states = {{android.R.attr.state_checked}, {}};
    toggle.setThumbTintList(new ColorStateList(states, new int[] {Ui.BROWN, 0xFFF1F1F1}));
    toggle.setTrackTintList(new ColorStateList(states, new int[] {0x806F4E37, 0x42000000}));
    int pad = Ui.dp(this, 12);
    toggle.setPadding(0, pad, 0, pad);
    return toggle;
  }

  private void signOut() {
    MainActivity.setSignedIn(this, false);
    startActivity(
        new Intent(this, MainActivity.class)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP));
    finish();
  }

  @Override
  public boolean onOptionsItemSelected(MenuItem item) {
    if (item.getItemId() == android.R.id.home) {
      finish();
      return true;
    }
    return super.onOptionsItemSelected(item);
  }
}
