//
//  PaneView.swift
//  QuadFinder — 칸 하나의 화면: 위쪽 막대, 파일 목록, 경로 막대, 상태줄
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - 칸 하나의 화면

struct PaneView: View {
    @ObservedObject var model: PaneModel
    var isMergeSelected: Bool              // 나누기·합치기하려고 ⌘ 클릭으로 고른 칸인지 (파란 테두리)
    var isActive: Bool                     // 지금 키보드로 다루는 칸인지 (강조색 테두리)
    var onCmdClick: () -> Void
    var onPlainClick: () -> Void           // 칸을 그냥 클릭 → 병합 선택 취소 + 활성 칸으로
    var onCmdDragEnd: (CGPoint) -> Void
    var onActivate: () -> Void             // 목록이 키보드 입력을 받게 됨
    var onTab: (_ backward: Bool) -> Void  // Tab / ⇧Tab
    var onEscape: () -> Void

    @State private var isDropTarget = false
    @State private var showIconSize = false     // 아이콘 크기 슬라이더 창

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if let msg = model.errorMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(4)
            }

            fileArea

            Divider()
            pathBar
            statusBar
        }
        // 파일을 끌고 이 칸 위에 왔을 때 테두리
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.accentColor, lineWidth: isDropTarget ? 2 : 0)
                .allowsHitTesting(false)
        }
        // 활성 칸 표시: 얇은 강조색 테두리
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.accentColor.opacity(0.7), lineWidth: isActive ? 2 : 0)
                .allowsHitTesting(false)
        }
        // 나누기·합치기하려고 고른 칸의 파란 테두리
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.blue, lineWidth: isMergeSelected ? 3 : 0)
                .allowsHitTesting(false)
        }
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTarget) { providers in
            let target = model
            for provider in providers {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        target.copyIn([url])
                    }
                }
            }
            return true
        }
        .frame(minWidth: 260, minHeight: 200)
    }

    // MARK: 파일 목록 (리스트 / 아이콘)
    // 둘 다 AppKit 부품입니다: FileTableView.swift, FileGridView.swift
    // 훑어보기(스페이스)도 각 목록이 직접 처리합니다.

    @ViewBuilder
    private var fileArea: some View {
        let events = ListEvents(
            mouseDown: { onPlainClick() },
            becameActive: { onActivate() },
            tab: { backward in onTab(backward) },
            escape: { onEscape() }
        )
        if model.viewMode == .list {
            FileTableView(model: model, isActive: isActive, events: events)
        } else {
            FileGridView(model: model, isActive: isActive, events: events)
        }
    }

    // MARK: 위쪽 막대
    // ‹ › ↑  /Users/me/Desktop      [아이콘|리스트] ⟳
    // 이 막대를 ⌘ 클릭하면 칸 나누기, 다른 칸도 ⌘ 클릭(또는 ⌘ 드래그)하면 합치기 (1.2.0)

    private var header: some View {
        HStack(spacing: 8) {
            Button { model.goBack() } label: { Image(systemName: "chevron.left") }
                .disabled(!model.canGoBack)
                .help("뒤로")
            Button { model.goForward() } label: { Image(systemName: "chevron.right") }
                .disabled(!model.canGoForward)
                .help("앞으로")
            Button { model.goUp() } label: { Image(systemName: "arrow.up") }
                .help("상위 폴더")

            // 경로 글자: 클릭하면 입력칸으로 (⇧⌘G도 같음)
            PathField(model: model, onCmdClick: onCmdClick, onPlainClick: onPlainClick)

            Spacer(minLength: 0)

            // 보기 방식 전환 (Finder처럼 아이콘만)
            // 보기 방식 전환 [아이콘|리스트] — ⌘ 누른 채 아이콘 버튼을 누르면 아이콘 크기 슬라이더
            HStack(spacing: 2) {
                viewModeButton(.icon, symbol: "square.grid.2x2",
                               help: "아이콘 보기 (⌘ 누른 채 클릭: 아이콘 크기·격자 간격 조절)")
                    .popover(isPresented: $showIconSize, arrowEdge: .bottom) {
                        IconSizePopover(scale: $model.iconScale, spacing: $model.gridSpacing) { showIconSize = false }
                    }
                viewModeButton(.list,
                               symbol: model.listDetail ? "list.bullet.rectangle" : "list.bullet",
                               help: model.listDetail
                                   ? "리스트 보기: 자세히 (⌘ 누른 채 클릭: 간단히 보기로)"
                                   : "리스트 보기: 간단히 (⌘ 누른 채 클릭: 자세히 보기로)")
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.08)))

            Button { model.reload() } label: { Image(systemName: "arrow.clockwise") }
                .help("새로고침")
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(isMergeSelected ? Color.blue.opacity(0.08) : Color.clear)
        .contentShape(Rectangle())
        .help("⌘+클릭: 칸 나누기·합치기")
        .onTapGesture {
            if NSEvent.modifierFlags.contains(.command) {
                onCmdClick()
            } else {
                onPlainClick()
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 10, coordinateSpace: .named("grid"))
                .onEnded { value in
                    if NSEvent.modifierFlags.contains(.command) {
                        onCmdDragEnd(value.location)
                    }
                }
        )
    }

    // 보기 방식 버튼 하나 (선택된 쪽은 강조색 바탕에 흰 아이콘)
    private func viewModeButton(_ mode: ViewMode, symbol: String, help: String) -> some View {
        let selected = model.viewMode == mode
        return Button {
            if mode == .icon && NSEvent.modifierFlags.contains(.command) {
                model.viewMode = .icon
                showIconSize = true
            } else if mode == .list && NSEvent.modifierFlags.contains(.command) {
                model.listDetail.toggle()        // ⌘ + 리스트 단추: 간단히 ↔ 자세히 (아이콘 보기 중이어도 리스트로 이동)
                model.viewMode = .list
            } else {
                model.viewMode = mode
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(selected ? Color.white : Color.primary)
                .frame(width: 28, height: 20)
                .background(RoundedRectangle(cornerRadius: 5).fill(selected ? Color.accentColor : Color.clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: 아래쪽 경로 막대: Macintosh HD › 사용자 › me › 데스크탑

    private var pathBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Array(model.pathComponents.enumerated()), id: \.offset) { i, url in
                    if i > 0 {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Button { model.open(url) } label: {
                        HStack(spacing: 3) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                .resizable()
                                .frame(width: 14, height: 14)
                            Text(FileManager.default.displayName(atPath: url.path))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
    }

    // 맨 아래: 2개의 항목, 3.2GB (이 폴더가 차지하는 용량, 하위 폴더 포함)
    private var statusBar: some View {
        Text("\(model.items.count)개의 항목"
             + (model.folderSizeText.isEmpty ? "" : ", \(model.folderSizeText)")
             + (model.showHidden ? " · 숨김 파일 표시 중" : ""))
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 4)
    }
}
