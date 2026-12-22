import AppKit
import SwiftUI

struct Cell: Identifiable {
    let id = UUID()
    let title: String
    let view: AnyView

    init(_ title: String, _ view: some View) {
        self.title = title
        self.view = AnyView(view)
    }
}

/// A labelled grid of stills on white.
struct ContactSheet: View {
    let columns: Int
    let cellSize: CGSize
    let cells: [Cell]

    var body: some View {
        let rows = stride(from: 0, to: cells.count, by: columns).map { Array(cells[$0..<min($0 + columns, cells.count)]) }
        VStack(alignment: .leading, spacing: 6) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(rows[row]) { cell in
                        VStack(spacing: 2) {
                            cell.view.frame(width: cellSize.width, height: cellSize.height)
                            Text(cell.title).font(.system(size: 11)).foregroundStyle(.gray)
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(.white)
    }
}

enum SnapshotError: Error { case renderFailed(String) }

@MainActor
func write(_ view: some View, to url: URL, scale: Double = 2) throws {
    let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light))
    renderer.scale = scale
    renderer.isOpaque = true
    guard let image = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw SnapshotError.renderFailed(url.lastPathComponent) }
    try data.write(to: url)
    print(url.path)
}
