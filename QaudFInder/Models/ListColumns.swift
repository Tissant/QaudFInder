//
//  ListColumns.swift
//  QuadFinder — 자세히 보기에서 고를 수 있는 열 (1.5.0)
//  이름 열은 항상 보이므로 여기에 없음. 파일 시스템에서 바로 읽히는 것만 둔다.
//

import Foundation

enum ListColumn: String, CaseIterable {
    case modified, created, lastUsed, added, size, kind, version

    static let defaults: [ListColumn] = [.modified, .size, .kind]

    var title: String {
        switch self {
        case .modified: return "수정일"
        case .created:  return "생성일"
        case .lastUsed: return "최근 사용일"
        case .added:    return "추가된 날짜"
        case .size:     return "크기"
        case .kind:     return "종류"
        case .version:  return "버전"
        }
    }

    var width: CGFloat {
        switch self {
        case .size: return 70
        case .version: return 80
        case .kind: return 110
        default: return 130
        }
    }

    var minWidth: CGFloat { self == .size ? 40 : 60 }

    // 머리글을 눌러 정렬할 수 있는 열 (버전은 보이는 줄만 읽으므로 정렬 안 함)
    var sortKey: SortKey? {
        switch self {
        case .modified: return .modified
        case .created:  return .created
        case .lastUsed: return .lastUsed
        case .added:    return .added
        case .size:     return .size
        case .kind:     return .kind
        case .version:  return nil
        }
    }
}
