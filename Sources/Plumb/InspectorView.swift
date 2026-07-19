import SwiftUI

struct InspectorView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if let payload = state.selected {
                SelectedInspector(payload: payload)
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var placeholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "scope")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.tertiary)
            Text("Nothing selected")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("Press ⌘P (or the Pick button),\nthen click any element on the page.")
                .font(.callout)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

struct SelectedInspector: View {
    @EnvironmentObject var state: AppState
    let payload: ElementPayload

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                selectorChip
                breadcrumb
                Divider()
                layoutSection
                Divider()
                typeSection
                Divider()
                surfaceSection
                Divider()
                addSection
                resetSection
            }
            .padding(12)
        }
    }

    // MARK: - Value plumbing

    /// Effective value for an editor: the Plumb edit sheet wins, then the
    /// element's inline style, then the computed style from the page.
    private func raw(read: String, write: String) -> String {
        state.value(for: payload.selector, write)
            ?? payload.inline[write]
            ?? payload.styles[read]
            ?? ""
    }

    private func text(_ prop: String) -> Binding<String> {
        text(read: prop, write: prop)
    }

    private func text(read: String, write: String) -> Binding<String> {
        Binding(
            get: { raw(read: read, write: write) },
            set: { state.setProperty(write, to: $0, for: payload.selector) }
        )
    }

    private func number(_ prop: String, unit: String = "px") -> Binding<Double> {
        number(read: prop, write: prop, unit: unit)
    }

    private func number(read: String, write: String, unit: String = "px") -> Binding<Double> {
        Binding(
            get: { cssNumber(raw(read: read, write: write)) },
            set: { state.setProperty(write, to: cssLength($0, unit: unit), for: payload.selector) }
        )
    }

    private func color(read: String, write: String) -> Binding<Color> {
        Binding(
            get: { CSSColor.parse(raw(read: read, write: write)) ?? .black },
            set: { state.setProperty(write, to: CSSColor.format($0), for: payload.selector) }
        )
    }

    private var textAlign: Binding<String> {
        Binding(
            get: {
                let v = raw(read: "text-align", write: "text-align")
                if v == "start" { return "left" }
                if v == "end" { return "right" }
                return v
            },
            set: { state.setProperty("text-align", to: $0, for: payload.selector) }
        )
    }

    private var opacity: Binding<Double> {
        Binding(
            get: { cssNumber(raw(read: "opacity", write: "opacity")) },
            set: {
                var s = String(format: "%.2f", $0)
                while s.hasSuffix("0") { s.removeLast() }
                if s.hasSuffix(".") { s.removeLast() }
                state.setProperty("opacity", to: s, for: payload.selector)
            }
        )
    }

    private var isFlexOrGrid: Bool {
        let d = raw(read: "display", write: "display")
        return d.contains("flex") || d.contains("grid")
    }

    // MARK: - Header

    private var selectorChip: some View {
        HStack(alignment: .top, spacing: 6) {
            Text(payload.selector)
                .font(.caption.monospaced())
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
            Spacer(minLength: 4)
            Button {
                state.copyToClipboard(payload.selector)
                state.showBanner("Selector copied")
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
            .help("Copy selector")
        }
        .padding(7)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(0.12)))
    }

    private var breadcrumb: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 3) {
                    ForEach(Array(payload.ancestors.enumerated()), id: \.offset) { index, crumb in
                        if index > 0 {
                            Image(systemName: "chevron.compact.right")
                                .font(.system(size: 9))
                                .foregroundStyle(.quaternary)
                        }
                        Button {
                            state.selectAncestor(crumb.selector)
                        } label: {
                            Text(crumb.shortLabel)
                                .font(.caption.monospaced())
                                .foregroundStyle(index == payload.ancestors.count - 1
                                                 ? Color.accentColor : Color.secondary)
                        }
                        .buttonStyle(.plain)
                        .id(index)
                        .help(crumb.selector)
                    }
                }
            }
            .onAppear { proxy.scrollTo(payload.ancestors.count - 1, anchor: .trailing) }
            .onChange(of: payload) {
                proxy.scrollTo(payload.ancestors.count - 1, anchor: .trailing)
            }
        }
    }

    // MARK: - Sections

    private var layoutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("Layout")
            MenuRow(label: "Display", value: text("display"),
                    options: ["block", "inline", "inline-block", "flex", "inline-flex", "grid", "none"])
            MenuRow(label: "Position", value: text("position"),
                    options: ["static", "relative", "absolute", "fixed", "sticky"])
            TextRow(label: "Width", value: text("width"))
            TextRow(label: "Height", value: text("height"))
            QuadRow(title: "Margin", base: "margin", payload: payload)
            QuadRow(title: "Padding", base: "padding", payload: payload)
            if isFlexOrGrid {
                NumberRow(label: "Gap", value: number(read: "row-gap", write: "gap"))
                MenuRow(label: "Direction", value: text("flex-direction"),
                        options: ["row", "row-reverse", "column", "column-reverse"])
                MenuRow(label: "Justify", value: text("justify-content"),
                        options: ["normal", "flex-start", "center", "flex-end",
                                  "space-between", "space-around", "space-evenly"])
                MenuRow(label: "Align", value: text("align-items"),
                        options: ["normal", "stretch", "flex-start", "center", "flex-end", "baseline"])
            }
        }
    }

    private var typeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("Type")
            TextRow(label: "Font", value: text("font-family"))
            NumberRow(label: "Size", value: number("font-size"), range: 1...400)
            SegmentRow(label: "Weight", value: text("font-weight"),
                       options: ["300", "400", "500", "600", "700"])
            TextRow(label: "Line height", value: text("line-height"))
            NumberRow(label: "Spacing", value: number("letter-spacing"),
                      range: -20...100, step: 0.1)
            ColorRow(label: "Color",
                     color: color(read: "color", write: "color"),
                     cssValue: raw(read: "color", write: "color"))
            SegmentRow(label: "Align", value: textAlign,
                       options: ["left", "center", "right", "justify"],
                       icons: ["left": "text.alignleft",
                               "center": "text.aligncenter",
                               "right": "text.alignright",
                               "justify": "text.justify"])
        }
    }

    private var surfaceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("Surface")
            ColorRow(label: "Background",
                     color: color(read: "background-color", write: "background-color"),
                     cssValue: raw(read: "background-color", write: "background-color"))
            NumberRow(label: "Border",
                      value: number(read: "border-top-width", write: "border-width"),
                      range: 0...80)
            MenuRow(label: "Style",
                    value: text(read: "border-top-style", write: "border-style"),
                    options: ["none", "solid", "dashed", "dotted", "double"])
            ColorRow(label: "Border color",
                     color: color(read: "border-top-color", write: "border-color"),
                     cssValue: raw(read: "border-top-color", write: "border-color"))
            NumberRow(label: "Radius",
                      value: number(read: "border-top-left-radius", write: "border-radius"),
                      range: 0...500)
            TextRow(label: "Shadow", value: text("box-shadow"))
            HStack {
                Text("Opacity")
                    .frame(width: 92, alignment: .leading)
                    .foregroundStyle(.secondary)
                Slider(value: opacity, in: 0...1)
                Text("\(Int((opacity.wrappedValue * 100).rounded()))%")
                    .font(.caption.monospaced())
                    .foregroundStyle(.tertiary)
                    .frame(width: 36, alignment: .trailing)
            }
            .font(.callout)
        }
    }

    private var addSection: some View {
        AddPropertyRow(selector: payload.selector)
    }

    private var resetSection: some View {
        HStack {
            let changed = state.rule(for: payload.selector)?.properties.count ?? 0
            Text(changed == 0 ? "No edits on this element"
                              : "\(changed) propert\(changed == 1 ? "y" : "ies") edited")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
            Button("Reset Element", role: .destructive) {
                state.resetElement(payload.selector)
            }
            .disabled(changed == 0)
        }
        .padding(.top, 2)
    }
}

