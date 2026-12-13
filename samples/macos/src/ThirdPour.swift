// Third Pour for Mac, a brew journal: the sample macOS app for the visualice-native skill.
// One window with a sidebar (Journal, Favorites, Insights, and the beans on the shelf),
// a Brew Timer window, and Settings.
//
// Links: thirdpour://journal, thirdpour://brews/<id>, thirdpour://favorites,
// thirdpour://beans, thirdpour://beans/<id>, thirdpour://insights, thirdpour://timer.
// Launch arguments: -section <journal|favorites|beans|insights|bean-<id>> and
// -brew <id> pick where the window opens.
import Charts
import SwiftUI

// MARK: - Data

enum Method: String, CaseIterable, Identifiable {
  case v60 = "V60", aeropress = "AeroPress", chemex = "Chemex", kalita = "Kalita Wave"
  case espresso = "Espresso", frenchPress = "French press"
  var id: String { rawValue }
  var symbol: String {
    switch self {
    case .v60: "drop"
    case .aeropress: "cylinder"
    case .chemex: "hourglass"
    case .kalita: "drop.halffull"
    case .espresso: "cup.and.saucer"
    case .frenchPress: "mug"
    }
  }
}

struct Bean: Identifiable, Hashable {
  let id: Int
  let name: String
  let roaster: String
  let origin: String
  let process: String
  let roast: Int  // 1 light … 5 dark
  let roastedOn: String
  let daysOff: Int
  let left: Int
  let bag: Int
  let notes: [String]
  let hue: Color
}

struct Pour: Identifiable {
  let t: Int  // seconds
  let g: Int  // grams in the cup so far
  var id: Int { t }
}

struct Brew: Identifiable, Hashable {
  let id: Int
  let bean: Int
  let method: Method
  let day: String
  let time: String
  let group: String
  let dose: Double
  let water: Int
  let temp: Int
  let grind: String
  let total: String
  let rating: Int
  let flavors: [String]
  let notes: String
  var ratio: String { String(format: "1:%.1f", Double(water) / dose) }
  var pours: [Pour] {
    switch method {
    case .espresso: [Pour(t: 0, g: 0), Pour(t: 8, g: 4), Pour(t: 28, g: water)]
    case .frenchPress, .aeropress: [Pour(t: 0, g: 0), Pour(t: 10, g: water), Pour(t: 240, g: water)]
    default:
      [Pour(t: 0, g: 0), Pour(t: 5, g: water / 5), Pour(t: 45, g: water / 5), Pour(t: 55, g: water * 3 / 5),
       Pour(t: 95, g: water * 3 / 5), Pour(t: 105, g: water), Pour(t: 190, g: water)]
    }
  }
  static func == (a: Brew, b: Brew) -> Bool { a.id == b.id }
  func hash(into h: inout Hasher) { h.combine(id) }
}

let beans: [Bean] = [
  Bean(id: 1, name: "Guji Natural", roaster: "Northbound Roasters", origin: "Guji, Ethiopia", process: "Natural",
       roast: 1, roastedOn: "Nov 28", daysOff: 14, left: 140, bag: 250,
       notes: ["Blueberry", "Jasmine", "Dark chocolate"], hue: Color(red: 0.42, green: 0.36, blue: 0.62)),
  Bean(id: 2, name: "La Esperanza", roaster: "Small Hours Coffee", origin: "Huila, Colombia", process: "Washed",
       roast: 2, roastedOn: "Dec 2", daysOff: 10, left: 198, bag: 250,
       notes: ["Red apple", "Caramel", "Cocoa"], hue: Color(red: 0.78, green: 0.38, blue: 0.27)),
  Bean(id: 3, name: "Kiambu AA", roaster: "Kiln & Co.", origin: "Kiambu, Kenya", process: "Washed",
       roast: 2, roastedOn: "Nov 20", daysOff: 22, left: 36, bag: 340,
       notes: ["Blackcurrant", "Grapefruit", "Black tea"], hue: Color(red: 0.62, green: 0.2, blue: 0.3)),
  Bean(id: 4, name: "Cerrado Mineiro", roaster: "Kiln & Co.", origin: "Minas Gerais, Brazil", process: "Pulped natural",
       roast: 4, roastedOn: "Dec 6", daysOff: 6, left: 910, bag: 1000,
       notes: ["Hazelnut", "Milk chocolate", "Brown sugar"], hue: Color(red: 0.45, green: 0.3, blue: 0.2)),
  Bean(id: 5, name: "Finca Deborah", roaster: "Northbound Roasters", origin: "Volcán, Panama", process: "Anaerobic",
       roast: 1, roastedOn: "Dec 9", daysOff: 3, left: 100, bag: 100,
       notes: ["Peach", "Bergamot", "Honey"], hue: Color(red: 0.86, green: 0.6, blue: 0.3)),
  Bean(id: 6, name: "Sumatra Ateng", roaster: "Small Hours Coffee", origin: "Aceh, Indonesia", process: "Wet hulled",
       roast: 3, roastedOn: "Nov 14", daysOff: 28, left: 0, bag: 250,
       notes: ["Cedar", "Tobacco", "Dark cherry"], hue: Color(red: 0.25, green: 0.4, blue: 0.33)),
]

