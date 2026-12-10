import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct Target: Codable, Identifiable, Hashable {
    var id: String { bundleID }
    var name: String
    var bundleID: String
}

struct Schedule: Codable, Identifiable {
    var id = UUID()
    var open = true
    var hour = 9
    var minute = 0
    var days: Set<Int> = [2, 3, 4, 5, 6]  // Calendar weekday: 1 = Sunday
}

struct AppGroup: Codable, Identifiable {
    var id = UUID()
    var name = "New group"
    var apps: [Target] = []
    var schedules: [Schedule] = []
}

@MainActor final class Store: ObservableObject {
    @Published var groups: [AppGroup] = [] { didSet { save() } }
    @Published var sel: UUID?  // no @State: CLT SDK lacks the SwiftUIMacros plugin
    private var lastMinute = -1

    init() {
        if let d = UserDefaults.standard.data(forKey: "groups"),
           let g = try? JSONDecoder().decode([AppGroup].self, from: d) { groups = g }
        // ponytail: polls every 15s; schedules missed while asleep/quit are skipped, not replayed
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(groups), forKey: "groups")
    }

    private func tick() {
        let now = Date()
        let key = Int(now.timeIntervalSince1970 / 60)
        guard key != lastMinute else { return }
        lastMinute = key
        let c = Calendar.current.dateComponents([.hour, .minute, .weekday], from: now)
        for g in groups {
            for s in g.schedules where s.hour == c.hour && s.minute == c.minute && s.days.contains(c.weekday!) {
                run(g, open: s.open)
            }
        }
    }

    func run(_ g: AppGroup, open: Bool) {
        for t in g.apps {
            if open {
                if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: t.bundleID) {
                    NSWorkspace.shared.openApplication(at: u, configuration: .init())
                }
            } else {
                NSRunningApplication.runningApplications(withBundleIdentifier: t.bundleID).forEach { $0.terminate() }
            }
        }
    }
}

@main struct AppGroupsApp: SwiftUI.App {
    @StateObject var store = Store()
    var body: some Scene {
        MenuBarExtra("App Groups", systemImage: "square.stack") {
            MenuContent().environmentObject(store)
        }
        Window("App Groups", id: "edit") { Editor().environmentObject(store) }
    }
}

struct MenuContent: View {
    @EnvironmentObject var store: Store
    @Environment(\.openWindow) var openWindow
    var body: some View {
        ForEach(store.groups) { g in
            Menu(g.name) {
                Button("Open all") { store.run(g, open: true) }
                Button("Close all") { store.run(g, open: false) }
            }
        }
        Divider()
        Button("Close all groups") { store.groups.forEach { store.run($0, open: false) } }
        Button("Edit…") { openWindow(id: "edit"); NSApp.activate(ignoringOtherApps: true) }
        Button("Quit") { NSApp.terminate(nil) }
    }
}

struct Editor: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationSplitView {
            List(store.groups, selection: $store.sel) { Text($0.name).tag($0.id) }
                .toolbar { Button("Add group", systemImage: "plus") { store.groups.append(AppGroup()) } }
        } detail: {
            if let i = store.groups.firstIndex(where: { $0.id == store.sel }) {
                GroupForm(g: $store.groups[i]) { store.groups.remove(at: i); store.sel = nil }
            } else {
                Text("Add or select a group")
            }
        }
        .frame(minWidth: 640, minHeight: 420)
    }
}

struct GroupForm: View {
    @EnvironmentObject var store: Store
    @Binding var g: AppGroup
    var delete: () -> Void
    let letters = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        Form {
            TextField("Name", text: $g.name)
            HStack {
                Button("Open now") { store.run(g, open: true) }
                Button("Close now") { store.run(g, open: false) }
            }
            Section("Apps") {
                ForEach(g.apps) { t in
                    HStack {
                        Text(t.name)
                        Spacer()
                        Button("Remove", systemImage: "xmark.circle") { g.apps.removeAll { $0.id == t.id } }
                            .labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
                Button("Add app…", action: pick)
            }
            Section("Schedules") {
                ForEach($g.schedules) { $s in
                    HStack {
                        Picker("", selection: $s.open) { Text("Open").tag(true); Text("Close").tag(false) }
                            .labelsHidden().frame(width: 90)
                        DatePicker("", selection: time($s), displayedComponents: .hourAndMinute).labelsHidden()
                        ForEach(1...7, id: \.self) { d in
                            Toggle(letters[d - 1], isOn: Binding(
                                get: { s.days.contains(d) },
                                set: { if $0 { s.days.insert(d) } else { s.days.remove(d) } }
                            )).toggleStyle(.button)
                        }
                        Spacer()
                        Button("Remove", systemImage: "xmark.circle") { g.schedules.removeAll { $0.id == s.id } }
                            .labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
                Button("Add schedule") { g.schedules.append(Schedule()) }
            }
            Button("Delete group", role: .destructive, action: delete)
        }
        .formStyle(.grouped)
    }

    func time(_ s: Binding<Schedule>) -> Binding<Date> {
        Binding(
            get: { Calendar.current.date(from: DateComponents(hour: s.wrappedValue.hour, minute: s.wrappedValue.minute))! },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                s.wrappedValue.hour = c.hour!; s.wrappedValue.minute = c.minute!
            }
        )
    }

    func pick() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.application]
        p.allowsMultipleSelection = true
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        guard p.runModal() == .OK else { return }
        for u in p.urls {
            guard let id = Bundle(url: u)?.bundleIdentifier, !g.apps.contains(where: { $0.bundleID == id }) else { continue }
            g.apps.append(Target(name: FileManager.default.displayName(atPath: u.path).replacingOccurrences(of: ".app", with: ""), bundleID: id))
        }
    }
}
