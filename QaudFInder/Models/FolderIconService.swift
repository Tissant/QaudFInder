//
//  FolderIconService.swift
//  QuadFinder — 폴더 아이콘 바꾸기: 검사·그리기·적용·되돌리기 (1.4.0)
//
//  macOS 공식 함수 NSWorkspace.setIcon(_:forFile:)만 씁니다(Finder 「정보 가져오기」에서 아이콘 붙여넣기와 같은 방식).
//  이 함수가 폴더 안에 보이지 않는 `Icon` 파일을 만들고 폴더에 「사용자 아이콘」 표시를 남깁니다.
//  되돌리기도 같은 함수에 nil을 넘기는 것이고, 파일을 직접 지우는 코드는 없습니다.
//  경로·파일 이름은 로그로 남기지 않습니다.
//

import AppKit
import Combine

// MARK: - 폴더 아이콘이 바뀌었음을 목록에 알리는 도장
// FileItem에 이 값을 넣어 두면, 아이콘만 바뀌어도 목록이 「바뀌었다」고 보고 다시 그립니다.

final class IconStamps: @unchecked Sendable {
    static let shared = IconStamps()
    private let lock = NSLock()
    private var table: [String: Int] = [:]
    private var counter = 0

    func value(for url: URL) -> Int {
        lock.lock(); defer { lock.unlock() }
        return table[url.standardizedFileURL.path] ?? 0
    }

    func bump(_ url: URL) {
        lock.lock(); defer { lock.unlock() }
        counter += 1
        table[url.standardizedFileURL.path] = counter
    }
}

// MARK: - 그리기

enum FolderIconRenderer {
    // 아이콘 한 변 최대 픽셀 (폴더 안 숨은 파일 크기를 줄이려고 1024로 제한)
    static let maxSide = 1024

    /// 「색상」: 폴더 모양만, 색만 바꿈
    static func folderIcon(color: FolderIconColor, side: Int = 1024) -> NSImage {
        bitmap(side: side) {
            let s = CGFloat(side)
            let size = s * 0.875                                  // 가장자리 여백
            let rect = NSRect(x: (s - size) / 2, y: (s - size * 0.9) / 2, width: size, height: size)
            drawFolder(in: rect, color: color.nsColor)
        }
    }

    /// 「아이콘」: 폴더 모양 없이 기호만 고른 색으로. 목록 보기의 작은 크기에서도 보이게 크게 그림.
    static func glyphIcon(color: FolderIconColor, symbol: String, weight: PhosphorWeight, side: Int = 1024) -> NSImage {
        bitmap(side: side) {
            let s = CGFloat(side)
            let g = s * 0.88
            drawGlyph(symbol, weight: weight, in: NSRect(x: (s - g) / 2, y: (s - g) / 2, width: g, height: g), color: color.nsColor)
        }
    }

