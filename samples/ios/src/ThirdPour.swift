// Third Pour, a brew journal: the sample iOS app for the visualice-native skill, with
// the same screens as the Android sample. It opens on Sign in (any email and password
// will do, and it stays signed in), then three tabs: Brews, Saved and Profile.
//
// Links, once signed in: thirdpour://brews, thirdpour://brews/<id>, thirdpour://saved,
// thirdpour://profile and thirdpour://settings. About has no link: it is reached by
// tapping from Settings.
import SwiftUI

struct Brew: Identifiable, Hashable {
  let id: Int
  let bean: String
  let origin: String
  let method: String
  let dose: String
  let water: String
  let time: String
  let rating: Int
  let notes: String
}

let allBrews: [Brew] = [
  Brew(
    id: 1, bean: "Guji Natural", origin: "Ethiopia", method: "V60", dose: "15 g",
    water: "250 g at 94 °C", time: "3:10", rating: 5,
    notes: "Blueberry and jasmine up front, a syrupy finish. Grind one step finer next time."),
  Brew(
    id: 2, bean: "La Esperanza", origin: "Colombia", method: "AeroPress", dose: "17 g",
    water: "220 g at 90 °C", time: "2:00", rating: 4, notes: "Red apple and caramel, very clean."),
  Brew(
    id: 3, bean: "Kiambu AA", origin: "Kenya", method: "Chemex", dose: "30 g",
    water: "500 g at 96 °C", time: "4:30", rating: 4, notes: "Blackcurrant and grapefruit, bright."),
  Brew(
    id: 4, bean: "Cerrado", origin: "Brazil", method: "Espresso", dose: "18 g",
    water: "36 g out", time: "0:28", rating: 3, notes: "Chocolate and hazelnut, a touch bitter."),
  Brew(
    id: 5, bean: "Huila Washed", origin: "Colombia", method: "French press", dose: "30 g",
    water: "500 g at 95 °C", time: "4:00", rating: 4, notes: "Milk chocolate and plum."),
]

let methods = ["V60", "AeroPress", "Chemex", "Espresso", "French press"]

func stars(_ n: Int) -> String { String(repeating: "★", count: n) + String(repeating: "☆", count: 5 - n) }

enum Tab: Hashable { case brews, saved, profile }
enum Route: Hashable { case brew(Int), settings, about }

@main
struct ThirdPourApp: App {
  @AppStorage("signedIn") private var signedIn = false
  @State private var tab: Tab = .brews
  @State private var brewsPath: [Route] = []
  @State private var profilePath: [Route] = []

  var body: some Scene {
    WindowGroup {
      Group {
        if signedIn {
          tabs
        } else {
          SignInView { signedIn = true }
        }
      }
      .tint(.brown)
      .onOpenURL(perform: open)
    }
  }

  var tabs: some View {
    TabView(selection: $tab) {
      NavigationStack(path: $brewsPath) {
        BrewsView().navigationDestination(for: Route.self, destination: destination)
      }
      .tabItem { Label("Brews", systemImage: "cup.and.saucer") }
      .tag(Tab.brews)
      NavigationStack {
        SavedView { tab = .brews }
      }
      .tabItem { Label("Saved", systemImage: "bookmark") }
      .tag(Tab.saved)
      NavigationStack(path: $profilePath) {
        ProfileView().navigationDestination(for: Route.self, destination: destination)
      }
      .tabItem { Label("Profile", systemImage: "person") }
      .tag(Tab.profile)
    }
  }

  @ViewBuilder func destination(_ route: Route) -> some View {
    switch route {
    case .brew(let id): BrewView(brew: allBrews.first { $0.id == id } ?? allBrews[0])
    case .settings: SettingsView { signedIn = false }
    case .about: AboutView()
    }
  }

  // Links only work once signed in; signed out, they leave Sign in where it is.
  func open(_ url: URL) {
    guard signedIn else { return }
    let parts = [url.host ?? ""] + url.pathComponents.filter { $0 != "/" }
    switch parts[0] {
    case "brews":
      tab = .brews
      brewsPath = parts.count > 1 ? [.brew(Int(parts[1]) ?? 1)] : []
    case "saved": tab = .saved
    case "profile":
      tab = .profile
      profilePath = []
    case "settings":
      tab = .profile
      profilePath = [.settings]
    default: break
    }
  }
}

struct SignInView: View {
  let signIn: () -> Void
  @State private var email = ""
  @State private var password = ""
  @State private var tried = false

  var body: some View {
    NavigationStack {
      Form {
        Section {
          TextField("Email", text: $email)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
          if tried && email.isEmpty {
            Text("Enter your email").foregroundStyle(.red)
          }
          SecureField("Password", text: $password)
          if tried && password.isEmpty {
            Text("Enter your password").foregroundStyle(.red)
          }
        } header: {
          Text("Welcome back. Your brews are waiting.")
        }
        Button("Sign in") {
          tried = true
          if !email.isEmpty && !password.isEmpty { signIn() }
        }
      }
      .navigationTitle("Sign in")
    }
  }
}