let brews: [Brew] = [
  Brew(id: 1, bean: 1, method: .v60, day: "Thursday, Dec 12", time: "8:12 AM", group: "This Week", dose: 15, water: 250,
       temp: 94, grind: "18 clicks", total: "3:10", rating: 5, flavors: ["Blueberry", "Jasmine", "Syrupy", "Long finish"],
       notes: "Blueberry and jasmine up front, a syrupy body and a long cocoa finish. Best cup of this bag so far; grind one step finer next time to push the sweetness."),
  Brew(id: 2, bean: 2, method: .aeropress, day: "Wednesday, Dec 11", time: "7:48 AM", group: "This Week", dose: 17,
       water: 220, temp: 90, grind: "14 clicks", total: "2:00", rating: 4, flavors: ["Red apple", "Caramel", "Clean"],
       notes: "Inverted, two-minute steep. Red apple and caramel, very clean. A touch thin: try 18 g."),
  Brew(id: 3, bean: 4, method: .espresso, day: "Wednesday, Dec 11", time: "2:30 PM", group: "This Week", dose: 18,
       water: 36, temp: 93, grind: "2.4", total: "0:28", rating: 3, flavors: ["Hazelnut", "Bitter"],
       notes: "Chocolate and hazelnut, a touch bitter at the end. Pulled a little fast; grind finer."),
  Brew(id: 4, bean: 3, method: .chemex, day: "Monday, Dec 9", time: "9:05 AM", group: "This Week", dose: 30, water: 500,
       temp: 96, grind: "24 clicks", total: "4:30", rating: 4, flavors: ["Blackcurrant", "Grapefruit", "Bright"],
       notes: "Blackcurrant and grapefruit, bright and juicy. Shared with Sam; the last of this bag is for Saturday."),
  Brew(id: 5, bean: 1, method: .kalita, day: "Sunday, Dec 8", time: "10:20 AM", group: "This Week", dose: 20,
       water: 320, temp: 93, grind: "20 clicks", total: "3:30", rating: 4, flavors: ["Blueberry", "Round"],
       notes: "Rounder than the V60, less floral. Good, but the V60 shows this coffee off better."),
  Brew(id: 6, bean: 5, method: .v60, day: "Friday, Dec 6", time: "8:30 AM", group: "Earlier in December", dose: 15,
       water: 250, temp: 92, grind: "19 clicks", total: "3:00", rating: 5, flavors: ["Peach", "Bergamot", "Tea-like"],
       notes: "Rested only a day but already wonderful: peach, bergamot, a tea-like body."),
  Brew(id: 7, bean: 4, method: .frenchPress, day: "Wednesday, Dec 4", time: "7:15 AM", group: "Earlier in December",
       dose: 30, water: 500, temp: 95, grind: "Coarse", total: "4:00", rating: 3, flavors: ["Milk chocolate", "Heavy"],
       notes: "Heavy and comforting, a little muddy. Fine for a cold morning."),
  Brew(id: 8, bean: 2, method: .v60, day: "Monday, Dec 2", time: "8:00 AM", group: "Earlier in December", dose: 15,
       water: 250, temp: 93, grind: "18 clicks", total: "2:55", rating: 4, flavors: ["Caramel", "Cocoa"],
       notes: "Fresh bag. Caramel and cocoa, needs a few more days to open up."),
  Brew(id: 9, bean: 6, method: .frenchPress, day: "Friday, Nov 29", time: "9:40 AM", group: "November", dose: 30,
       water: 500, temp: 96, grind: "Coarse", total: "4:00", rating: 2, flavors: ["Cedar", "Earthy"],
       notes: "Too earthy for me in a press. Finished the bag in the espresso blend."),
  Brew(id: 10, bean: 3, method: .v60, day: "Tuesday, Nov 26", time: "8:20 AM", group: "November", dose: 15, water: 250,
       temp: 96, grind: "17 clicks", total: "3:20", rating: 5, flavors: ["Blackcurrant", "Tomato", "Juicy"],
       notes: "The classic Kenyan cup: blackcurrant, a savoury tomato note, juicy acidity."),
]

let groups = ["This Week", "Earlier in December", "November"]
// One colour per method in the charts: roasted browns, terracotta, sage.
let methodColors: KeyValuePairs<String, Color> = [
  "V60": Color(red: 0.55, green: 0.34, blue: 0.2), "AeroPress": Color(red: 0.78, green: 0.45, blue: 0.3),
  "Chemex": Color(red: 0.56, green: 0.27, blue: 0.36), "Kalita Wave": Color(red: 0.85, green: 0.63, blue: 0.33),
  "Espresso": Color(red: 0.32, green: 0.22, blue: 0.16), "French press": Color(red: 0.4, green: 0.52, blue: 0.42),
]
let brown = Color(red: 0.55, green: 0.34, blue: 0.2)
func bean(_ id: Int) -> Bean { beans.first { $0.id == id } ?? beans[0] }

