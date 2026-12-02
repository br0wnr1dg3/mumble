import AppKit
import SwiftUI

@MainActor
final class OverlayModel: ObservableObject {
    enum Mode: Equatable { case recording, working, message(String) }
    @Published var mode: Mode = .recording
    @Published var levels = [Float](repeating: 0, count: 14)
    func push(_ l: Float) { levels.removeFirst(); levels.append(l) }
}

struct OverlayView: View {
    @ObservedObject var model: OverlayModel
    var body: some View {
        HStack(spacing: 8) {
            switch model.mode {
            case .recording:
                Circle().fill(.red).frame(width: 8, height: 8)
                HStack(spacing: 3) {
                    ForEach(model.levels.indices, id: \.self) { i in
                        Capsule().fill(.white).frame(width: 3, height: 4 + 18 * CGFloat(model.levels[i]))
                    }
                }
                .animation(.easeOut(duration: 0.08), value: model.levels)
            case .working:
                ProgressView().controlSize(.small).colorScheme(.dark)
                Text("Cleaning up").foregroundStyle(.white)
            case .message(let m):
                Text(m).foregroundStyle(.white)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 16).frame(height: 38)
        .background(Capsule().fill(.black.opacity(0.88)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.15)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@MainActor
final class Overlay {
    let model = OverlayModel()
    private var generation = 0
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: .init(x: 0, y: 0, width: 520, height: 50),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        p.contentView = NSHostingView(rootView: OverlayView(model: model))
        return p
    }()

    func show(_ mode: OverlayModel.Mode) {
        generation += 1
        if mode == .recording { model.levels = model.levels.map { _ in 0 } }
        model.mode = mode
        let mouse = NSEvent.mouseLocation
        if let s = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main {
            panel.setFrameOrigin(.init(x: s.visibleFrame.midX - 260, y: s.visibleFrame.minY + 24))
        }
        panel.orderFrontRegardless()
        if case .message = mode {
            let g = generation
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { if self.generation == g { self.hide() } }
        }
    }
    func hide() { generation += 1; panel.orderOut(nil) }
}