    private static func drawFolder(in r: NSRect, color: NSColor) {
        let radius = r.height * 0.09
        let body = NSBezierPath(roundedRect: NSRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.78),
                                xRadius: radius, yRadius: radius)
        let tab = NSBezierPath(roundedRect: NSRect(x: r.minX, y: r.minY + r.height * 0.6,
                                                   width: r.width * 0.42, height: r.height * 0.3),
                               xRadius: radius * 0.7, yRadius: radius * 0.7)
        (color.blended(withFraction: 0.2, of: .black) ?? color).setFill()    // 탭은 조금 어둡게
        tab.fill()
        color.setFill()
        body.fill()
    }

    private static func drawGlyph(_ name: String, weight: PhosphorWeight, in r: NSRect, color: NSColor) {
        guard let svg = PhosphorData.svg(name, weight), let image = NSImage(data: Data(svg.utf8)) else { return }
        let tinted = NSImage(size: r.size, flipped: false) { rr in
            image.draw(in: rr)
            color.setFill()
            rr.fill(using: .sourceIn)                                         // 그림 모양 그대로 그 색으로
            return true
        }
        tinted.draw(in: r)
    }

    /// 정사각형이 아니면 자르지 않고 가운데에 두고 남는 곳은 투명하게. 큰 이미지는 1024px로 줄임(작은 것은 키우지 않음).
    static func fitted(_ image: NSImage) -> NSImage {
        let pixels = pixelSize(of: image)
        guard pixels.width > 0, pixels.height > 0 else { return image }
        let side = Int(min(max(pixels.width, pixels.height), CGFloat(maxSide)).rounded(.up))
        let scale = min(1, CGFloat(side) / max(pixels.width, pixels.height))
        let w = pixels.width * scale, h = pixels.height * scale
        return bitmap(side: side) {
            image.draw(in: NSRect(x: (CGFloat(side) - w) / 2, y: (CGFloat(side) - h) / 2, width: w, height: h),
                       from: .zero, operation: .sourceOver, fraction: 1)
        }
    }

    private static func pixelSize(of image: NSImage) -> NSSize {
        let reps = image.representations
        let w = reps.map { CGFloat($0.pixelsWide) }.max() ?? 0
        let h = reps.map { CGFloat($0.pixelsHigh) }.max() ?? 0
        if w > 0 && h > 0 { return NSSize(width: w, height: h) }
        return image.size                                                      // PDF·SVG처럼 픽셀 정보가 없는 것
    }

    private static func bitmap(side: Int, draw: () -> Void) -> NSImage {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
            return NSImage(size: NSSize(width: side, height: side))
        }
        rep.size = NSSize(width: side, height: side)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        draw()
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }

    // MARK: 파일에서 읽기 (입력 검사: 이미지로 읽히는지, 50MB 이하인지)

    static let maxFileBytes = 50 * 1024 * 1024

    static func loadImage(from url: URL) -> Result<NSImage, FolderIconError> {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        if size > maxFileBytes { return .failure(.tooBig) }
        guard let image = NSImage(contentsOf: url), image.isValid,
              pixelSize(of: image).width > 0 else { return .failure(.notImage) }
        return .success(image)
    }
}

enum FolderIconError: Error {
    case tooBig, notImage

    var message: String {
        switch self {
        case .tooBig:   return "파일이 50MB를 넘어서 쓸 수 없습니다."
        case .notImage: return "이미지로 읽을 수 없는 파일입니다."
        }
    }
}

// MARK: - 적용·검사·되돌리기

@MainActor
final class FolderIconService {
    static let shared = FolderIconService()
    private init() {}

    enum Check {
        case ok
        case warn(String)       // 한 줄 경고 후 허용
        case blocked(String)    // 막음 (메뉴 흐리게)
    }

    private static let systemPrefixes = ["/System", "/usr", "/bin", "/sbin", "/private", "/cores", "/dev"]

