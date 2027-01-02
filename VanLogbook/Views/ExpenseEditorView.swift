import SwiftUI
import SwiftData

/// Add an everyday cost (expense == nil) or edit one.
struct ExpenseEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let expense: Expense?

    /// Nil while the field is empty.
    @State private var cost: Double?
    @State private var category = ExpenseCategory.groceries
    @State private var date = Date.now
    @State private var title = ""
    @State private var notes = ""
    @State private var didLoad = false
    @FocusState private var costFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Cost") {
                    HStack {
                        Text("NZ$").foregroundStyle(.secondary)
                        TextField("0", value: $cost, format: DecimalInput())
                            .keyboardType(.decimalPad)
                            .focused($costFocused)
                    }
                }

                Section {
                    Picker("Type", selection: $category) {
                        ForEach(ExpenseCategory.allCases) { c in
                            Label(c.label, systemImage: c.symbol).tag(c)
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("What was it?", text: $title)
                } footer: {
                    Text("Campsites go in the Logbook tab, and fuel or repairs in the Van tab, so nothing is counted twice.")
                }

                Section("Notes") {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(2...6)
                }
            }
            .navigationTitle(expense == nil ? "New cost" : "Edit cost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled((cost ?? 0) <= 0)
                }
            }
            .keyboardDoneButton()
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        guard let expense else {
            costFocused = true
            return
        }
        cost = expense.cost
        category = expense.category
        date = expense.date
        title = expense.title
        notes = expense.notes
    }

    private func save() {
        guard let cost, cost > 0 else { return }
        let target = expense ?? Expense()
        target.cost = cost
        target.category = category
        target.date = date
        target.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        target.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if expense == nil { context.insert(target) }
        try? context.save()
        dismiss()
    }
}
