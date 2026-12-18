//
//  InfoModel.swift
//  QuadFinder — 정보 창(⌘I)에 보여 줄 내용을 모으는 곳 (1.3.0)
//
//  읽기만 합니다. 파일을 바꾸거나 지우지 않고, 어디에 저장·전송하지도 않습니다.
//  폴더 용량은 칸의 상태줄과 같은 계산(PaneModel.totalSize)을 화면 뒤에서 돌립니다.
//

import AppKit
import Combine
import ImageIO
import QuickLookThumbnailing

struct InfoRow: Identifiable {
    let label: String
    let value: String
    var id: String { label }
}

@MainActor
final class InfoModel: ObservableObject {
    let urls: [URL]
    @Published private(set) var rows: [InfoRow] = []
    @Published private(set) var sizeText = ""          // 맨 위 요약에 보이는 크기 (계산 중이면 "계산 중…")
    @Published private(set) var preview: NSImage?      // 내용 미리보기 (없으면 기본 아이콘)
    static let previewSide: CGFloat = 96
    private var sizeTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?

    var isSingle: Bool { urls.count == 1 }

    // 맨 위 큰 제목
    var title: String {
        isSingle ? urls[0].lastPathComponent : "\(urls.count)개 항목"
    }

    var icon: NSImage {
        let image = isSingle ? NSWorkspace.shared.icon(forFile: urls[0].path)
                             : (NSImage(systemSymbolName: "square.stack", accessibilityDescription: nil) ?? NSImage())
        image.size = NSSize(width: Self.previewSide, height: Self.previewSide)
        return image
    }

    init(urls: [URL]) {
        self.urls = urls.map { $0.standardizedFileURL }
        rows = urls.count == 1 ? Self.rowsForOne(self.urls[0]) : Self.rowsForMany(self.urls)
        startSizeCalculation()
        startPreview()
    }

    func cancel() {
        sizeTask?.cancel()
        sizeTask = nil
        previewTask?.cancel()
        previewTask = nil
    }

    // MARK: 내용 미리보기 (사진·PDF·동영상 등. 파일 하나일 때만, 폴더는 폴더 아이콘 그대로)

