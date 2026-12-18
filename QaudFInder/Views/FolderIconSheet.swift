//
//  FolderIconSheet.swift
//  QuadFinder — 「아이콘 변경…」 시트 (1.4.0)
//  위에서 아래로: 미리보기(지금 → 바뀔) / 탭 전환(기호 | 이미지) / 내용 / 안내 / 단추
//  시트(Sheet) = 창 위쪽에서 내려와 붙는 작은 대화 창. 어느 폴더 이야기인지 헷갈리지 않습니다.
//

import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 시트 열기·닫기

@MainActor
enum FolderIconSheetPresenter {
    static func present(urls: [URL], from window: NSWindow?) {
        let service = FolderIconService.shared
        let folders = urls.filter { service.isDirectory($0) }
        guard !folders.isEmpty, let window else { return }
        let model = FolderIconSheetModel(urls: folders, undoManager: window.undoManager)
        let sheet = NSWindow(contentViewController: NSHostingController(rootView: FolderIconSheet(model: model)))
        sheet.styleMask = [.titled]
        model.close = { [weak window, weak sheet] in
            guard let window, let sheet else { return }
            window.endSheet(sheet)
        }
        window.beginSheet(sheet)
    }
}

// MARK: - 모델

enum FolderIconTab: String { case color, symbol, image }

@MainActor
final class FolderIconSheetModel: ObservableObject {
    private static let lastColorKey = "folderIcon.lastColor"
    private static let lastWeightKey = "folderIcon.lastWeight"

    let urls: [URL]
    let eligible: [URL]
    let skippedReasons: [String]        // 막혀서 건너뛸 폴더의 이유 (중복 제거)
    let skippedCount: Int
    let warning: String?
    private let undoManager: UndoManager?
    var close: () -> Void = {}

    @Published var tab: FolderIconTab = .color { didSet { rebuild() } }
    @Published var colorID: String { didSet { rebuild(); UserDefaults.standard.set(colorID, forKey: Self.lastColorKey) } }
    @Published var symbolID: String? { didSet { rebuild() } }
    @Published var weight: PhosphorWeight { didSet { rebuild(); UserDefaults.standard.set(weight.rawValue, forKey: Self.lastWeightKey) } }
    @Published var imageSource: NSImage? { didSet { rebuild() } }
    @Published private(set) var preview: NSImage?              // 바뀔 아이콘
    @Published var message: String?
    @Published var dropTargeted = false

    init(urls: [URL], undoManager: UndoManager?) {
        self.urls = urls
        self.undoManager = undoManager
        let service = FolderIconService.shared
        var ok: [URL] = [], reasons: [String] = [], warns: [String] = [], skipped = 0
        for url in urls {
            switch service.check(url) {
            case .ok: ok.append(url)
            case .warn(let text): ok.append(url); if !warns.contains(text) { warns.append(text) }
            case .blocked(let text): skipped += 1; if !reasons.contains(text) { reasons.append(text) }
            }
        }
        eligible = ok
        skippedReasons = reasons
        skippedCount = skipped
        warning = warns.first
        colorID = UserDefaults.standard.string(forKey: Self.lastColorKey) ?? FolderIconPalette.fallback.id
        weight = PhosphorWeight(rawValue: UserDefaults.standard.string(forKey: Self.lastWeightKey) ?? "") ?? .fill
        rebuild()
    }

    var title: String {
        urls.count == 1 ? "「\(urls[0].lastPathComponent)」 아이콘 변경" : "폴더 \(urls.count)개 아이콘 변경"
    }

    var currentIcon: NSImage {
        urls.count == 1 ? FolderIconService.shared.currentIcon(urls[0]) : NSWorkspace.shared.icon(for: .folder)
    }

    var canApply: Bool { preview != nil && !eligible.isEmpty }

    var applyTitle: String { warning == nil ? "적용" : "계속" }

    private func rebuild() {
        let color = FolderIconPalette.color(id: colorID)
        switch tab {
        case .color:
            preview = FolderIconRenderer.folderIcon(color: color, side: 256)
        case .symbol:
            preview = symbolID.map { FolderIconRenderer.glyphIcon(color: color, symbol: $0, weight: weight, side: 256) }
        case .image:
            preview = imageSource.map { FolderIconRenderer.fitted($0) }
        }
    }

