//
//  FileItem.swift
//  QuadFinder — 파일 한 개의 정보와 보기·정렬 방식
//

import Foundation

// MARK: - 보기 방식

enum ViewMode: String {
    case list
    case icon
}

// MARK: - 정렬 기준 (리스트 보기의 열 제목을 누르면 바뀜)

enum SortKey: String {
    case name       // 이름
    case modified   // 수정일
    case size       // 크기
    case kind       // 종류
    case created    // 생성일 (1.5.0)
    case lastUsed   // 최근 사용일
    case added      // 추가된 날짜
}

// MARK: - 파일/폴더 한 개의 정보

struct FileItem: Identifiable, Hashable {
    let url: URL
    let name: String
    let isDirectory: Bool   // 들어갈 수 있는 폴더인지 (.app 같은 패키지는 파일로 취급)
    let size: Int64?        // 폴더는 nil
    let modified: Date?
    var created: Date? = nil     // 1.5.0: 자세히 보기에서 고를 수 있는 날짜 열
    var lastUsed: Date? = nil
    var added: Date? = nil
    let kind: String        // "폴더", "PDF 문서" 같은 종류 설명
    let isHidden: Bool      // 숨김 파일 (흐리게 표시)
    var iconStamp: Int = 0  // 1.4.0: 폴더 아이콘을 바꾸면 달라지는 값 (아이콘만 바뀌어도 목록이 다시 그려지게)
    var id: URL { url }
}