// MARK: - App state

final class Journal: ObservableObject {
  @Published var section: String { didSet { UserDefaults.standard.set(section, forKey: "section") } }
  @Published var brewID: Int? { didSet { UserDefaults.standard.set(brewID ?? 0, forKey: "brew") } }
  @Published var favorites: Set<Int> = [1, 6, 10]
  @Published var newBrew = false
  @Published var deleting: Brew?
  init() {
    let d = UserDefaults.standard
    section = d.string(forKey: "section") ?? "journal"
    let b = d.integer(forKey: "brew")
    brewID = b == 0 ? 1 : b
  }
  var brew: Brew? { brews.first { $0.id == brewID } }
  func show(_ s: String, brew: Int? = nil) {
    section = s
    if let brew { brewID = brew } else if !listed.contains(where: { $0.id == brewID }) { brewID = listed.first?.id }
  }
  var listed: [Brew] {
    if section == "favorites" { return brews.filter { favorites.contains($0.id) } }
    if section.hasPrefix("bean-"), let id = Int(section.dropFirst(5)) { return brews.filter { $0.bean == id } }
    return brews
  }
}

@main
struct ThirdPourApp: App {
  @StateObject private var journal = Journal()
  @Environment(\.openWindow) private var openWindow

  var body: some Scene {
    Window("Third Pour", id: "main") {
      MainView()
        .environmentObject(journal)
        .frame(minWidth: 900, minHeight: 560)
        .onOpenURL(perform: open)
    }
    .defaultSize(width: 1180, height: 760)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New Brew…") { journal.newBrew = true }.keyboardShortcut("n")
      }
      CommandGroup(before: .sidebar) {
        Button("Journal") { journal.show("journal") }.keyboardShortcut("1")
        Button("Favorites") { journal.show("favorites") }.keyboardShortcut("2")
        Button("Beans") { journal.show("beans") }.keyboardShortcut("3")
        Button("Insights") { journal.show("insights") }.keyboardShortcut("4")
        Divider()
      }
      CommandMenu("Brew") {
        Button("Start Brew Timer") { openWindow(id: "timer") }.keyboardShortcut("t")
        Button(journal.favorites.contains(journal.brewID ?? 0) ? "Remove from Favorites" : "Add to Favorites") {
          if let id = journal.brewID { journal.favorites.formSymmetricDifference([id]) }
        }
        .keyboardShortcut("d")
        .disabled(journal.brew == nil)
        Divider()
        Button("Delete Brew…") { journal.deleting = journal.brew }
          .keyboardShortcut(.delete)
          .disabled(journal.brew == nil)
      }
    }

    Window("Brew Timer", id: "timer") { TimerView() }
      .windowResizability(.contentSize)
      .defaultPosition(.topTrailing)

    Settings { SettingsView() }
  }

  func open(_ url: URL) {
    let parts = [url.host ?? ""] + url.pathComponents.filter { $0 != "/" }
    switch parts[0] {
    case "brews": journal.show("journal", brew: parts.count > 1 ? Int(parts[1]) : nil)
    case "beans": journal.show(parts.count > 1 ? "bean-\(parts[1])" : "beans")
    case "journal", "favorites", "insights": journal.show(parts[0])
    case "timer": openWindow(id: "timer")
    default: break
    }
  }
}

// MARK: - Main window

struct MainView: View {
  @EnvironmentObject var journal: Journal

  var body: some View {
    // The journal is three columns (sidebar, brews, a brew); Beans and Insights are two.
    Group {
      switch journal.section {
      case "beans", "insights":
        NavigationSplitView {
          Sidebar().navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } detail: {
          if journal.section == "beans" { BeansView() } else { InsightsView() }
        }
      default:
        NavigationSplitView {
          Sidebar().navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } content: {
          JournalView().navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 380)
        } detail: {
          if let b = journal.brew, journal.listed.contains(b) {
            BrewDetail(brew: b)
          } else {
            ContentUnavailableView("No Brew Selected", systemImage: "cup.and.saucer",
                                   description: Text("Pick a brew from the list to see its recipe and notes."))
          }
        }
      }
    }
    .tint(brown)
    .sheet(isPresented: $journal.newBrew) { NewBrewView() }
    .confirmationDialog(
      "Delete this brew?", isPresented: Binding(get: { journal.deleting != nil }, set: { if !$0 { journal.deleting = nil } }),
      presenting: journal.deleting
    ) { _ in
      Button("Delete Brew", role: .destructive) {}
      Button("Cancel", role: .cancel) {}
    } message: { b in
      Text("\(bean(b.bean).name) on \(b.day) and its tasting notes will be deleted. You can't undo this.")
    }
  }
}

