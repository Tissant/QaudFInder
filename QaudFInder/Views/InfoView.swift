//
//  InfoView.swift
//  QuadFinder — 정보 창의 화면 (1.3.0, 읽기 전용)
//  위: 큰 아이콘 + 이름 + 크기 / 아래: 일반 정보 표. 값은 드래그해서 복사할 수 있음.
//

import SwiftUI

struct InfoView: View {
    @ObservedObject var model: InfoModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: model.preview ?? model.icon)      // 미리보기가 있으면 그것, 없으면 기본 아이콘
                    .resizable()
                    .scaledToFit()
                    .frame(width: InfoModel.previewSide, height: InfoModel.previewSide)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.title)
                        .font(.title3.weight(.semibold))
                        .textSelection(.enabled)
                        .lineLimit(2)
                    Text(model.sizeText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Spacer(minLength: 0)
            }

            Divider()

            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
                ForEach(model.rows) { row in
                    GridRow {
                        Text(row.label)
                            .foregroundStyle(.secondary)
                            .gridColumnAlignment(.trailing)
                        Text(row.value)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .font(.callout)

        }
        .padding(18)
        .frame(width: 360, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)      // 내용 높이만큼 창이 커지게
    }
}
