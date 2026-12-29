import SwiftUI

/// Live mini-preview of the output page: both sides on the sheet at their
/// real proportions, with the watermark drawn the way the PDF will show it.
struct PageThumbnailView: View {
    let front: UIImage?
    let back: UIImage?
    let sheet: SheetSize
    let cardSize: IDCardSize
    let watermark: Bool
    let watermarkText: String

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / sheet.points.width, geo.size.height / sheet.points.height)
            let w = sheet.points.width * scale
            let h = sheet.points.height * scale
            let margin = w * (36 / sheet.points.width)
            let gap = w * (54 / sheet.points.width)
            let cardW = w * (cardSize.points.width / sheet.points.width)
            let cardH = cardW * cardSize.points.height / cardSize.points.width
            let x = (w - cardW) / 2

            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.12), radius: 3, y: 1)

                card(front, label: "Front", rect: CGRect(x: x, y: margin, width: cardW, height: cardH))
                card(back, label: "Back", rect: CGRect(x: x, y: margin + cardH + gap, width: cardW, height: cardH))

                if watermark {
                    Text(watermarkText)
                        .font(.system(size: 11, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.2)
                        .foregroundStyle(.black.opacity(0.16))
                        .rotationEffect(.degrees(-45))
                        .frame(width: w, height: h)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: w, height: h)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func card(_ image: UIImage?, label: String, rect: CGRect) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: rect.width, height: rect.height)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(Color.black.opacity(0.15), lineWidth: 0.5)
                )
                .position(x: rect.midX, y: rect.midY)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.secondary.opacity(0.12))
                Text(label)
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
        }
    }
}