// MARK: - Row primitives

struct SectionHeader: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title.uppercased())
            .font(.caption2.weight(.semibold))
            .kerning(0.6)
            .foregroundStyle(.secondary)
    }
}

struct TextRow: View {
    let label: String
    @Binding var value: String

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 92, alignment: .leading)
                .foregroundStyle(.secondary)
            TextField("", text: $value)
                .textFieldStyle(.roundedBorder)
                .font(.callout.monospaced())
        }
        .font(.callout)
    }
}

struct NumberRow: View {
    let label: String
    @Binding var value: Double
    var range: ClosedRange<Double> = -2000...5000
    var step: Double = 1
    var unit: String = "px"

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .frame(width: 92, alignment: .leading)
                .foregroundStyle(.secondary)
            TextField("", value: $value, format: .number)
                .textFieldStyle(.roundedBorder)
                .font(.callout.monospaced())
                .multilineTextAlignment(.trailing)
                .frame(width: 64)
            Stepper("", value: $value, in: range, step: step)
                .labelsHidden()
            Text(unit)
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer(minLength: 0)
        }
        .font(.callout)
    }
}

struct MenuRow: View {
    let label: String
    @Binding var value: String
    let options: [String]

    private var allOptions: [String] {
        options.contains(value) || value.isEmpty ? options : options + [value]
    }

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 92, alignment: .leading)
                .foregroundStyle(.secondary)
            Picker("", selection: $value) {
                ForEach(allOptions, id: \.self) { opt in
                    Text(opt).tag(opt)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
        }
        .font(.callout)
    }
}

