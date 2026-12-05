// The native iOS app the visualice-native skill is tested on: the same screens as the
// Android fixture. Home, Settings and Profile open from vcfixture:// links; About is
// reached only by tapping from Home. Settings has a sign-out alert, Profile an inline
// error when saved with an empty name.
import SwiftUI

enum Screen: String, Hashable { case settings, profile, about }

@main
struct FixtureApp: App {
  @State private var path: [Screen] = []

  var body: some Scene {
    WindowGroup {
      NavigationStack(path: $path) {
        List {
          NavigationLink("Settings", value: Screen.settings)
          NavigationLink("Profile", value: Screen.profile)
          NavigationLink("About", value: Screen.about)
        }
        .navigationTitle("Native fixture")
        .navigationDestination(for: Screen.self) { screen in
          switch screen {
          case .settings: SettingsView()
          case .profile: ProfileView()
          case .about: AboutView()
          }
        }
      }
      // vcfixture://fixture/<home|settings|profile>. About has no link on purpose.
      .onOpenURL { url in
        switch url.lastPathComponent {
        case "settings": path = [.settings]
        case "profile": path = [.profile]
        default: path = []
        }
      }
    }
  }
}

struct SettingsView: View {
  @State private var notifications = true
  @State private var confirming = false

  var body: some View {
    Form {
      Toggle("Notifications", isOn: $notifications)
      Button("Sign out", role: .destructive) { confirming = true }
    }
    .navigationTitle("Settings")
    .alert("Sign out?", isPresented: $confirming) {
      Button("Sign out", role: .destructive) {}
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("You'll need to sign in again.")
    }
  }
}

struct ProfileView: View {
  @State private var name = ""
  @State private var showError = false

  var body: some View {
    Form {
      Section {
        TextField("Name", text: $name)
        if showError {
          Text("Name can't be empty").foregroundStyle(.red)
        }
      }
      Button("Save") { showError = name.trimmingCharacters(in: .whitespaces).isEmpty }
    }
    .navigationTitle("Profile")
  }
}

struct AboutView: View {
  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: "camera.viewfinder").font(.system(size: 64))
      Text("Native fixture 1.0").font(.title2)
      Text("Shot by visualice-native").foregroundStyle(.secondary)
    }
    .navigationTitle("About")
  }
}
