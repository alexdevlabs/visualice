package com.visualice.thirdpour;

import android.app.Activity;
import android.app.AlertDialog;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Menu;
import android.view.MenuItem;
import android.widget.LinearLayout;

/** One brew's recipe. Its overflow menu has Share, Duplicate and Delete, which asks first. */
public class BrewActivity extends Activity {
  private Brew brew;

  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    brew = Brew.find(getIntent().getIntExtra("id", 1));
    Ui.style(this, brew.bean, true);
    LinearLayout page = Ui.column(this);
    Ui.pair(page, "Origin", brew.origin);
    Ui.pair(page, "Method", brew.method);
    Ui.pair(page, "Dose", brew.dose);
    Ui.pair(page, "Water", brew.water);
    Ui.pair(page, "Time", brew.time);
    Ui.pair(page, "Rating", brew.stars());
    Ui.label(page, "Tasting notes");
    Ui.text(page, brew.notes, 16, Color.BLACK);
    setContentView(Ui.scroll(page));
  }

  @Override
  public boolean onCreateOptionsMenu(Menu menu) {
    menu.add(0, 1, 0, "Share");
    menu.add(0, 2, 1, "Duplicate");
    menu.add(0, 3, 2, "Delete");
    return true;
  }

  @Override
  public boolean onOptionsItemSelected(MenuItem item) {
    switch (item.getItemId()) {
      case android.R.id.home:
        finish();
        return true;
      case 3:
        new AlertDialog.Builder(this)
            .setTitle("Delete this brew?")
            .setMessage(brew.bean + " and its tasting notes will be gone for good.")
            .setNegativeButton("Cancel", null)
            .setPositiveButton("Delete", null)
            .show();
        return true;
      default:
        return true;
    }
  }
}
