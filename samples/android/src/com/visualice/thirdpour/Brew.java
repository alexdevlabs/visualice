package com.visualice.thirdpour;

/** One brew in the journal. The list is fixed: the sample has no storage. */
final class Brew {
  final int id;
  final String bean, origin, method, dose, water, time, notes;
  final int rating;

  private Brew(
      int id,
      String bean,
      String origin,
      String method,
      String dose,
      String water,
      String time,
      int rating,
      String notes) {
    this.id = id;
    this.bean = bean;
    this.origin = origin;
    this.method = method;
    this.dose = dose;
    this.water = water;
    this.time = time;
    this.rating = rating;
    this.notes = notes;
  }

  static final Brew[] ALL = {
    new Brew(1, "Guji Natural", "Ethiopia", "V60", "15 g", "250 g at 94 °C", "3:10", 5,
        "Blueberry and jasmine up front, a syrupy finish. Grind one step finer next time."),
    new Brew(2, "La Esperanza", "Colombia", "AeroPress", "17 g", "220 g at 90 °C", "2:00", 4,
        "Red apple and caramel, very clean."),
    new Brew(3, "Kiambu AA", "Kenya", "Chemex", "30 g", "500 g at 96 °C", "4:30", 4,
        "Blackcurrant and grapefruit, bright."),
    new Brew(4, "Cerrado", "Brazil", "Espresso", "18 g", "36 g out", "0:28", 3,
        "Chocolate and hazelnut, a touch bitter."),
    new Brew(5, "Huila Washed", "Colombia", "French press", "30 g", "500 g at 95 °C", "4:00", 4,
        "Milk chocolate and plum."),
  };

  static final String[] METHODS = {"V60", "AeroPress", "Chemex", "Espresso", "French press"};

  static Brew find(int id) {
    for (Brew b : ALL) if (b.id == id) return b;
    return ALL[0];
  }

  String stars() {
    StringBuilder s = new StringBuilder();
    for (int i = 0; i < 5; i++) s.append(i < rating ? '★' : '☆');
    return s.toString();
  }
}
