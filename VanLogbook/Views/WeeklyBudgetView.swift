import SwiftUI

/// What is left of the budget for the current week.
struct WeeklyBudgetCard: View {
    let budget: Double
    let spent: Double
    let onEdit: () -> Void

    private var left: Double { budget - spent }

    /// Days until the week ends, today included.
    private var daysLeft: Int {
        let calendar = Calendar.current
        guard let end = calendar.dateInterval(of: .weekOfYear, for: .now)?.end else { return 1 }
        return max(1, calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: end).day ?? 1)
    }

    var body: some View {
        Button(action: onEdit) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("This week").font(.headline)
                    Spacer()
                    Text("\(nzd(spent)) of \(nzd(budget))").font(.subheadline.monospacedDigit())
                }
                ProgressView(value: min(max(spent, 0), budget), total: budget)
                    .tint(left < 0 ? .red : .green)
                Group {
                    if left < 0 {
                        Text("\(nzd(-left)) over budget.")
                    } else {
                        Text("\(nzd(left)) left, about \(nzd(left / Double(daysLeft))) a day.")
                    }
                }
                .font(.footnote)
                .foregroundStyle(left < 0 ? .red : .secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Changes the weekly budget")
    }

    private func nzd(_ value: Double) -> String { value.formatted(.currency(code: "NZD")) }
}

struct WeeklyBudgetEditor: View {
    /// 0 means no budget.
    @AppStorage("weeklyBudget") private var budget = 0.0
    @Environment(\.dismiss) private var dismiss
    @State private var amount: Double?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("NZ$").foregroundStyle(.secondary)
                        TextField("0", value: $amount, format: DecimalInput())
                            .keyboardType(.decimalPad)
                            .focused($focused)
                    }
                    if budget > 0 {
                        Button("Remove the budget", role: .destructive) {
                            budget = 0
                            dismiss()
                        }
                    }
                } footer: {
                    Text("Counts everything you log for the week: nights, the van and everyday costs.")
                }
            }
            .navigationTitle("Weekly budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        budget = amount ?? 0
                        dismiss()
                    }
                    .disabled((amount ?? 0) <= 0)
                }
            }
            .onAppear {
                amount = budget > 0 ? budget : nil
                focused = true
            }
        }
        .presentationDetents([.medium])
    }
}
