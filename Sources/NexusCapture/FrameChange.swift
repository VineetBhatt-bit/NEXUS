// Copyright (c) 2026 Vineet Bhatt
import CoreGraphics
import CoreVideo

/// A coarse grayscale picture of the analysed region: the mean luminance of each square cell of
/// `cellSide` pixels, top row first. Screen analysis compares two of them to tell how much of the
/// region changed (`FrameChange`). Pure: it reads pixels and keeps none of them.
struct FrameSignature: Equatable, Sendable {
    /// The side of a cell, in pixels. Small enough that a changed character changes the mean of the
    /// cells under its strokes, so two glyphs with about the same amount of ink still differ.
    static let cellSide = 4

    /// Cells across.
    let columns: Int
    /// Cells down.
    let rows: Int
    /// The mean luminance of each cell, from 0 (black) to 255 (white), row by row from the top.
    let cells: [UInt8]

    /// The signature of `width` × `height` pixels of packed 32-bit BGRA, as ScreenCaptureKit delivers
    /// them. `base` is the region's top-left pixel and `bytesPerRow` the distance from one row to the
    /// next. A cell at the right or bottom edge may be smaller; it holds the mean of the pixels it covers.
    init(bgra base: UnsafeRawPointer, bytesPerRow: Int, width: Int, height: Int) {
        let side = Self.cellSide
        let columns = width > 0 ? (width + side - 1) / side : 0
        let rows = height > 0 ? (height + side - 1) / side : 0
        var cells = [UInt8](repeating: 0, count: columns * rows)
        // Raw pointers and while loops keep a frame of 2,560 × 1,440 pixels to a few milliseconds in a
        // release build and to tens in a debug build, where array subscripts and range loops are calls.
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        let sums = UnsafeMutablePointer<UInt32>.allocate(capacity: max(columns, 1))
        defer {
            sums.deallocate()
        }
        cells.withUnsafeMutableBufferPointer { output in
            guard let means = output.baseAddress else {
                return
            }
            for row in 0..<rows {
                let firstLine = row * side
                let endLine = min(firstLine + side, height)
                sums.initialize(repeating: 0, count: columns)
                for line in firstLine..<endLine {
                    var pixel = bytes + line * bytesPerRow
                    var x = 0
                    var column = 0
                    while x < width {
                        let cellEnd = min(x + side, width)
                        var sum: UInt32 = 0
                        while x < cellEnd {
                            // Rec. 601 weights in 1/256ths; they sum to 256, so a gray pixel keeps its value.
                            let weighted = 29 &* UInt32(pixel[0]) &+ 150 &* UInt32(pixel[1]) &+ 77 &* UInt32(pixel[2])
                            sum &+= weighted >> 8
                            pixel += 4
                            x += 1
                        }
                        sums[column] &+= sum
                        column += 1
                    }
                }
                var column = 0
                while column < columns {
                    let cellWidth = min(side, width - column * side)
                    let count = UInt32(cellWidth * (endLine - firstLine))
                    means[row * columns + column] = UInt8((sums[column] + count / 2) / count)
                    column += 1
                }
            }
        }
        self.columns = columns
        self.rows = rows
        self.cells = cells
    }

    /// The signature of `crop` in `pixelBuffer`, in whole pixels with the origin at the bottom left as
    /// Vision gives them. Nil for a format other than 32-bit BGRA, an unreadable buffer, or a crop that
    /// is empty or not inside the buffer.
    init?(pixelBuffer: CVPixelBuffer, crop: CGRect) {
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard CVPixelBufferGetPixelFormatType(pixelBuffer) == kCVPixelFormatType_32BGRA,
              crop.minX >= 0, crop.minY >= 0, crop.width >= 1, crop.height >= 1,
              crop.maxX <= CGFloat(width), crop.maxY <= CGFloat(height),
              CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else {
            return nil
        }
        defer {
            CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
        }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return nil
        }
        let stride = CVPixelBufferGetBytesPerRow(pixelBuffer)
        // A pixel buffer's first row is the top of the image; Vision's origin is the bottom left.
        let top = height - Int(crop.maxY)
        let first = base.advanced(by: top * stride + Int(crop.minX) * 4)
        self.init(bgra: first, bytesPerRow: stride, width: Int(crop.width), height: Int(crop.height))
    }
}