struct Sidebar: View {
  @EnvironmentObject var journal: Journal

  var body: some View {
    List(selection: Binding(get: { journal.section }, set: { if let s = $0 { journal.show(s) } })) {
      Section("Library") {
        Label("Journal", systemImage: "book.closed").badge(brews.count).tag("journal")
        Label("Favorites", systemImage: "star").badge(journal.favorites.count).tag("favorites")
        Label("Insights", systemImage: "chart.bar.xaxis").tag("insights")
      }
      Section("Shelf") {
        Label("All Beans", systemImage: "leaf").tag("beans")
        ForEach(beans) { b in
          Label {
            Text(b.name)
          } icon: {
            Circle().fill(b.hue).frame(width: 9, height: 9)
          }
          .badge(brews.filter { $0.bean == b.id }.count)
          .tag("bean-\(b.id)")
        }
      }
    }
    .listStyle(.sidebar)
    .safeAreaInset(edge: .bottom) {
      HStack(spacing: 8) {
        Image(systemName: "person.crop.circle.fill").font(.title2).foregroundStyle(brown)
        VStack(alignment: .leading, spacing: 1) {
          Text("Mara Okafor").font(.callout.weight(.medium))
          Text("Synced 8:14 AM").font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
      }
      .padding(12)
    }
  }
}

// MARK: - Journal: the list and a brew

struct JournalView: View {
  @EnvironmentObject var journal: Journal
  @State private var search = ""
  @State private var sort = "Date"

  var shown: [Brew] {
    var list = journal.listed
    if !search.isEmpty {
      list = list.filter {
        bean($0.bean).name.localizedCaseInsensitiveContains(search) || $0.method.rawValue.localizedCaseInsensitiveContains(search)
          || $0.flavors.contains { $0.localizedCaseInsensitiveContains(search) }
      }
    }
    switch sort {
    case "Rating": list.sort { $0.rating > $1.rating }
    case "Bean": list.sort { bean($0.bean).name < bean($1.bean).name }
    default: break
    }
    return list
  }
  var title: String {
    switch journal.section {
    case "favorites": "Favorites"
    case let s where s.hasPrefix("bean-"): bean(Int(s.dropFirst(5)) ?? 1).name
    default: "Journal"
    }
  }

  var body: some View {
    list
      .navigationTitle(title)
      .navigationSubtitle("\(shown.count) brews")
      .searchable(text: $search, placement: .sidebar, prompt: "Beans, methods, flavors")
      .toolbar {
        ToolbarItem {
          Menu {
            Picker("Sort By", selection: $sort) {
              ForEach(["Date", "Rating", "Bean"], id: \.self) { Text($0) }
            }
            .pickerStyle(.inline)
          } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
          }
        }
        ToolbarItem {
          Button { journal.newBrew = true } label: { Label("New Brew", systemImage: "plus") }
            .help("New Brew (⌘N)")
        }
      }
  }

  @ViewBuilder var list: some View {
    if shown.isEmpty {
      if !search.isEmpty {
        ContentUnavailableView.search(text: search)
      } else {
        ContentUnavailableView {
          Label("No Brews Yet", systemImage: "cup.and.saucer")
        } description: {
          Text("Brews you make with this coffee will show up here.")
        } actions: {
          Button("New Brew") { journal.newBrew = true }.buttonStyle(.borderedProminent)
        }
      }
    } else {
      List(selection: $journal.brewID) {
        ForEach(groups, id: \.self) { g in
          let rows = shown.filter { $0.group == g }
          if !rows.isEmpty {
            Section(sort == "Date" ? g : "") {
              ForEach(rows) { b in
                BrewRow(brew: b, favorite: journal.favorites.contains(b.id)).tag(Optional(b.id))
                  .contextMenu {
                    Button("Start Brew Timer") {}
                    Button(journal.favorites.contains(b.id) ? "Remove from Favorites" : "Add to Favorites") {
                      journal.favorites.formSymmetricDifference([b.id])
                    }
                    Button("Duplicate") {}
                    Divider()
                    Button("Delete Brew…", role: .destructive) { journal.deleting = b }
                  }
              }
            }
          }
        }
      }
      .listStyle(.inset)
    }
  }
}