    // MARK: 이미지 가져오기

    func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .icns, .pdf, .image]
        panel.allowsMultipleSelection = false
        panel.message = "폴더 아이콘으로 쓸 이미지를 고르세요 (PNG·JPG·HEIC·ICNS·PDF)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        load(url: url)
    }

    func load(url: URL) {
        switch FolderIconRenderer.loadImage(from: url) {
        case .success(let image): message = nil; imageSource = image
        case .failure(let error): message = error.message
        }
    }

    /// ⌘V: 복사한 이미지, 또는 복사한 파일·폴더의 아이콘
    func paste() {
        let pb = NSPasteboard.general
        if let url = (pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first {
            if case .success(let image) = FolderIconRenderer.loadImage(from: url) {
                message = nil; imageSource = image
            } else {
                message = nil; imageSource = NSWorkspace.shared.icon(forFile: url.path)     // 이미지가 아닌 파일·폴더는 그 아이콘
            }
            return
        }
        if let image = (pb.readObjects(forClasses: [NSImage.self]) as? [NSImage])?.first {
            message = nil; imageSource = image
            return
        }
        message = "붙여넣을 이미지가 없습니다. 이미지나 파일을 복사한 뒤 눌러 주세요."
    }

    func drop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in self.load(url: url) }
        }
        return true
    }

    // MARK: 적용·되돌리기

    func apply() {
        guard let preview else { return }
        // 시트에서 보던 작은 미리보기가 아니라 최종 크기(1024px)로 다시 그려 넣음
        let color = FolderIconPalette.color(id: colorID)
        let final: NSImage
        switch tab {
        case .color:
            final = FolderIconRenderer.folderIcon(color: color)
        case .symbol:
            guard let symbolID else { return }
            final = FolderIconRenderer.glyphIcon(color: color, symbol: symbolID, weight: weight)
        case .image:
            final = imageSource.map { FolderIconRenderer.fitted($0) } ?? preview
        }
        let result = FolderIconService.shared.apply(final, to: eligible, undoManager: undoManager)
        finishOrExplain(result)
    }

    func resetToDefault() {
        let result = FolderIconService.shared.resetToDefault(eligible, undoManager: undoManager)
        finishOrExplain(result)
    }

    private func finishOrExplain(_ result: FolderIconService.Result) {
        if result.failed.isEmpty { close(); return }
        message = result.done.isEmpty
            ? "아이콘을 바꾸지 못했습니다. 폴더 권한을 확인해 주세요."
            : "\(result.failed.count)개 폴더는 바꾸지 못했습니다."
        if !result.done.isEmpty { close() }
    }
}

// MARK: - 화면

struct FolderIconSheet: View {
    @ObservedObject var model: FolderIconSheetModel

