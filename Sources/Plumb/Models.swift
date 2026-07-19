import Foundation

/// The payload the injected page script posts when an element is selected.
struct ElementPayload: Codable, Equatable {
    struct Rect: Codable, Equatable {
        var x: Double
        var y: Double
        var width: Double
        var height: Double
    }

    struct Crumb: Codable, Equatable, Hashable {
        var tag: String
        var id: String
        var classes: [String]
        var selector: String

        var shortLabel: String {
            if !id.isEmpty { return "\(tag)#\(id)" }
            if let c = classes.first { return "\(tag).\(c)" }
            return tag
        }
    }

    var tag: String
    var id: String
    var classes: [String]
    var selector: String
    var rect: Rect
    var styles: [String: String]   // computed styles for the interesting set
    var inline: [String: String]   // the element's own style="" declarations
    var ancestors: [Crumb]         // html → … → element

    var displayName: String {
        var s = tag
        if !id.isEmpty { s += "#\(id)" }
        for c in classes.prefix(2) { s += ".\(c)" }
        return s
    }
}

/// Envelope for every message crossing the JS → native bridge.
struct PlumbMessage: Codable {
    var type: String
    var payload: ElementPayload?
    var picking: Bool?
}

// MARK: - Edit model

struct CSSProperty: Equatable, Identifiable {
    var name: String
    var value: String
    var id: String { name }
}

struct CSSRule: Equatable, Identifiable {
    var selector: String
    var properties: [CSSProperty]
    var id: String { selector }

    /// Clean CSS for the clipboard; `important` variant drives the in-page sheet
    /// so edits win over the site's own rules regardless of specificity.
    func cssText(important: Bool) -> String {
        var lines = ["\(selector) {"]
        for p in properties {
            lines.append("  \(p.name): \(p.value)\(important ? " !important" : "");")
        }
        lines.append("}")
        return lines.joined(separator: "\n")
    }
}

struct EditChange: Equatable {
    var selector: String
    var property: String
    var old: String?   // nil = property did not exist in the edit sheet before
    var new: String?   // nil = property removed
}

struct EditOp: Equatable {
    var key: String?   // coalescing key (e.g. "selector|property") so drags/typing collapse to one undo step
    var changes: [EditChange]
}