struct Stars: View {
  let n: Int
  var size: CGFloat = 10
  var body: some View {
    HStack(spacing: 1) {
      ForEach(1...5, id: \.self) { i in
        Image(systemName: i <= n ? "star.fill" : "star").font(.system(size: size))
          .foregroundStyle(i <= n ? Color.orange : Color.secondary.opacity(0.5))
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(n) of 5 stars")
  }
}

struct MethodBadge: View {
  let method: Method
  var tint: Color
  var size: CGFloat = 30
  var body: some View {
    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
      .fill(tint.gradient)
      .frame(width: size, height: size)
      .overlay(Image(systemName: method.symbol).font(.system(size: size * 0.45, weight: .semibold)).foregroundStyle(.white))
  }
}

struct BrewRow: View {
  let brew: Brew
  let favorite: Bool
  var body: some View {
    let b = bean(brew.bean)
    HStack(spacing: 10) {
      MethodBadge(method: brew.method, tint: b.hue)
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 4) {
          Text(b.name).font(.headline)
          if favorite { Image(systemName: "star.fill").font(.caption2).foregroundStyle(.orange) }
        }
        Text("\(brew.method.rawValue) · \(Int(brew.dose)) g → \(brew.water) g").font(.subheadline).foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Spacer(minLength: 6)
      VStack(alignment: .trailing, spacing: 4) {
        Text(brew.day.components(separatedBy: ", ").last ?? brew.day).font(.caption).foregroundStyle(.secondary)
        Stars(n: brew.rating, size: 8)
      }
    }
    .padding(.vertical, 4)
  }
}

struct BrewDetail: View {
  @EnvironmentObject var journal: Journal
  @Environment(\.openWindow) private var openWindow
  let brew: Brew

  var body: some View {
    let b = bean(brew.bean)
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        HStack(alignment: .top, spacing: 16) {
          MethodBadge(method: brew.method, tint: b.hue, size: 56)
          VStack(alignment: .leading, spacing: 4) {
            Text(b.name).font(.system(size: 26, weight: .bold))
            Text("\(b.roaster) · \(b.origin) · \(b.process)").foregroundStyle(.secondary)
            Text("\(brew.method.rawValue) · \(brew.day) at \(brew.time)").font(.callout).foregroundStyle(.tertiary)
          }
          Spacer()
          Stars(n: brew.rating, size: 15)
        }

        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
          Tile(label: "Dose", value: "\(Int(brew.dose)) g", symbol: "scalemass")
          Tile(label: brew.method == .espresso ? "Yield" : "Water", value: "\(brew.water) g", symbol: "drop")
          Tile(label: "Ratio", value: brew.ratio, symbol: "divide")
          Tile(label: "Temperature", value: "\(brew.temp) °C", symbol: "thermometer.medium")
          Tile(label: "Grind", value: brew.grind, symbol: "gearshape.2")
          Tile(label: "Brew time", value: brew.total, symbol: "timer")
        }

        Card(title: "Pour schedule") {
          Chart(brew.pours) { p in
            AreaMark(x: .value("Time", p.t), y: .value("Water", p.g))
              .interpolationMethod(.linear)
              .foregroundStyle(LinearGradient(colors: [b.hue.opacity(0.35), b.hue.opacity(0.02)], startPoint: .top, endPoint: .bottom))
            LineMark(x: .value("Time", p.t), y: .value("Water", p.g))
              .foregroundStyle(b.hue)
              .lineStyle(StrokeStyle(lineWidth: 2))
            PointMark(x: .value("Time", p.t), y: .value("Water", p.g)).foregroundStyle(b.hue).symbolSize(28)
          }
          .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { v in
              AxisGridLine()
              AxisValueLabel { if let s = v.as(Int.self) { Text(String(format: "%d:%02d", s / 60, s % 60)) } }
            }
          }
          .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { if let g = v.as(Int.self) { Text("\(g) g") } } } }
          .frame(height: 170)
        }

        Card(title: "Tasting notes") {
          VStack(alignment: .leading, spacing: 12) {
            Flow(spacing: 6) {
              ForEach(brew.flavors, id: \.self) { f in
                Text(f).font(.callout).padding(.horizontal, 10).padding(.vertical, 4)
                  .background(b.hue.opacity(0.14), in: Capsule())
                  .foregroundStyle(b.hue)
              }
            }
            Text(brew.notes).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
          }
        }

        Card(title: "The bag") {
          HStack(spacing: 18) {
            LabeledValue(label: "Roasted", value: "\(b.roastedOn) · \(b.daysOff) days ago")
            LabeledValue(label: "Left", value: "\(b.left) of \(b.bag) g")
            Spacer()
            Button("Show Bean") { journal.show("bean-\(b.id)", brew: brew.id) }
          }
        }
      }
      .padding(24)
      .frame(maxWidth: 760, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .toolbar {
      ToolbarItemGroup {
        Button { journal.favorites.formSymmetricDifference([brew.id]) } label: {
          Label("Favorite", systemImage: journal.favorites.contains(brew.id) ? "star.fill" : "star")
        }
        .help("Add to Favorites (⌘D)")
        Button { openWindow(id: "timer") } label: { Label("Brew Timer", systemImage: "timer") }
          .help("Start Brew Timer (⌘T)")
        Menu {
          Button("Duplicate") {}
          Button("Copy Recipe") {}
          Button("Export as PDF…") {}
          Divider()
          Button("Delete Brew…", role: .destructive) { journal.deleting = brew }
        } label: {
          Label("More", systemImage: "ellipsis.circle")
        }
      }
    }
  }
}