struct BrewsView: View {
  @State private var sort = "Newest"
  @State private var adding = false

  var brews: [Brew] {
    switch sort {
    case "Rating": allBrews.sorted { $0.rating > $1.rating }
    case "Name": allBrews.sorted { $0.bean < $1.bean }
    default: allBrews
    }
  }

  var body: some View {
    List(brews) { brew in
      NavigationLink(value: Route.brew(brew.id)) {
        VStack(alignment: .leading, spacing: 4) {
          Text(brew.bean).font(.headline)
          Text("\(brew.origin) · \(brew.method) · \(stars(brew.rating))")
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
      }
    }
    .navigationTitle("Brews")
    .toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Menu {
          Picker("Sort by", selection: $sort) {
            ForEach(["Newest", "Rating", "Name"], id: \.self) { Text($0) }
          }
        } label: {
          Label("Sort", systemImage: "arrow.up.arrow.down")
        }
      }
      ToolbarItem(placement: .topBarTrailing) {
        Button { adding = true } label: { Label("New brew", systemImage: "plus") }
      }
    }
    .sheet(isPresented: $adding) { NewBrewView() }
  }
}

struct NewBrewView: View {
  @Environment(\.dismiss) private var dismiss
  @State private var bean = ""
  @State private var method = "V60"
  @State private var dose = 15

  var body: some View {
    NavigationStack {
      Form {
        TextField("Bean", text: $bean)
        Picker("Method", selection: $method) {
          ForEach(methods, id: \.self) { Text($0) }
        }
        Stepper("Dose: \(dose) g", value: $dose, in: 10...40)
      }
      .navigationTitle("New brew")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") { dismiss() }.disabled(bean.isEmpty)
        }
      }
    }
    .presentationDetents([.medium, .large])
  }
}

struct BrewView: View {
  let brew: Brew
  @State private var deleting = false

  var body: some View {
    List {
      Section {
        LabeledContent("Origin", value: brew.origin)
        LabeledContent("Method", value: brew.method)
        LabeledContent("Dose", value: brew.dose)
        LabeledContent("Water", value: brew.water)
        LabeledContent("Time", value: brew.time)
        LabeledContent("Rating", value: stars(brew.rating))
      }
      Section("Tasting notes") { Text(brew.notes) }
    }
    .navigationTitle(brew.bean)
    .toolbar {
      Menu {
        Button("Share", systemImage: "square.and.arrow.up") {}
        Button("Duplicate", systemImage: "plus.square.on.square") {}
        Button("Delete", systemImage: "trash", role: .destructive) { deleting = true }
      } label: {
        Label("More", systemImage: "ellipsis.circle")
      }
    }
    .alert("Delete this brew?", isPresented: $deleting) {
      Button("Delete", role: .destructive) {}
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("\(brew.bean) and its tasting notes will be gone for good.")
    }
  }
}

struct SavedView: View {
  let browse: () -> Void

  var body: some View {
    ContentUnavailableView {
      Label("Nothing saved yet", systemImage: "bookmark")
    } description: {
      Text("Save a brew to keep its recipe here.")
    } actions: {
      Button("Browse brews", action: browse).buttonStyle(.borderedProminent)
    }
    .navigationTitle("Saved")
  }
}

struct ProfileView: View {
  @State private var name = ""
  @State private var showError = false

  var body: some View {
    Form {
      Section {
        HStack(spacing: 14) {
          Image(systemName: "person.crop.circle.fill")
            .font(.system(size: 48))
            .foregroundStyle(.brown)
          VStack(alignment: .leading) {
            Text("Mara Okafor").font(.headline)
            Text("mara@example.com").foregroundStyle(.secondary)
          }
        }
      }
      Section("Display name") {
        TextField("Display name", text: $name)
        if showError {
          Text("Name can't be empty").foregroundStyle(.red)
        }
        Button("Save") { showError = name.trimmingCharacters(in: .whitespaces).isEmpty }
      }
      Section {
        NavigationLink("Settings", value: Route.settings)
      }
    }
    .navigationTitle("Profile")
  }
}

struct SettingsView: View {
  let signOut: () -> Void
  @State private var notifications = true
  @State private var metric = true
  @State private var confirming = false

  var body: some View {
    Form {
      Section {
        Toggle("Notifications", isOn: $notifications)
        Toggle("Metric units", isOn: $metric)
      }
      Section {
        NavigationLink("About", value: Route.about)
      }
      Section {
        Button("Sign out", role: .destructive) { confirming = true }
      }
    }
    .navigationTitle("Settings")
    .alert("Sign out?", isPresented: $confirming) {
      Button("Sign out", role: .destructive, action: signOut)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("You'll need your password to sign back in.")
    }
  }
}

struct AboutView: View {
  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: "cup.and.saucer.fill").font(.system(size: 64)).foregroundStyle(.brown)
      Text("Third Pour 1.0").font(.title2)
      Text("A sample app for visualice-native").foregroundStyle(.secondary)
    }
    .navigationTitle("About")
  }
}