/// How much of the analysed region changed between two signatures of it, counted in tiles. The region
/// is split into a grid of at most `maximumTiles` × `maximumTiles` tiles, each at least
/// `minimumTileCells` cells on a side. A tile changed when the mean luminance of any of its cells moved
/// by more than `cellThreshold`; smaller moves, such as video compression noise, change no tile.
struct FrameChange: Equatable, Sendable {
    /// How far a cell's mean luminance, out of 255, must move for its tile to count as changed.
    static let cellThreshold = 10
    /// The most tiles across, and the most down.
    static let maximumTiles = 32
    /// The fewest cells on each side of a tile, so a small region is split into fewer, larger tiles.
    static let minimumTileCells = 4
    /// The share of tiles that makes a change large: half a percent, and always at least one tile.
    static let largeShare = 0.005

    /// Tiles in which at least one cell changed.
    let changedTiles: Int
    /// Tiles in the grid.
    let tileCount: Int

    /// The change from `reference` to `current`. Nil when they differ in size, so are not of one region.
    init?(from reference: FrameSignature, to current: FrameSignature) {
        // The cell counts are checked too, because the loop below reads the cells through raw pointers.
        guard reference.columns == current.columns, reference.rows == current.rows,
              reference.cells.count == current.cells.count,
              current.cells.count == current.columns * current.rows else {
            return nil
        }
        let columns = current.columns
        let rows = current.rows
        let tileColumns = Self.tiles(cells: columns)
        let tileRows = Self.tiles(cells: rows)
        let threshold = Self.cellThreshold
        // The tile column of each cell column, worked out once.
        let tileOfColumn = (0..<columns).map { $0 * tileColumns / columns }
        var changed = [Bool](repeating: false, count: tileColumns * tileRows)
        changed.withUnsafeMutableBufferPointer { tileBuffer in
            current.cells.withUnsafeBufferPointer { afterBuffer in
                reference.cells.withUnsafeBufferPointer { beforeBuffer in
                    tileOfColumn.withUnsafeBufferPointer { tileColumnBuffer in
                        guard let tiles = tileBuffer.baseAddress, let after = afterBuffer.baseAddress,
                              let before = beforeBuffer.baseAddress,
                              let tileColumn = tileColumnBuffer.baseAddress else {
                            return
                        }
                        // While loops over locals: a range loop costs a call per step in a debug build.
                        var row = 0
                        while row < rows {
                            let firstTile = row * tileRows / rows * tileColumns
                            let firstCell = row * columns
                            var column = 0
                            while column < columns {
                                let move = Int(after[firstCell + column]) - Int(before[firstCell + column])
                                if move > threshold || move < -threshold {
                                    tiles[firstTile + tileColumn[column]] = true
                                }
                                column += 1
                            }
                            row += 1
                        }
                    }
                }
            }
        }
        changedTiles = changed.filter { $0 }.count
        tileCount = changed.count
    }

    /// Whether enough of the region changed for it to be read at the chosen rate (`OCRPacing`). Across
    /// a whole display that is about a line of code; in a small region, any visible change.
    var isLarge: Bool {
        changedTiles >= Self.largeThreshold(tiles: tileCount)
    }

    /// The changed tiles that make a change large in a grid of `tiles` tiles.
    static func largeThreshold(tiles: Int) -> Int {
        max(1, Int((Double(tiles) * largeShare).rounded(.up)))
    }

    /// The tiles along a side of `cells` cells.
    static func tiles(cells: Int) -> Int {
        min(maximumTiles, max(1, cells / minimumTileCells))
    }
}
