//
//  SymbolCatalog.swift
//  QuadFinder — 폴더 아이콘 「기호」 탭의 색 9개와 기호 56개 목록 (1.4.0)
//  색은 스킨과 상관없이 고정입니다. 기호 그림은 PhosphorData.swift(Phosphor Icons, MIT)에 있습니다.
//

import AppKit
import SwiftUI

// MARK: - 폴더 색 9개

struct FolderIconColor: Identifiable, Hashable {
    let id: String
    let name: String
    let red: Double, green: Double, blue: Double

    var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }
    var color: Color { Color(nsColor: nsColor) }
}

enum FolderIconPalette {
    static let all: [FolderIconColor] = [
        .init(id: "red",    name: "빨강", red: 0.93, green: 0.27, blue: 0.27),
        .init(id: "orange", name: "주황", red: 0.97, green: 0.55, blue: 0.13),
        .init(id: "yellow", name: "노랑", red: 0.96, green: 0.76, blue: 0.10),
        .init(id: "amber",  name: "호박", red: 0.85, green: 0.54, blue: 0.00),   // #D98A00, 흰 기호가 잘 보이는 진한 노랑
        .init(id: "green",  name: "초록", red: 0.25, green: 0.74, blue: 0.35),
        .init(id: "teal",   name: "청록", red: 0.15, green: 0.72, blue: 0.74),
        .init(id: "blue",   name: "파랑", red: 0.20, green: 0.52, blue: 0.96),
        .init(id: "purple", name: "보라", red: 0.62, green: 0.38, blue: 0.90),
        .init(id: "gray",   name: "회색", red: 0.55, green: 0.57, blue: 0.62),
    ]

    static var fallback: FolderIconColor { all.first { $0.id == "blue" }! }

    static func color(id: String?) -> FolderIconColor {
        all.first { $0.id == id } ?? fallback
    }
}

// MARK: - 기호 56개 (9개 분류)

struct FolderSymbol: Identifiable, Hashable {
    let id: String          // Phosphor 이름 (PhosphorData.svg의 열쇠)
    let label: String       // 마우스를 올리면 보이는 이름
}

struct FolderSymbolCategory: Identifiable {
    let title: String
    let symbols: [FolderSymbol]
    var id: String { title }
}

enum SymbolCatalog {
    static let categories: [FolderSymbolCategory] = [
        .init(title: "문서·업무", symbols: [
            .init(id: "file-text", label: "문서"), .init(id: "folder", label: "폴더"),
            .init(id: "briefcase", label: "가방"), .init(id: "calendar-blank", label: "달력"),
            .init(id: "list-checks", label: "할 일"), .init(id: "pencil-simple", label: "연필"),
            .init(id: "paperclip", label: "클립"), .init(id: "tray", label: "받은 편지함"),
        ]),
        .init(title: "사진·영상", symbols: [
            .init(id: "image", label: "사진"), .init(id: "camera", label: "카메라"),
            .init(id: "video-camera", label: "비디오"), .init(id: "film-strip", label: "필름"),
            .init(id: "play", label: "재생"), .init(id: "palette", label: "팔레트"),
        ]),
        .init(title: "음악", symbols: [
            .init(id: "music-note", label: "음표"), .init(id: "headphones", label: "헤드폰"),
            .init(id: "microphone", label: "마이크"), .init(id: "piano-keys", label: "건반"),
            .init(id: "speaker-high", label: "스피커"),
        ]),
        .init(title: "개발", symbols: [
            .init(id: "code", label: "코드"), .init(id: "terminal-window", label: "터미널"),
            .init(id: "hammer", label: "망치"), .init(id: "gear", label: "톱니바퀴"),
            .init(id: "cpu", label: "칩"), .init(id: "brackets-curly", label: "중괄호"),
        ]),
        .init(title: "돈·영수증", symbols: [
            .init(id: "credit-card", label: "카드"), .init(id: "money", label: "지폐"),
            .init(id: "receipt", label: "영수증"), .init(id: "chart-bar", label: "막대 그래프"),
            .init(id: "shopping-cart", label: "장바구니"), .init(id: "bank", label: "은행"),
        ]),
        .init(title: "여행·장소", symbols: [
            .init(id: "airplane", label: "비행기"), .init(id: "map-trifold", label: "지도"),
            .init(id: "house", label: "집"), .init(id: "car", label: "자동차"),
            .init(id: "globe", label: "지구"), .init(id: "map-pin", label: "위치"),
            .init(id: "person-simple-walk", label: "걷는 사람"),
        ]),
        .init(title: "사람·가족", symbols: [
            .init(id: "user", label: "사람"), .init(id: "users", label: "두 사람"),
            .init(id: "users-three", label: "여럿"), .init(id: "heart", label: "하트"),
            .init(id: "graduation-cap", label: "학사모"), .init(id: "paw-print", label: "발자국"),
        ]),
        .init(title: "보관·백업", symbols: [
            .init(id: "archive", label: "보관함"), .init(id: "hard-drive", label: "디스크"),
            .init(id: "cloud", label: "구름"), .init(id: "lock", label: "자물쇠"),
            .init(id: "key", label: "열쇠"), .init(id: "package", label: "상자"),
        ]),
        .init(title: "즐겨찾기·중요", symbols: [
            .init(id: "star", label: "별"), .init(id: "flag", label: "깃발"),
            .init(id: "bookmark-simple", label: "책갈피"), .init(id: "lightning", label: "번개"),
            .init(id: "fire", label: "불꽃"), .init(id: "warning", label: "주의"),
        ]),
    ]
}