struct SegmentRow: View {
    let label: String
    @Binding var value: String
    let options: [String]
    var icons: [String: String] = [:]

    private var allOptions: [String] {
        options.contains(value) || value.isEmpty ? options : options + [value]
    }

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 92, alignment: .leading)
                .foregroundStyle(.secondary)
            Picker("", selection: $value) {
                ForEach(allOptions, id: \.self) { opt in
                    if let icon = icons[opt] {
                        Image(systemName: icon).tag(opt)
                    } else {
                        Text(opt).tag(opt)
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        .font(.callout)
    }
}

struct ColorRow: View {
    let label: String
    @Binding var color: Color
    let cssValue: String

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 92, alignment: .leading)
                .foregroundStyle(.secondary)
            ColorPicker("", selection: $color, supportsOpacity: true)
                .labelsHidden()
            Text(cssValue)
                .font(.caption.monospaced())
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
        .font(.callout)
    }
}

/// Linked four-value editor for margin/padding.
struct QuadRow: View {
    @EnvironmentObject var state: AppState
    let title: String
    let base: String            // "margin" | "padding"
    let payload: ElementPayload
    @State private var linked = false

    private static let sides = ["top", "right", "bottom", "left"]

    private func current(_ side: String) -> Double {
        let prop = "\(base)-\(side)"
        let value = state.value(for: payload.selector, prop)
            ?? payload.inline[prop]
            ?? payload.styles[prop]
            ?? "0px"
        return cssNumber(value)
    }

    private func binding(_ side: String) -> Binding<Double> {
        Binding(
            get: { current(side) },
            set: { v in
                let value = cssLength(v)
                if linked {
                    state.setProperties(
                        Self.sides.map { ("\(base)-\($0)", value) },
                        coalesceKey: "\(payload.selector)|\(base)-all",
                        for: payload.selector
                    )
                } else {
                    state.setProperty("\(base)-\(side)", to: value, for: payload.selector)
                }
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    linked.toggle()
                } label: {
                    Image(systemName: linked ? "link" : "link.badge.plus")
                        .font(.caption)
                        .foregroundStyle(linked ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.borderless)
                .help(linked ? "Editing one side sets all four" : "Link all four sides")
            }
            HStack(spacing: 6) {
                ForEach(Self.sides, id: \.self) { side in
                    VStack(spacing: 2) {
                        TextField("", value: binding(side), format: .number)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption.monospaced())
                            .multilineTextAlignment(.center)
                        Text(String(side.prefix(1)).uppercased())
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(.quaternary)
                    }
                }
            }
        }
    }
}

struct AddPropertyRow: View {
    @EnvironmentObject var state: AppState
    let selector: String
    @State private var name = ""
    @State private var value = ""

    private var canAdd: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !value.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionHeader("Add Property")
            HStack(spacing: 6) {
                TextField("property", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .font(.callout.monospaced())
                    .frame(width: 110)
                TextField("value", text: $value)
                    .textFieldStyle(.roundedBorder)
                    .font(.callout.monospaced())
                    .onSubmit { add() }
                Button {
                    add()
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
                .buttonStyle(.borderless)
                .disabled(!canAdd)
            }
        }
    }

    private func add() {
        guard canAdd else { return }
        state.setProperty(
            name.trimmingCharacters(in: .whitespaces).lowercased(),
            to: value.trimmingCharacters(in: .whitespaces),
            for: selector
        )
        name = ""
        value = ""
    }
}
