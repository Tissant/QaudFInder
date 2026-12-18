//
//  InfoWindow.swift
//  QuadFinder — 정보 창 열고 닫기 (1.3.0)
//  같은 항목에 ⌘I를 또 누르면 새 창 대신 열려 있는 창을 앞으로 가져옵니다.
//  창을 닫으면 폴더 용량 계산도 멈춥니다.
//

import AppKit
import SwiftUI

// esc로도 닫히는 창
private final class InfoNSWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) { close() }
}

@MainActor
final class InfoWindows: NSObject, NSWindowDelegate {
    static let shared = InfoWindows()
    private var open: [String: (window: NSWindow, model: InfoModel)] = [:]

    private func key(_ urls: [URL]) -> String {
        urls.map { $0.standardizedFileURL.path }.sorted().joined(separator: "\n")
    }

    func show(urls: [URL]) {
        guard !urls.isEmpty else { return }
        let k = key(urls)
        if let existing = open[k] {
            existing.window.makeKeyAndOrderFront(nil)
            return
        }
        let model = InfoModel(urls: urls)
        let window = InfoNSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 300),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false)
        window.title = "\(model.title) 정보"
        window.isReleasedWhenClosed = false
        let hosting = NSHostingController(rootView: InfoView(model: model))
        window.contentViewController = hosting
        window.setContentSize(hosting.view.fittingSize)      // 내용이 잘리지 않게 창 크기를 내용에 맞춤
        window.delegate = self
        window.identifier = NSUserInterfaceItemIdentifier(k)
        if let last = open.values.first?.window {
            window.setFrameTopLeftPoint(window.cascadeTopLeft(from: NSPoint(x: last.frame.minX, y: last.frame.maxY)))
        } else {
            window.center()
        }
        open[k] = (window, model)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let k = window.identifier?.rawValue,
              let entry = open.removeValue(forKey: k) else { return }
        entry.model.cancel()
    }
}
