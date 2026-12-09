package com.visualice.nativefixture;

import android.app.Activity;
import android.os.Bundle;
import android.widget.LinearLayout;

/** The launcher screen: links to the others, including About, which has no deep link. */
public class HomeActivity extends Activity {
  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    LinearLayout page = Ui.page(this);
    Ui.heading(page, "Welcome back");
    Ui.text(page, "A native app with no WebView: every screen is Android views.");
    Ui.button(page, "Settings", Ui.open(this, SettingsActivity.class));
    Ui.button(page, "Profile", Ui.open(this, ProfileActivity.class));
    Ui.button(page, "About", Ui.open(this, AboutActivity.class));
  }
}
