import AppKit

@MainActor
enum Paster {
    /// Pastes into the app you're using, then puts your old clipboard back.
    /// Returns false if it could only copy (no Accessibility permission).
    static func paste(_ text: String) -> Bool {
        let pb = NSPasteboard.general
        guard AXIsProcessTrusted() else { copy(text); return false }
        let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
            let c = NSPasteboardItem()
            for t in item.types { if let d = item.data(forType: t) { c.setData(d, forType: t) } }
            return c
        }
        pb.clearContents()
        pb.setString(text, forType: .string)
        // Asks clipboard history apps not to store this.
        pb.setData(Data(), forType: .init("org.nspasteboard.TransientType"))
        let mark = pb.changeCount
        let src = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: down)
            e?.flags = .maskCommand
            e?.post(tap: .cghidEventTap)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            guard pb.changeCount == mark else { return } // you copied something else meanwhile
            pb.clearContents()
            if !saved.isEmpty { pb.writeObjects(saved) }
        }
        return true
    }
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
