import SwiftUI

struct ArtworkView: View {
    let file: URL
    var side: CGFloat = 50

    var body: some View {
        Group {
            if let image = UIImage(contentsOfFile: file.path) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "app.dashed")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: side, height: side)
        .background(Color(.tertiarySystemFill))
        .clipShape(RoundedRectangle(cornerRadius: side * 0.225, style: .continuous))
    }
}
