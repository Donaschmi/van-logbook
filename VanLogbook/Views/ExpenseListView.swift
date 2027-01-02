import SwiftUI
import SwiftData

/// Every everyday cost, newest first, to check, correct or delete.
struct ExpenseListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var showingNew = false
    @State private var editing: Expense?
    @State private var deleting: Expense?

    var body: some View {
        List {
            ForEach(expenses) { expense in
                Button { editing = expense } label: { ExpenseRow(expense: expense) }
                    .foregroundStyle(.primary)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        // Not the destructive role: it would take the row away before the answer.
                        Button("Delete") { deleting = expense }.tint(.red)
                    }
            }
        }
        .overlay {
            if expenses.isEmpty {
                ContentUnavailableView("No everyday costs yet", systemImage: "cart")
            }
        }
        .navigationTitle("Everyday costs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button { showingNew = true } label: { Label("Add a cost", systemImage: "plus") }
        }
        .alert("Delete this entry?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { item in
            Button("Delete", role: .destructive) { delete(item) }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text("\(item.displayTitle), \(item.date.formatted(.dateTime.day().month())). You can't undo this.")
        }
        .sheet(isPresented: $showingNew) { ExpenseEditorView(expense: nil) }
        .sheet(item: $editing) { ExpenseEditorView(expense: $0) }
    }

    private func delete(_ expense: Expense) {
        context.delete(expense)
        try? context.save()
    }
}

private struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: expense.category.symbol)
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(.teal, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.displayTitle).font(.body).lineLimit(1)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(expense.cost.formatted(.currency(code: "NZD")))
                .font(.subheadline.monospacedDigit())
        }
    }

    private var subtitle: String {
        let day = expense.date.formatted(.dateTime.day().month())
        return expense.title.isEmpty ? day : "\(day) · \(expense.category.label)"
    }
}
