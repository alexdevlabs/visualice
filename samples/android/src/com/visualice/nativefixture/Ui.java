package com.visualice.nativefixture;

import android.app.Activity;
import android.content.Intent;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

/** Views built in code, so the app needs no resources and builds without Gradle. */
final class Ui {
  private Ui() {}

  static LinearLayout page(Activity activity) {
    LinearLayout column = new LinearLayout(activity);
    column.setOrientation(LinearLayout.VERTICAL);
    int pad = dp(activity, 20);
    column.setPadding(pad, pad, pad, pad);
    ScrollView scroll = new ScrollView(activity);
    scroll.addView(column);
    activity.setContentView(scroll);
    return column;
  }

  static TextView heading(LinearLayout column, String text) {
    TextView view = new TextView(column.getContext());
    view.setText(text);
    view.setTextSize(28);
    view.setPadding(0, 0, 0, dp(column.getContext(), 12));
    column.addView(view);
    return view;
  }

  static TextView text(LinearLayout column, String text) {
    TextView view = new TextView(column.getContext());
    view.setText(text);
    view.setTextSize(16);
    view.setPadding(0, dp(column.getContext(), 6), 0, dp(column.getContext(), 6));
    column.addView(view);
    return view;
  }

  static Button button(LinearLayout column, String label, View.OnClickListener onClick) {
    Button button = new Button(column.getContext());
    button.setText(label);
    button.setOnClickListener(onClick);
    column.addView(button);
    return button;
  }

  static View.OnClickListener open(final Activity from, final Class<?> to) {
    return new View.OnClickListener() {
      @Override
      public void onClick(View v) {
        from.startActivity(new Intent(from, to));
      }
    };
  }

  static int dp(android.content.Context context, int value) {
    return Math.round(value * context.getResources().getDisplayMetrics().density);
  }
}
