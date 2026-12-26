import SwiftUI

/// A number that can be pushed up and down with a thumb, or tapped to type it.
struct NumberKey<Label: View>: View {
    var name: String
    var value: String
    var step: Double
    var change: (Double) -> Void
    var type: () -> Void
    var hint = "double tap to type it"
    @ViewBuilder var label: Label

    /// Thumb travel for one step.
    private let travel = 22.0
    @State private var counted = 0
    @GestureState private var isDragging = false

    var body: some View {
        label
            .contentShape(Rectangle())
            .onTapGesture(perform: type)
            .gesture(DragGesture(minimumDistance: 6)
                .updating($isDragging) { _, state, _ in state = true }
                .onChanged { drag in
                    let steps = Int((-drag.translation.height / travel).rounded())
                    guard steps != counted else { return }
                    change(Double(steps - counted) * step)
                    counted = steps
                })
            .onChange(of: isDragging) { _, isOn in if !isOn { counted = 0 } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityIdentifier(name)
            .accessibilityValue(value)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(hint)
            .accessibilityAdjustableAction { direction in change(direction == .increment ? step : -step) }
            .accessibilityAction(.default, type)
    }
}

/// A number on its way in from the keyboard.
struct Typing: Equatable {
    enum Field { case kg, reps }
    var field: Field
    var text: String

    func shown(_ other: Field) -> String? { field == other ? text : nil }

    /// Nil for anything that is not a plain number.
    var number: Double? { Double(text.replacing(",", with: ".")).flatMap { $0.isFinite ? $0 : nil } }
}

/// The field itself is out of sight. What is typed shows up in the big number.
struct TypingField: View {
    @Binding var typing: Typing?
    var done: (Typing) -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: Binding(get: { typing?.text ?? "" }, set: { typing?.text = String($0.prefix(6)) }))
            .keyboardType(typing?.field == .kg ? .decimalPad : .numberPad)
            .focused($isFocused)
            .frame(width: 1, height: 1)
            .opacity(0.01)
            .accessibilityLabel(typing?.field == .kg ? "weight in kg" : "reps")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("set") { if let typing { done(typing) } }
                }
            }
            .onAppear { isFocused = true }
            .onChange(of: isFocused) { _, isOn in if !isOn, let typing { done(typing) } }
    }
}
