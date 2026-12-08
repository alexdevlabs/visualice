package com.visualice.nativefixture;

import android.app.Activity;
import android.os.Bundle;
import android.widget.LinearLayout;

/** About: no deep link, so a crawl reaches it by tapping About on Home. */
public class AboutActivity extends Activity {
  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    LinearLayout page = Ui.page(this);
    Ui.heading(page, "About");
    Ui.text(page, "Native fixture 1.0");
    Ui.text(page, "Built for the visualice-native skill's tests.");
  }
}