    private func startPreview() {
        guard isSingle else { return }
        let url = urls[0]
        if (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true { return }
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: Self.previewSide, height: Self.previewSide),
            scale: NSScreen.main?.backingScaleFactor ?? 2,
            representationTypes: .thumbnail            // 내용 미리보기만 (없으면 실패 → 기본 아이콘 유지)
        )
        previewTask = Task { [weak self] in
            let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
            if let image = rep?.nsImage, !Task.isCancelled { self?.preview = image }
        }
    }

    // MARK: 크기 (폴더는 화면 뒤에서 계산)

    private func startSizeCalculation() {
        sizeText = "계산 중…"
        let targets = urls
        sizeTask = Task.detached(priority: .utility) { [weak self] in
            var total: Int64 = 0
            for url in targets {
                if Task.isCancelled { return }
                let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
                if v?.isDirectory == true {
                    guard let part = PaneModel.totalSize(of: url) else { return }   // 취소되면 nil
                    total += part
                } else {
                    total += Int64(v?.fileSize ?? 0)
                }
            }
            await self?.finishSize(total)
        }
    }

    private func finishSize(_ total: Int64) {
        sizeText = Self.sizeString(total)
    }

    static func sizeString(_ bytes: Int64) -> String {
        let short = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        if bytes < 1000 { return short }
        let exact = NumberFormatter.localizedString(from: NSNumber(value: bytes), number: .decimal)
        return "\(short) (\(exact) 바이트)"
    }

    // MARK: 항목 하나

    private static let dateFormat: Date.FormatStyle = Date.FormatStyle(date: .long, time: .shortened)
        .locale(Locale(identifier: "ko_KR"))

    private static func rowsForOne(_ url: URL) -> [InfoRow] {
        let keys: Set<URLResourceKey> = [
            .localizedTypeDescriptionKey, .creationDateKey, .contentModificationDateKey,
            .contentAccessDateKey, .isDirectoryKey, .isPackageKey, .isHiddenKey,
            .isAliasFileKey, .isSymbolicLinkKey,
        ]
        let v = try? url.resourceValues(forKeys: keys)
        let isFolder = v?.isDirectory == true && v?.isPackage != true
        var rows: [InfoRow] = []

        rows.append(.init(label: "종류", value: v?.localizedTypeDescription ?? "알 수 없음"))
        rows.append(.init(label: "위치", value: url.deletingLastPathComponent().path))
        if let d = v?.creationDate { rows.append(.init(label: "만든 날", value: d.formatted(dateFormat))) }
        if let d = v?.contentModificationDate { rows.append(.init(label: "수정한 날", value: d.formatted(dateFormat))) }
        if let d = v?.contentAccessDate { rows.append(.init(label: "마지막으로 연 날", value: d.formatted(dateFormat))) }

        if isFolder {
            let count = (try? FileManager.default.contentsOfDirectory(atPath: url.path))?
                .filter { !$0.hasPrefix(".") }.count
            if let count { rows.append(.init(label: "항목 수", value: "\(count)개 (숨김 제외)")) }
        } else if v?.isDirectory != true {
            if let app = NSWorkspace.shared.urlForApplication(toOpen: url) {
                let name = FileManager.default.displayName(atPath: app.path)
                rows.append(.init(label: "기본 앱", value: name.replacingOccurrences(of: ".app", with: "")))
            }
            if let size = pixelSize(of: url) {
                rows.append(.init(label: "해상도", value: "\(size.0) × \(size.1) 픽셀"))
            }
        }

        if v?.isAliasFile == true,
           let original = try? URL(resolvingAliasFileAt: url, options: [.withoutUI, .withoutMounting]) {
            rows.append(.init(label: "별칭 원본", value: original.path))
        } else if v?.isSymbolicLink == true,
                  let target = try? FileManager.default.destinationOfSymbolicLink(atPath: url.path) {
            rows.append(.init(label: "링크 대상", value: target))
        }
        if v?.isHidden == true { rows.append(.init(label: "숨김", value: "예")) }

        rows.append(.init(label: "권한", value: permissionText(url)))
        return rows
    }

    // 그림 파일이면 가로×세로 픽셀 (파일 전체를 읽지 않고 머리말만 읽음)
    private static func pixelSize(of url: URL) -> (Int, Int)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = p[kCGImagePropertyPixelWidth] as? Int,
              let h = p[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return (w, h)
    }

    // "소유자 이름 · 읽기·쓰기" (보기만 하고 고칠 수 없음)
    private static func permissionText(_ url: URL) -> String {
        let fm = FileManager.default
        let attrs = try? fm.attributesOfItem(atPath: url.path)
        let owner = attrs?[.ownerAccountName] as? String
        let access = [fm.isReadableFile(atPath: url.path) ? "읽기" : nil,
                      fm.isWritableFile(atPath: url.path) ? "쓰기" : nil]
            .compactMap { $0 }
        let accessText = access.isEmpty ? "접근 불가" : access.joined(separator: "·")
        return owner.map { "소유자 \($0) · \(accessText)" } ?? accessText
    }

    // MARK: 여러 항목

    private static func rowsForMany(_ urls: [URL]) -> [InfoRow] {
        var folders = 0, files = 0
        var kinds = Set<String>()
        var parents = Set<String>()
        for url in urls {
            let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .localizedTypeDescriptionKey])
            if v?.isDirectory == true && v?.isPackage != true { folders += 1 } else { files += 1 }
            kinds.insert(v?.localizedTypeDescription ?? "")
            parents.insert(url.deletingLastPathComponent().path)
        }
        var counts: [String] = []
        if folders > 0 { counts.append("폴더 \(folders)개") }
        if files > 0 { counts.append("파일 \(files)개") }
        return [
            .init(label: "구성", value: counts.joined(separator: ", ")),
            .init(label: "종류", value: kinds.count == 1 ? kinds.first! : "여러 종류"),
            .init(label: "위치", value: parents.count == 1 ? parents.first! : "여러 곳"),
        ]
    }
}
