package com.visualice.thirdpour;

import android.app.Activity;
import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.ColorDrawable;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

/** Views built in code, so the app needs no resources and builds without Gradle. */
final class Ui {
  private Ui() {}

  static final int BROWN = 0xFF6F4E37;
  static final int DARK_BROWN = 0xFF4E3527;
  static final int GREY = 0xFF6B6B6B;
  static final int LINE = 0xFFE4E0DC;
  static final int RED = 0xFFC62828;
  static final int PAGE = 0xFFF7F5F2;

  /** The brand's action bar and status bar; `up` adds the back arrow. */
  static void style(Activity activity, String title, boolean up) {
    activity.setTitle(title);
    activity.getWindow().setStatusBarColor(DARK_BROWN);
    activity.getWindow().setBackgroundDrawable(new ColorDrawable(PAGE));
    if (activity.getActionBar() != null) {
      activity.getActionBar().setBackgroundDrawable(new ColorDrawable(BROWN));
      activity.getActionBar().setDisplayHomeAsUpEnabled(up);
    }
  }

  /** A padded column in a scroll view. */
  static LinearLayout column(Context context) {
    LinearLayout column = new LinearLayout(context);
    column.setOrientation(LinearLayout.VERTICAL);
    int pad = dp(context, 20);
    column.setPadding(pad, pad, pad, pad);
    return column;
  }

  static ScrollView scroll(View child) {
    ScrollView scroll = new ScrollView(child.getContext());
    scroll.addView(child);
    return scroll;
  }

  static TextView text(LinearLayout parent, String text, int sp, int color) {
    TextView view = new TextView(parent.getContext());
    view.setText(text);
    view.setTextSize(sp);
    view.setTextColor(color);
    parent.addView(view);
    return view;
  }

  static TextView label(LinearLayout parent, String text) {
    TextView view = text(parent, text, 13, GREY);
    view.setAllCaps(true);
    view.setPadding(0, dp(parent.getContext(), 16), 0, dp(parent.getContext(), 6));
    return view;
  }

  static TextView error(LinearLayout parent, String text) {
    TextView view = text(parent, text, 14, RED);
    view.setVisibility(View.GONE);
    return view;
  }

  static Button button(LinearLayout parent, String label, View.OnClickListener onClick) {
    Button button = new Button(parent.getContext());
    button.setText(label);
    button.setAllCaps(false);
    button.setTextColor(Color.WHITE);
    button.setBackgroundTintList(ColorStateList.valueOf(BROWN));
    button.setOnClickListener(onClick);
    LinearLayout.LayoutParams lp =
        new LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
    lp.topMargin = dp(parent.getContext(), 12);
    parent.addView(button, lp);
    return button;
  }

  /** A full-width tappable row: a title, and a smaller line under it when `sub` is set. */
  static LinearLayout row(LinearLayout parent, String title, String sub, View.OnClickListener onClick) {
    Context context = parent.getContext();
    LinearLayout row = new LinearLayout(context);
    row.setOrientation(LinearLayout.VERTICAL);
    int pad = dp(context, 14);
    row.setPadding(0, pad, 0, pad);
    TextView t = text(row, title, 17, Color.BLACK);
    if (sub != null) {
      t.setTypeface(Typeface.DEFAULT_BOLD);
      text(row, sub, 14, GREY).setPadding(0, dp(context, 2), 0, 0);
    }
    if (onClick != null) {
      TypedValue ripple = new TypedValue();
      context.getTheme().resolveAttribute(android.R.attr.selectableItemBackground, ripple, true);
      row.setBackgroundResource(ripple.resourceId);
      row.setClickable(true);
      row.setOnClickListener(onClick);
    }
    parent.addView(row);
    line(parent);
    return row;
  }

  /** A label on the left and its value on the right. */
  static void pair(LinearLayout parent, String label, String value) {
    Context context = parent.getContext();
    LinearLayout row = new LinearLayout(context);
    row.setOrientation(LinearLayout.HORIZONTAL);
    int pad = dp(context, 12);
    row.setPadding(0, pad, 0, pad);
    TextView l = text(row, label, 16, Color.BLACK);
    l.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1));
    text(row, value, 16, GREY).setGravity(Gravity.END);
    parent.addView(row);
    line(parent);
  }

  static void line(LinearLayout parent) {
    View line = new View(parent.getContext());
    line.setBackgroundColor(LINE);
    parent.addView(line, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 1));
  }

  static int dp(Context context, int value) {
    return Math.round(value * context.getResources().getDisplayMetrics().density);
  }
}
