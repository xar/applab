// order: 70
// name: TipCalculator
// blurb: Type a bill, drag the tip, split it -- a small app you could actually ship, with the currency formatting written by hand.
// teaches: TextField, Slider, Stepper, computed properties, defensive parsing, .background + .cornerRadius
import SwiftUI

struct ContentView: View {
    @State private var billText = ""
    @State private var tipPercent: Double = 18
    @State private var partySize = 2

    private let presets = [10, 15, 18, 20, 25]

    // MARK: - Maths
    //
    // A TextField hands back whatever the user typed, so everything downstream
    // has to survive "", "abc" and "12.5.5". Keeping the parse in one optional
    // means the views never have to reason about NaN.

    private var bill: Double? {
        let cleaned = billText.filter { $0.isNumber || $0 == "." }
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return min(max(value, 0), 1_000_000)
    }

    private var tip: Double { (bill ?? 0) * tipPercent / 100 }
    private var total: Double { (bill ?? 0) + tip }
    private var perPerson: Double { total / Double(max(1, partySize)) }

    var body: some View {
        VStack(spacing: 20) {
            header
            billField
            tipSection
            partySection
            Spacer(minLength: 0)
            resultPanel
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(red: 0.95, green: 0.95, blue: 0.97))
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Tip").font(.largeTitle).bold()
            Spacer()
            Label("split \(partySize)", systemImage: "person")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Inputs

    private var billField: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                Text("BILL").font(.caption2).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text("$")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(bill == nil ? .secondary : .primary)
                    TextField("0.00", text: $billText)
                        .font(.system(size: 34, weight: .bold))
                }
                // Say what is wrong instead of quietly rendering $0.00.
                if bill == nil && !billText.isEmpty {
                    Text("That isn't a number I can read.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var tipSection: some View {
        card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("TIP").font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(tipPercent.rounded()))%").font(.headline)
                }
                Slider(value: $tipPercent, in: 0...30)
                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { percent in
                        presetChip(percent)
                    }
                }
            }
        }
    }

    private func presetChip(_ percent: Int) -> some View {
        let selected = Int(tipPercent.rounded()) == percent
        return Text("\(percent)%")
            .font(.subheadline)
            .foregroundStyle(selected ? .white : .blue)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(selected ? Color.blue : Color(red: 0.90, green: 0.94, blue: 1.0))
            .clipShape(Capsule())
            .onTapGesture { tipPercent = Double(percent) }
    }

    private var partySection: some View {
        card {
            Stepper("Split \(partySize) way\(partySize == 1 ? "" : "s")",
                    value: $partySize, in: 1...20)
                .font(.body)
        }
    }

    // MARK: - Result

    private var resultPanel: some View {
        VStack(spacing: 0) {
            Text("EACH PERSON PAYS")
                .font(.caption2)
                .foregroundStyle(.white)
                .opacity(0.7)
            Text(money(perPerson))
                .font(.system(size: 52, weight: .bold))
                .foregroundStyle(.white)
                .padding(.top, 2)

            Divider().padding(.vertical, 16)

            HStack(spacing: 0) {
                figure("Tip", money(tip))
                figure("Total", money(total))
                figure("Bill", bill == nil ? "--" : money(bill ?? 0))
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.blue)
        .cornerRadius(28)
    }

    private func figure(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption2).foregroundStyle(.white).opacity(0.7)
            Text(value).font(.headline).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
            .cornerRadius(16)
    }

    // MARK: - Currency, by hand
    //
    // String(format:) lives in Foundation, which this shim does not import.
    // Going via whole cents also dodges the usual binary-floating-point
    // surprise where 0.1 + 0.2 prints as 0.30000000000000004.

    private func money(_ value: Double) -> String {
        guard value.isFinite else { return "$0.00" }
        let cents = Int((min(max(value, 0), 100_000_000) * 100).rounded())
        let frac = cents % 100
        return "$" + grouped(cents / 100) + "." + (frac < 10 ? "0" : "") + "\(frac)"
    }

    private func grouped(_ whole: Int) -> String {
        let digits = Array("\(whole)")
        var out = ""
        for (i, digit) in digits.enumerated() {
            if i > 0 && (digits.count - i) % 3 == 0 { out.append(",") }
            out.append(digit)
        }
        return out
    }
}