struct Tile: View {
  let label: String, value: String, symbol: String
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label(label, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
      Text(value).font(.system(size: 19, weight: .semibold, design: .rounded))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .accessibilityElement(children: .combine)
  }
}

struct Card<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(title).font(.headline)
      content
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator))
  }
}

struct LabeledValue: View {
  let label: String, value: String
  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(label).font(.caption).foregroundStyle(.secondary)
      Text(value).font(.callout.weight(.medium))
    }
  }
}

// Tags that wrap onto the next line.
struct Flow: Layout {
  var spacing: CGFloat = 6
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? 600
    var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
    for s in subviews {
      let d = s.sizeThatFits(.unspecified)
      if x + d.width > width, x > 0 { x = 0; y += row + spacing; row = 0 }
      x += d.width + spacing; row = max(row, d.height)
    }
    return CGSize(width: width, height: y + row)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
    for s in subviews {
      let d = s.sizeThatFits(.unspecified)
      if x + d.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
      s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(d))
      x += d.width + spacing; row = max(row, d.height)
    }
  }
}

// MARK: - Beans

struct BeansView: View {
  @EnvironmentObject var journal: Journal
  @State private var showEmpty = true

  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 16)], spacing: 16) {
        ForEach(beans.filter { showEmpty || $0.left > 0 }) { b in
          Button { journal.show("bean-\(b.id)") } label: { BeanCard(bean: b) }.buttonStyle(.plain)
            .accessibilityLabel(b.name)
        }
      }
      .padding(24)
    }
    .navigationTitle("Beans")
    .navigationSubtitle("\(beans.filter { $0.left > 0 }.count) bags open · \(beans.reduce(0) { $0 + $1.left }) g on the shelf")
    .toolbar {
      ToolbarItem {
        Toggle(isOn: $showEmpty) { Label("Show Finished Bags", systemImage: "archivebox") }
          .help("Show Finished Bags")
      }
      ToolbarItem { Button {} label: { Label("Add Bean", systemImage: "plus") } }
    }
  }
}

struct BeanCard: View {
  let bean: Bean
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ZStack(alignment: .bottomLeading) {
        LinearGradient(colors: [bean.hue, bean.hue.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
        Image(systemName: "leaf.fill").font(.system(size: 54)).foregroundStyle(.white.opacity(0.16))
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(10)
        VStack(alignment: .leading, spacing: 2) {
          Text(bean.roaster.uppercased()).font(.caption2.weight(.semibold)).tracking(0.8).foregroundStyle(.white.opacity(0.8))
          Text(bean.name).font(.title3.weight(.bold)).foregroundStyle(.white)
        }
        .padding(14)
      }
      .frame(height: 104)

      VStack(alignment: .leading, spacing: 10) {
        Text("\(bean.origin) · \(bean.process)").font(.callout).foregroundStyle(.secondary)
        HStack(spacing: 6) {
          Text("Roast").font(.caption).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
          ForEach(1...5, id: \.self) { i in
            Capsule().fill(i <= bean.roast ? brown.opacity(0.35 + Double(i) * 0.13) : Color.secondary.opacity(0.15))
              .frame(height: 5)
          }
        }
        VStack(alignment: .leading, spacing: 4) {
          ProgressView(value: Double(bean.left), total: Double(bean.bag)).tint(bean.left == 0 ? .secondary : bean.hue)
          HStack {
            Text(bean.left == 0 ? "Finished" : "\(bean.left) g left").font(.caption.weight(.medium))
            Spacer()
            Text("Roasted \(bean.roastedOn)").font(.caption).foregroundStyle(.secondary)
          }
        }
        Text(bean.notes.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).lineLimit(1)
      }
      .padding(14)
    }
    .background(.background)
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator))
    .opacity(bean.left == 0 ? 0.6 : 1)
  }
}

// MARK: - Insights

struct Week: Identifiable { let label: String; let count: Int; var id: String { label } }
let weeks = [("Oct 21", 6), ("Oct 28", 8), ("Nov 4", 7), ("Nov 11", 9), ("Nov 18", 5), ("Nov 25", 8), ("Dec 2", 10), ("Dec 9", 7)]
  .map { Week(label: $0.0, count: $0.1) }

struct InsightsView: View {
  @State private var period = "Quarter"

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        HStack(spacing: 12) {
          Stat(label: "Brews", value: "60", note: "+12 on last quarter", symbol: "cup.and.saucer.fill")
          Stat(label: "Average rating", value: "4.1", note: "★ up from 3.8", symbol: "star.fill")
          Stat(label: "Coffee used", value: "1.24 kg", note: "about 20 g a day", symbol: "scalemass.fill")
          Stat(label: "Favorite method", value: "V60", note: "38% of brews", symbol: "drop.fill")
        }

