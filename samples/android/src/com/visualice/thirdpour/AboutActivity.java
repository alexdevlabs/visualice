package com.visualice.thirdpour;

import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.view.MenuItem;
import android.widget.LinearLayout;
import android.widget.TextView;

/** Not exported and no link: reached only by tapping About in Settings. */
public class AboutActivity extends Activity {
  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    Ui.style(this, "About", true);
    LinearLayout page = Ui.column(this);
    page.setGravity(Gravity.CENTER);
    Ui.text(page, "☕", 64, Color.BLACK).setGravity(Gravity.CENTER);
    TextView name = Ui.text(page, "Third Pour 1.0", 22, Color.BLACK);
    name.setPadding(0, Ui.dp(this, 12), 0, 0);
    name.setGravity(Gravity.CENTER);
    Ui.text(page, "A sample app for visualice-native", 15, Ui.GREY).setGravity(Gravity.CENTER);
    setContentView(page);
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
