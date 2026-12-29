import SwiftUI
import Foundation

struct UIKitTool: View {
    @State private var isEnabled = false
    @State private var isLoading = true
    @State private var status: String?
    @State private var showingError = false

    private let preferencePath = "/var/mobile/Library/Preferences/ManagedPreferencesDomain/mobile/com.apple.UIKit.plist"
    private let preferenceKey = "UIScreenIsCapturedValue"

    var body: some View {
        Form {
            Section {
                Toggle("Disable screen recording detection", isOn: $isEnabled)
                    .disabled(isLoading)
                    .onChange(of: isEnabled) { _, value in
                        apply(value)
                    }
            } footer: {
                Text("Writes the UIKit managed preference UIScreenIsCapturedValue. Changes may require restarting affected apps or respringing.")
            }

            if let status {
                Section {
                    Text(status)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("UIKit")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            loadState()
        }
        .alert("UIKit preference error", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(status ?? "An unknown error occurred.")
        }
    }

    private func loadState() {
        isLoading = true
        defer { isLoading = false }

        do {
            try Hotd0g.grant(preferencePath)
            guard let data = try Hotd0g.readOptional(preferencePath) else {
                isEnabled = false
                return
            }
            let object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            let dictionary = object as? [String: Any] ?? [:]
            isEnabled = (dictionary[preferenceKey] as? Bool) == false
        } catch {
            status = error.localizedDescription
            showingError = true
        }
    }

    private func apply(_ enabled: Bool) {
        isLoading = true
        defer { isLoading = false }

        do {
            try Hotd0g.grant(preferencePath)
            let url = URL(fileURLWithPath: preferencePath)
            var dictionary: [String: Any] = [:]

            if let data = try Hotd0g.readOptional(preferencePath) {
                let object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
                dictionary = object as? [String: Any] ?? [:]
            }

            if enabled {
                dictionary[preferenceKey] = false
            } else {
                dictionary.removeValue(forKey: preferenceKey)
            }

            let data = try PropertyListSerialization.data(fromPropertyList: dictionary, format: .xml, options: 0)
            try data.write(to: url, options: .atomic)

            if let verifyData = try Hotd0g.readOptional(preferencePath) {
                let object = try PropertyListSerialization.propertyList(from: verifyData, options: [], format: nil)
                let verified = (object as? [String: Any])?[preferenceKey] as? Bool
                guard enabled ? verified == false : verified == nil else {
                    throw NSError(domain: "UIKitTool", code: 1, userInfo: [NSLocalizedDescriptionKey: "The preference write could not be verified."])
                }
            } else if enabled {
                throw NSError(domain: "UIKitTool", code: 2, userInfo: [NSLocalizedDescriptionKey: "The preference file could not be read after writing."])
            }

            status = enabled ? "Screen recording detection preference disabled." : "The UIKit preference was removed."
        } catch {
            isEnabled = !enabled
            status = error.localizedDescription
            showingError = true
        }
    }
}