        HStack(alignment: .top, spacing: 16) {
          Card(title: "Brews per week") {
            Chart(weeks) { w in
              BarMark(x: .value("Week", w.label), y: .value("Brews", w.count))
                .foregroundStyle(brown.gradient)
                .cornerRadius(4)
                .annotation(position: .top) { Text("\(w.count)").font(.caption2).foregroundStyle(.secondary) }
            }
            .chartYAxis(.hidden)
            .frame(height: 200)
          }
          Card(title: "Average rating by method") {
            Chart(Method.allCases) { m in
              let rs = brews.filter { $0.method == m }.map(\.rating)
              let avg = rs.isEmpty ? 0 : Double(rs.reduce(0, +)) / Double(rs.count)
              BarMark(x: .value("Rating", avg), y: .value("Method", m.rawValue))
                .foregroundStyle(by: .value("Method", m.rawValue))
                .cornerRadius(4)
                .annotation(position: .trailing) { Text(String(format: "%.1f", avg)).font(.caption2).foregroundStyle(.secondary) }
            }
            .chartXScale(domain: 0...5)
            .chartForegroundStyleScale(methodColors)
            .chartLegend(.hidden)
            .frame(height: 200)
          }
        }

        Card(title: "Ratio and rating") {
          Chart(brews.filter { $0.method != .espresso }) { b in
            PointMark(x: .value("Ratio", Double(b.water) / b.dose), y: .value("Rating", b.rating))
              .foregroundStyle(by: .value("Method", b.method.rawValue))
              .symbolSize(120)
          }
          .chartForegroundStyleScale(methodColors)
          .chartXScale(domain: 14.5...17.5)
          .chartYScale(domain: 1...5.5)
          .chartXAxisLabel("Water to coffee (g per g)")
          .chartYAxisLabel("Rating")
          .frame(height: 220)
        }
      }
      .padding(24)
    }
    .navigationTitle("Insights")
    .navigationSubtitle("Sep 13 – Dec 12")
    .toolbar {
      ToolbarItem {
        Picker("Period", selection: $period) {
          ForEach(["Month", "Quarter", "Year"], id: \.self) { Text($0) }
        }
        .pickerStyle(.segmented)
      }
    }
  }
}

struct Stat: View {
  let label: String, value: String, note: String, symbol: String
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label(label, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
      Text(value).font(.system(size: 26, weight: .bold, design: .rounded))
      Text(note).font(.caption).foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(14)
    .background(.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator))
  }
}

// MARK: - New brew

struct NewBrewView: View {
  @Environment(\.dismiss) private var dismiss
  @State private var beanID: Int?
  @State private var method = Method.v60
  @State private var dose = "15"
  @State private var water = "250"
  @State private var temp = 94
  @State private var grind = "18 clicks"
  @State private var rating = 4
  @State private var notes = ""
  @State private var tried = false

  var ratio: String {
    guard let d = Double(dose), let w = Double(water), d > 0 else { return "–" }
    return String(format: "1:%.1f", w / d)
  }
  var doseBad: Bool { Double(dose) == nil || (Double(dose) ?? 0) <= 0 }

  var body: some View {
    VStack(spacing: 0) {
      Form {
        Section("Coffee") {
          Picker("Bean", selection: $beanID) {
            Text("Choose a bean…").tag(Int?.none)
            Divider()
            ForEach(beans.filter { $0.left > 0 }) { b in Text("\(b.name) — \(b.roaster)").tag(Optional(b.id)) }
          }
          if tried && beanID == nil {
            Label("Choose a bean to save this brew", systemImage: "exclamationmark.circle.fill")
              .foregroundStyle(.red).font(.callout)
          }
          Picker("Method", selection: $method) {
            ForEach(Method.allCases) { m in Text(m.rawValue).tag(m) }
          }
        }
        Section("Recipe") {
          TextField("Dose (g)", text: $dose)
          if tried && doseBad {
            Label("Dose must be a number of grams", systemImage: "exclamationmark.circle.fill")
              .foregroundStyle(.red).font(.callout)
          }
          TextField(method == .espresso ? "Yield (g)" : "Water (g)", text: $water)
          LabeledContent("Ratio", value: ratio)
          Stepper("Temperature: \(temp) °C", value: $temp, in: 80...100)
          TextField("Grind", text: $grind)
        }
        Section("Tasting") {
          Picker("Rating", selection: $rating) {
            ForEach((1...5).reversed(), id: \.self) { n in
              Text(String(repeating: "★", count: n) + String(repeating: "☆", count: 5 - n)).tag(n)
            }
          }
          TextField("Notes", text: $notes, prompt: Text("What did you taste?"), axis: .vertical)
            .lineLimit(3...5)
        }
      }
      .formStyle(.grouped)

      Divider()
      HStack {
        Button("Start Brew Timer") {}
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Save Brew") {
          tried = true
          if beanID != nil && !doseBad { dismiss() }
        }
        .keyboardShortcut(.defaultAction)
      }
      .padding(16)
    }
    .frame(width: 520, height: 600)
    .navigationTitle("New Brew")
  }
}

