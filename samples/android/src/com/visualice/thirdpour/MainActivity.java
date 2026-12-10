package com.visualice.thirdpour;

import android.app.Activity;
import android.app.Dialog;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.Menu;
import android.view.MenuItem;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.view.inputmethod.InputMethodManager;
import android.widget.ArrayAdapter;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageButton;
import android.widget.LinearLayout;
import android.widget.PopupMenu;
import android.widget.Spinner;
import android.widget.TextView;
import java.util.Arrays;
import java.util.List;

/**
 * Sign in, then three tabs: Brews, Saved and Profile. Opens links once signed in:
 * thirdpour://brews, thirdpour://brews/<id>, thirdpour://saved, thirdpour://profile and
 * thirdpour://settings. Signed out, a link leaves Sign in where it is.
 */
public class MainActivity extends Activity {
  static final String PREFS = "thirdpour";
  private static final String[] SORTS = {"Newest", "Rating", "Name"};

  private String tab = "brews";
  private String sort = "Newest";
  private boolean shownSignedIn;
  private FrameLayout content;
  private LinearLayout tabBar;

  static boolean signedIn(Context context) {
    return context.getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean("signedIn", false);
  }

  static void setSignedIn(Context context, boolean value) {
    SharedPreferences.Editor prefs = context.getSharedPreferences(PREFS, MODE_PRIVATE).edit();
    prefs.putBoolean("signedIn", value).commit();
  }

  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    render();
    open(getIntent());
  }

  @Override
  protected void onNewIntent(Intent intent) {
    super.onNewIntent(intent);
    setIntent(intent);
    if (signedIn(this) != shownSignedIn) render();
    open(intent);
  }

  @Override
  protected void onResume() {
    super.onResume();
    if (signedIn(this) != shownSignedIn) render();
  }

  private void open(Intent intent) {
    Uri uri = intent.getData();
    if (uri == null || !signedIn(this)) return;
    List<String> path = uri.getPathSegments();
    String host = uri.getHost() == null ? "" : uri.getHost();
    switch (host) {
      case "brews":
        show("brews");
        if (!path.isEmpty()) {
          int id = 1;
          try {
            id = Integer.parseInt(path.get(0));
          } catch (NumberFormatException ignored) {
            // Not a number: the first brew.
          }
          startActivity(new Intent(this, BrewActivity.class).putExtra("id", id));
        }
        break;
      case "saved":
        show("saved");
        break;
      case "profile":
        show("profile");
        break;
      case "settings":
        show("profile");
        startActivity(new Intent(this, SettingsActivity.class));
        break;
      default:
        break;
    }
  }

  private void render() {
    shownSignedIn = signedIn(this);
    if (!shownSignedIn) {
      Ui.style(this, "Sign in", false);
      setContentView(Ui.scroll(signIn()));
      invalidateOptionsMenu();
      return;
    }
    LinearLayout root = new LinearLayout(this);
    root.setOrientation(LinearLayout.VERTICAL);
    content = new FrameLayout(this);
    root.addView(content, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1));
    View line = new View(this);
    line.setBackgroundColor(Ui.LINE);
    root.addView(line, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 1));
    tabBar = new LinearLayout(this);
    tabBar.setBackgroundColor(Color.WHITE);
    for (String name : new String[] {"Brews", "Saved", "Profile"}) {
      TextView item = new TextView(this);
      item.setText(name);
      item.setTag(name.toLowerCase());
      item.setGravity(Gravity.CENTER);
      item.setTextSize(15);
      item.setOnClickListener(v -> show((String) v.getTag()));
      tabBar.addView(item, new LinearLayout.LayoutParams(0, Ui.dp(this, 56), 1));
    }
    root.addView(tabBar);
    setContentView(root);
    show(tab);
  }

  private void show(String name) {
    if (content == null) return;
    tab = name;
    for (int i = 0; i < tabBar.getChildCount(); i++) {
      TextView item = (TextView) tabBar.getChildAt(i);
      boolean on = name.equals(item.getTag());
      item.setTextColor(on ? Ui.BROWN : Ui.GREY);
      item.setTypeface(on ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
    }
    content.removeAllViews();
    View page;
    switch (name) {
      case "saved":
        Ui.style(this, "Saved", false);
        page = saved();
        break;
      case "profile":
        Ui.style(this, "Profile", false);
        page = Ui.scroll(profile());
        break;
      default:
        Ui.style(this, "Brews", false);
        page = Ui.scroll(brews());
        break;
    }
    content.addView(page);
    invalidateOptionsMenu();
  }

  // ---- Sign in ---------------------------------------------------------------------

  private LinearLayout signIn() {
    LinearLayout page = Ui.column(this);
    Ui.text(page, "Welcome back. Your brews are waiting.", 16, Ui.GREY);
    final EditText email = field(page, "Email", InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS);
    final TextView noEmail = Ui.error(page, "Enter your email");
    final EditText password = field(page, "Password", InputType.TYPE_TEXT_VARIATION_PASSWORD);
    final TextView noPassword = Ui.error(page, "Enter your password");
    Ui.button(
        page,
        "Sign in",
        v -> {
          boolean e = email.getText().toString().trim().isEmpty();
          boolean p = password.getText().toString().isEmpty();
          noEmail.setVisibility(e ? View.VISIBLE : View.GONE);
          noPassword.setVisibility(p ? View.VISIBLE : View.GONE);
          if (e || p) return;
          InputMethodManager ime = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
          ime.hideSoftInputFromWindow(v.getWindowToken(), 0);
          setSignedIn(this, true);
          render();
        });
    return page;
  }

  private EditText field(LinearLayout parent, String hint, int variation) {
    EditText field = new EditText(this);
    field.setHint(hint);
    field.setSingleLine(true);
    field.setInputType(InputType.TYPE_CLASS_TEXT | variation);
    field.setTypeface(Typeface.DEFAULT); // a password field defaults to monospace
    LinearLayout.LayoutParams lp =
        new LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
    lp.topMargin = Ui.dp(this, 12);
    parent.addView(field, lp);
    return field;
  }

  // ---- Brews -----------------------------------------------------------------------

  private LinearLayout brews() {
    LinearLayout page = Ui.column(this);
    Brew[] list = Arrays.copyOf(Brew.ALL, Brew.ALL.length);
    if (sort.equals("Rating")) Arrays.sort(list, (a, b) -> b.rating - a.rating);
    if (sort.equals("Name")) Arrays.sort(list, (a, b) -> a.bean.compareTo(b.bean));
    for (final Brew brew : list) {
      Ui.row(
          page,
          brew.bean,
          brew.origin + " · " + brew.method + " · " + brew.stars(),
          v -> startActivity(new Intent(this, BrewActivity.class).putExtra("id", brew.id)));
    }
    return page;
  }

  @Override
  public boolean onCreateOptionsMenu(Menu menu) {
    if (!signedIn(this) || !tab.equals("brews")) return false;
    // Sort is a button that opens a popup menu of the orders.
    ImageButton sortButton = new ImageButton(this, null, android.R.attr.actionButtonStyle);
    sortButton.setImageResource(android.R.drawable.ic_menu_sort_by_size);
    sortButton.setContentDescription("Sort");
    sortButton.setOnClickListener(this::sortMenu);
    menu.add(0, 1, 0, "Sort").setActionView(sortButton).setShowAsAction(MenuItem.SHOW_AS_ACTION_ALWAYS);
    menu.add(0, 2, 1, "New brew")
        .setIcon(android.R.drawable.ic_menu_add)
        .setShowAsAction(MenuItem.SHOW_AS_ACTION_ALWAYS);
    return true;
  }

  @Override
  public boolean onOptionsItemSelected(MenuItem item) {
    int id = item.getItemId();
    if (id == 2) {
      newBrew();
      return true;
    }
    return super.onOptionsItemSelected(item);
  }

  private void sortMenu(View anchor) {
    PopupMenu popup = new PopupMenu(this, anchor);
    for (int i = 0; i < SORTS.length; i++) {
      popup.getMenu().add(1, i, i, SORTS[i]).setChecked(SORTS[i].equals(sort));
    }
    popup.getMenu().setGroupCheckable(1, true, true);
    popup.setOnMenuItemClickListener(
        item -> {
          sort = SORTS[item.getItemId()];
          show("brews");
          return true;
        });
    popup.show();
  }

  /** A bottom sheet, built from a plain dialog. */
  private void newBrew() {
    final Dialog sheet = new Dialog(this);
    sheet.requestWindowFeature(Window.FEATURE_NO_TITLE);
    LinearLayout page = Ui.column(this);
    TextView title = Ui.text(page, "New brew", 20, Color.BLACK);
    title.setTypeface(Typeface.DEFAULT_BOLD);
    field(page, "Bean", 0);
    Ui.label(page, "Method");
    Spinner method = new Spinner(this);
    method.setAdapter(
        new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, Brew.METHODS));
    page.addView(method);
    Ui.label(page, "Dose");
    Ui.text(page, "15 g", 16, Color.BLACK);
    LinearLayout buttons = new LinearLayout(this);
    buttons.setGravity(Gravity.END);
    Ui.button(buttons, "Cancel", v -> sheet.dismiss()).setBackgroundTintList(
        android.content.res.ColorStateList.valueOf(Ui.GREY));
    Ui.button(buttons, "Save", v -> sheet.dismiss());
    ((LinearLayout.LayoutParams) buttons.getChildAt(1).getLayoutParams()).leftMargin = Ui.dp(this, 12);
    page.addView(buttons);
    sheet.setContentView(page);

    Window window = sheet.getWindow();
    GradientDrawable background = new GradientDrawable();
    background.setColor(Color.WHITE);
    float r = Ui.dp(this, 20);
    background.setCornerRadii(new float[] {r, r, r, r, 0, 0, 0, 0});
    window.setBackgroundDrawable(background);
    window.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
    window.setGravity(Gravity.BOTTOM);
    window.setWindowAnimations(android.R.style.Animation_InputMethod);
    window.addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND);
    sheet.show();
  }

  // ---- Saved -----------------------------------------------------------------------

  private View saved() {
    LinearLayout page = Ui.column(this);
    page.setGravity(Gravity.CENTER);
    Ui.text(page, "🔖", 48, Color.BLACK).setGravity(Gravity.CENTER);
    TextView title = Ui.text(page, "Nothing saved yet", 22, Color.BLACK);
    title.setTypeface(Typeface.DEFAULT_BOLD);
    title.setPadding(0, Ui.dp(this, 12), 0, Ui.dp(this, 4));
    title.setGravity(Gravity.CENTER);
    Ui.text(page, "Save a brew to keep its recipe here.", 15, Ui.GREY).setGravity(Gravity.CENTER);
    Ui.button(page, "Browse brews", v -> show("brews"));
    return page;
  }

  // ---- Profile ---------------------------------------------------------------------

  private LinearLayout profile() {
    LinearLayout page = Ui.column(this);
    TextView name = Ui.text(page, "Mara Okafor", 20, Color.BLACK);
    name.setTypeface(Typeface.DEFAULT_BOLD);
    Ui.text(page, "mara@example.com", 15, Ui.BROWN);
    Ui.label(page, "Display name");
    final EditText display = new EditText(this);
    display.setHint("Display name");
    display.setSingleLine(true);
    page.addView(display);
    final TextView saved = Ui.text(page, "", 14, Ui.GREY);
    Ui.button(
        page,
        "Save",
        v -> {
          if (display.getText().toString().trim().isEmpty()) {
            display.requestFocus();
            display.setError("Name can't be empty");
            saved.setText("");
          } else {
            saved.setText("Saved");
          }
        });
    Ui.label(page, "");
    Ui.row(page, "Settings", null, v -> startActivity(new Intent(this, SettingsActivity.class)));
    return page;
  }
}