    func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
    }

    func check(_ url: URL) -> Check {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .volumeIsReadOnlyKey,
                                         .volumeIsLocalKey, .volumeIsInternalKey, .isUbiquitousItemKey]
        let v = try? url.resourceValues(forKeys: keys)
        guard v?.isDirectory ?? false else { return .blocked("폴더가 아닙니다.") }
        let path = url.standardizedFileURL.path
        if (v?.isPackage ?? false) || url.pathExtension.lowercased() == "app" {
            return .blocked("앱·패키지는 안에 파일이 생기면 앱이 열리지 않을 수 있어 바꿀 수 없습니다.")
        }
        if path == "/" || Self.systemPrefixes.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
            return .blocked("시스템 폴더는 바꿀 수 없습니다.")
        }
        if v?.volumeIsLocal == false { return .blocked("네트워크 디스크는 바꿀 수 없습니다.") }
        if v?.volumeIsReadOnly == true { return .blocked("읽기 전용 디스크입니다.") }
        if !FileManager.default.isWritableFile(atPath: path) { return .blocked("쓰기 권한이 없습니다.") }

        var warnings: [String] = []
        if v?.volumeIsInternal == false { warnings.append("외장 디스크") }
        if (v?.isUbiquitousItem ?? false) || path.contains("/Library/Mobile Documents/") { warnings.append("iCloud Drive") }
        if insideGitRepository(url) { warnings.append("git 저장소") }
        if warnings.isEmpty { return .ok }
        return .warn("\(warnings.joined(separator: "·")) 안의 폴더입니다. 폴더 안에 보이지 않는 `Icon` 파일이 생겨 동기화되거나 커밋될 수 있고, 윈도우에서는 `Icon?`로 보일 수 있습니다.")
    }

    private func insideGitRepository(_ url: URL) -> Bool {
        var dir = url.standardizedFileURL
        for _ in 0..<30 {
            if FileManager.default.fileExists(atPath: dir.appendingPathComponent(".git").path) { return true }
            let parent = dir.deletingLastPathComponent()
            if parent.path == dir.path { break }
            dir = parent
        }
        return false
    }

    // MARK: 지금 아이콘 읽기

    func hasCustomIcon(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.appendingPathComponent("Icon\r").path)
    }

    func currentIcon(_ url: URL) -> NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }

    // MARK: 적용

    struct Result {
        var done: [URL] = []
        var failed: [URL] = []
    }

    /// 이미지를 여러 폴더에 적용. 막힌 폴더는 건너뜀. 실행 취소(⌘Z)는 undoManager에 등록.
    @discardableResult
    func apply(_ image: NSImage, to urls: [URL], undoManager: UndoManager?) -> Result {
        var result = Result()
        var before: [Entry] = []
        for url in urls {
            if case .blocked = check(url) { result.failed.append(url); continue }
            let entry = snapshot(url)
            if NSWorkspace.shared.setIcon(image, forFile: url.path, options: []) {
                before.append(entry)
                result.done.append(url)
            } else {
                result.failed.append(url)
            }
        }
        finish(result.done)
        register(undo: before, name: "아이콘 변경", undoManager: undoManager)
        return result
    }

    /// 기본 아이콘으로 되돌리기 (사용자 아이콘이 없던 폴더는 그대로)
    @discardableResult
    func resetToDefault(_ urls: [URL], undoManager: UndoManager?) -> Result {
        var result = Result()
        var before: [Entry] = []
        for url in urls {
            if case .blocked = check(url) { result.failed.append(url); continue }
            guard hasCustomIcon(url) else { continue }
            let entry = snapshot(url)
            if NSWorkspace.shared.setIcon(nil, forFile: url.path, options: []) {
                before.append(entry)
                result.done.append(url)
            } else {
                result.failed.append(url)
            }
        }
        finish(result.done)
        register(undo: before, name: "기본 아이콘으로 되돌리기", undoManager: undoManager)
        return result
    }

    // MARK: 실행 취소

    private struct Entry {
        let url: URL
        let hadCustom: Bool
        let image: NSImage?      // 사용자 아이콘이 있었으면 그 그림
    }

    private func snapshot(_ url: URL) -> Entry {
        let had = hasCustomIcon(url)
        return Entry(url: url, hadCustom: had, image: had ? currentIcon(url).copy() as? NSImage : nil)
    }

    private func register(undo entries: [Entry], name: String, undoManager: UndoManager?) {
        guard !entries.isEmpty, let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { service in
            service.restore(entries, name: name, undoManager: undoManager)
        }
        undoManager.setActionName(name)
    }

    private func restore(_ entries: [Entry], name: String, undoManager: UndoManager) {
        var inverse: [Entry] = []
        var changed: [URL] = []
        for e in entries {
            let now = snapshot(e.url)
            let ok = NSWorkspace.shared.setIcon(e.hadCustom ? e.image : nil, forFile: e.url.path, options: [])
            if ok { inverse.append(now); changed.append(e.url) }
        }
        finish(changed)
        register(undo: inverse, name: name, undoManager: undoManager)    // 되돌리는 도중에 등록하면 「다시 실행」이 됨
    }

    // MARK: 화면 갱신

    private func finish(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        var parents = Set<URL>()
        for url in urls {
            IconStamps.shared.bump(url)
            NSWorkspace.shared.noteFileSystemChanged(url.path)                       // Finder에도 알림
            parents.insert(url.deletingLastPathComponent())
        }
        PaneModel.refreshPanes(showing: Array(parents))      // 그 폴더를 보고 있는 모든 칸 다시 그림
    }
}