// MARK: - Brew timer

struct TimerView: View {
  var body: some View {
    VStack(spacing: 18) {
      ZStack {
        Circle().stroke(.quaternary, lineWidth: 12)
        Circle().trim(from: 0, to: 0.3).stroke(brown.gradient, style: StrokeStyle(lineWidth: 12, lineCap: .round))
          .rotationEffect(.degrees(-90))
        VStack(spacing: 2) {
          Text("0:57").font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
          Text("of 3:10").font(.callout).foregroundStyle(.secondary)
        }
      }
      .frame(width: 190, height: 190)

      VStack(spacing: 4) {
        Text("Second pour").font(.title3.weight(.semibold))
        Text("Pour to 150 g by 1:35, slow spiral").foregroundStyle(.secondary)
      }

      VStack(spacing: 0) {
        Step(name: "Bloom", detail: "50 g · 0:00", state: 2)
        Step(name: "Second pour", detail: "150 g · 0:55", state: 1)
        Step(name: "Final pour", detail: "250 g · 1:45", state: 0)
        Step(name: "Drawdown", detail: "until 3:10", state: 0)
      }
      .padding(.horizontal, 4)

      HStack {
        Button("Reset") {}.controlSize(.large)
        Button("Pause") {}.controlSize(.large).buttonStyle(.borderedProminent)
      }
    }
    .padding(24)
    .frame(width: 320)
    .tint(brown)
  }
}

struct Step: View {
  let name: String, detail: String, state: Int  // 2 done, 1 now, 0 next
  var body: some View {
    HStack {
      Image(systemName: state == 2 ? "checkmark.circle.fill" : state == 1 ? "circle.inset.filled" : "circle")
        .foregroundStyle(state == 0 ? Color.secondary : brown)
      Text(name).fontWeight(state == 1 ? .semibold : .regular)
      Spacer()
      Text(detail).font(.callout).foregroundStyle(.secondary).monospacedDigit()
    }
    .padding(.vertical, 5)
  }
}

// MARK: - Settings

struct SettingsView: View {
  var body: some View {
    TabView {
      GeneralSettings().tabItem { Label("General", systemImage: "gearshape") }
      BrewingSettings().tabItem { Label("Brewing", systemImage: "cup.and.saucer") }
      AccountSettings().tabItem { Label("Account", systemImage: "person.crop.circle") }
    }
    .frame(width: 480)
    .tint(brown)
  }
}

struct GeneralSettings: View {
  @State private var units = "Metric"
  @State private var ratio = true
  @State private var week = "Monday"
  var body: some View {
    Form {
      Picker("Units:", selection: $units) {
        Text("Metric (g, °C)").tag("Metric")
        Text("Imperial (oz, °F)").tag("Imperial")
      }
      .pickerStyle(.radioGroup)
      Toggle("Show the ratio in the brew list", isOn: $ratio)
      Picker("Weeks start on:", selection: $week) {
        ForEach(["Sunday", "Monday"], id: \.self) { Text($0) }
      }
      .fixedSize()
    }
    .padding(20)
  }
}

struct BrewingSettings: View {
  @State private var method = Method.v60
  @State private var dose = 15
  @State private var bloom = 45
  @State private var sound = true
  var body: some View {
    Form {
      Picker("Default method:", selection: $method) {
        ForEach(Method.allCases) { m in Text(m.rawValue).tag(m) }
      }
      .fixedSize()
      Stepper("Default dose: \(dose) g", value: $dose, in: 8...40)
      Stepper("Bloom: \(bloom) seconds", value: $bloom, in: 15...90, step: 5)
      Toggle("Play a sound at each pour", isOn: $sound)
    }
    .padding(20)
  }
}

struct AccountSettings: View {
  @State private var sync = true
  @State private var signingOut = false
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 12) {
        Image(systemName: "person.crop.circle.fill").font(.system(size: 44)).foregroundStyle(brown)
        VStack(alignment: .leading) {
          Text("Mara Okafor").font(.headline)
          Text("mara@example.com").foregroundStyle(.secondary)
        }
        Spacer()
        Button("Sign Out…") { signingOut = true }
      }
      Divider()
      Toggle("Sync my journal with iCloud", isOn: $sync)
      Text("Last synced today at 8:14 AM. 60 brews and 6 beans.").font(.callout).foregroundStyle(.secondary)
    }
    .padding(20)
    .alert("Sign out of Third Pour?", isPresented: $signingOut) {
      Button("Sign Out", role: .destructive) {}
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Your journal stays in iCloud. Brews on this Mac that haven't synced will be lost.")
    }
  }
}
