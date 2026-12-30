import SwiftUI

/// Sheet letting users reorder and show/hide Weather Command Center dashboard cards.
public struct DashboardCustomizationView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding public var order: [DashboardModule]
    @Binding public var hidden: Set<DashboardModule>

    public init(order: Binding<[DashboardModule]>, hidden: Binding<Set<DashboardModule>>) {
        self._order = order
        self._hidden = hidden
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(order) { module in
                        HStack(spacing: 12) {
                            Image(systemName: module.sfSymbol)
                                .foregroundStyle(StormTheme.accentBlue)
                                .frame(width: 24)
                            Text(module.rawValue)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { !hidden.contains(module) },
                                set: { isVisible in
                                    if isVisible { hidden.remove(module) }
                                    else { hidden.insert(module) }
                                }
                            ))
                            .labelsHidden()
                        }
                    }
                    .onMove { indices, destination in
                        order.move(fromOffsets: indices, toOffset: destination)
                    }
                } header: {
                    Text("Drag to reorder · Toggle visibility")
                }

                Section {
                    Button("Reset Default Layout") {
                        order = DashboardModule.allCases
                        hidden = []
                    }
                    .foregroundStyle(StormTheme.accentAmber)
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Customize Dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
