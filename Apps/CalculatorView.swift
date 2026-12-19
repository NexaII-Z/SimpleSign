import SwiftUI

struct CalculatorView: View {
    @State private var display = "0"
    @State private var acc: Double?
    @State private var pending: String?
    @State private var fresh = true

    private let rows: [[String]] = [
        ["AC", "±", "%", "÷"],
        ["7", "8", "9", "×"],
        ["4", "5", "6", "−"],
        ["1", "2", "3", "+"],
        ["0", ".", "="]
    ]

    var body: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            Text(display)
                .font(.system(size: 52, weight: .light, design: .rounded))
                .minimumScaleFactor(0.4).lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 12)
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(rows, id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { b in
                            key(b).gridCellColumns(b == "0" ? 2 : 1)
                        }
                    }
                }
            }
            .padding(10)
            .frame(maxHeight: .infinity)
        }
        .background(Color(.secondarySystemBackground))
    }

    private func key(_ b: String) -> some View {
        let isOp = ["÷", "×", "−", "+", "="].contains(b)
        let isFn = ["AC", "±", "%"].contains(b)
        return Button { tap(b) } label: {
            Text(b)
                .font(.system(size: 22, weight: .medium))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(isOp ? Color.white : Color.primary)
                .background(isOp ? Color.orange : (isFn ? Color(.systemGray3) : Color(.systemGray5)), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func tap(_ b: String) {
        switch b {
        case "AC": display = "0"; acc = nil; pending = nil; fresh = true
        case "±": if let v = Double(display) { display = format(-v) }
        case "%": if let v = Double(display) { display = format(v / 100) }
        case "÷", "×", "−", "+": operate(b)
        case "=": equals()
        case ".":
            if fresh { display = "0."; fresh = false } else if !display.contains(".") { display += "." }
        default:
            if fresh || display == "0" { display = b; fresh = false } else if display.count < 15 { display += b }
        }
    }

    private func operate(_ op: String) {
        let v = Double(display) ?? 0
        if let a = acc, let p = pending, !fresh {
            let r = apply(a, p, v)
            acc = r.isFinite ? r : nil
            display = format(r)
        } else if acc == nil || pending == nil {
            acc = v
        }
        pending = op
        fresh = true
    }

    private func equals() {
        guard let a = acc, let p = pending else { return }
        let r = apply(a, p, Double(display) ?? 0)
        display = format(r)
        acc = nil; pending = nil; fresh = true
    }

    private func apply(_ a: Double, _ op: String, _ b: Double) -> Double {
        switch op {
        case "+": return a + b
        case "−": return a - b
        case "×": return a * b
        default: return b == 0 ? .nan : a / b
        }
    }

    private func format(_ v: Double) -> String {
        guard v.isFinite else { return "Error" }
        return String(format: "%.10g", v)
    }
}