    var body: some View {
        VStack(spacing: 14) {
            Text(model.title)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.middle)

            previewRow

            Picker("", selection: $model.tab) {
                Text("색상").tag(FolderIconTab.color)
                Text("아이콘").tag(FolderIconTab.symbol)
                Text("이미지").tag(FolderIconTab.image)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 260)

            Group {
                switch model.tab {
                case .color:  ColorPicker(model: model)
                case .symbol: SymbolPicker(model: model)
                case .image:  ImagePicker(model: model)
                }
            }
            .frame(height: 250)

            notices

            HStack {
                Button("기본 아이콘으로 되돌리기") { model.resetToDefault() }
                    .disabled(model.eligible.isEmpty)
                Spacer()
                Button("취소") { model.close() }
                    .keyboardShortcut(.cancelAction)
                Button(model.applyTitle) { model.apply() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.canApply)
            }

            // 숨은 단추: ⌘V (이미지 탭에서만)
            Button("") { if model.tab == .image { model.paste() } }
                .keyboardShortcut("v", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .padding(20)
        .frame(width: 480)
    }

    private var previewRow: some View {
        HStack(spacing: 16) {
            VStack(spacing: 4) {
                Image(nsImage: model.currentIcon)
                    .resizable().scaledToFit().frame(width: 96, height: 96)
                Text("지금").font(.caption).foregroundStyle(.secondary)
            }
            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)
            VStack(spacing: 4) {
                if let preview = model.preview {
                    Image(nsImage: preview)
                        .resizable().scaledToFit().frame(width: 96, height: 96)
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(.quaternary, style: StrokeStyle(lineWidth: 1, dash: [4]))
                        .frame(width: 96, height: 96)
                }
                Text("바뀔 아이콘").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var notices: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let message = model.message {
                Text(message).foregroundStyle(.red)
            }
            if let warning = model.warning {
                Text("주의: \(warning)")
            }
            if model.skippedCount > 0 {
                Text("\(model.skippedCount)개는 건너뜁니다. \(model.skippedReasons.joined(separator: " "))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 색 고르기 (색상·아이콘 탭 공통)

private struct ColorRow: View {
    @ObservedObject var model: FolderIconSheetModel

    var body: some View {
        HStack(spacing: 8) {
            ForEach(FolderIconPalette.all) { c in
                Button { model.colorID = c.id } label: {
                    Circle()
                        .fill(c.color)
                        .frame(width: 22, height: 22)
                        .overlay {
                            if model.colorID == c.id {
                                Circle().strokeBorder(Color.primary, lineWidth: 2).padding(-4)
                            }
                        }
                }
                .buttonStyle(.plain)
                .help(c.name)
                .accessibilityLabel(c.name)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 색상 탭 (폴더 모양은 그대로, 색만)

private struct ColorPicker: View {
    @ObservedObject var model: FolderIconSheetModel

    var body: some View {
        VStack(spacing: 12) {
            ColorRow(model: model)
            Text("폴더 모양은 그대로 두고 색만 바꿉니다.")
                .font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - 아이콘 탭 (폴더 없이 기호만, 고른 색으로)

private struct SymbolPicker: View {
    @ObservedObject var model: FolderIconSheetModel

    var body: some View {
        VStack(spacing: 8) {
            ColorRow(model: model)
            Picker("", selection: $model.weight) {
                Text("굵은선").tag(PhosphorWeight.bold)
                Text("채움").tag(PhosphorWeight.fill)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 140)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(SymbolCatalog.categories) { category in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(category.title).font(.caption).foregroundStyle(.secondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 34, maximum: 34), spacing: 4)], alignment: .leading, spacing: 4) {
                                ForEach(category.symbols) { symbol in
                                    SymbolCell(symbol: symbol, weight: model.weight, selected: model.symbolID == symbol.id) {
                                        model.symbolID = symbol.id
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.trailing, 8)
            }
        }
    }
}

private struct SymbolCell: View {
    let symbol: FolderSymbol
    let weight: PhosphorWeight
    let selected: Bool
    let action: () -> Void

    // 화면용 그림은 한 번만 읽어 둠
    private static var cache: [String: NSImage] = [:]
    private var image: NSImage? {
        let key = "\(symbol.id)|\(weight.rawValue)"
        if let hit = Self.cache[key] { return hit }
        guard let svg = PhosphorData.svg(symbol.id, weight), let img = NSImage(data: Data(svg.utf8)) else { return nil }
        img.isTemplate = true
        Self.cache[key] = img
        return img
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let image {
                    Image(nsImage: image).resizable().scaledToFit()
                }
            }
            .frame(width: 20, height: 20)
            .frame(width: 34, height: 34)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color.accentColor : Color.clear))
        }
        .buttonStyle(.plain)
        .help(symbol.label)
        .accessibilityLabel(symbol.label)
    }
}

// MARK: - 이미지 탭

private struct ImagePicker: View {
    @ObservedObject var model: FolderIconSheetModel

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(model.dropTargeted ? Color.accentColor : Color.secondary.opacity(0.4),
                                  style: StrokeStyle(lineWidth: model.dropTargeted ? 2 : 1, dash: [6]))
                VStack(spacing: 6) {
                    Text("이미지 파일을 여기로 끌어다 놓으세요")
                    Text("⌘V: 복사한 이미지, 또는 복사한 파일·폴더의 아이콘")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("PNG·JPG·HEIC·ICNS·PDF, 50MB 이하. 세로로 긴 이미지도 자르지 않습니다.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
            }
            .frame(maxHeight: .infinity)
            .onDrop(of: [.fileURL], isTargeted: $model.dropTargeted) { model.drop(providers: $0) }

            Button("이미지 선택…") { model.chooseImage() }
        }
    }
}
