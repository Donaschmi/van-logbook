import SwiftUI
import SwiftData

struct EveningReminderView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(EveningReminder.enabledKey) private var enabled = false
    @AppStorage(EveningReminder.minutesKey) private var minutes = EveningReminder.defaultMinutes
    @State private var denied = false

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(byAdding: .minute, value: minutes, to: Calendar.current.startOfDay(for: .now)) ?? .now },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                minutes = (c.hour ?? 20) * 60 + (c.minute ?? 0)
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Remind me every evening", isOn: $enabled)
                    if enabled {
                        DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    Text("A notification to log tonight's spot. Nights you've already logged are skipped.")
                }
                if denied {
                    Section {
                        Text("Notifications are off for Van Logbook. Turn them on in Settings › Notifications › Van Logbook.")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Evening reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onChange(of: enabled) { _, on in
                Task {
                    if on { denied = !(await EveningReminder.requestPermission()) }
                    await EveningReminder.reschedule(container: context.container)
                }
            }
            .onChange(of: minutes) { _, _ in
                Task { await EveningReminder.reschedule(container: context.container) }
            }
        }
        .presentationDetents([.medium])
    }
}
