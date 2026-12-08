import Foundation

/// Writes the spreadsheet's files into one zip in the app's temporary folder, for the share sheet,
/// and removes it once the export sheet closes.
enum SpreadsheetZip {
    static var folder: URL { FileManager.default.temporaryDirectory.appendingPathComponent("Spreadsheet", isDirectory: true) }

    /// "<name>.zip" holding a folder of the five CSV files.
    static func make(_ sheet: Spreadsheet, named name: String) throws -> URL {
        let manager = FileManager.default
        clear()
        let files = folder.appendingPathComponent(name, isDirectory: true)
        try manager.createDirectory(at: files, withIntermediateDirectories: true)
        for file in sheet.files {
            try file.data.write(to: files.appendingPathComponent(file.name), options: .completeFileProtection)
        }
        let zip = folder.appendingPathComponent("\(name).zip")
        var copyError: Error?
        var coordinatorError: NSError?
        // Reading a folder for uploading hands back a zip of it, valid only inside the block.
        NSFileCoordinator().coordinate(readingItemAt: files, options: .forUploading, error: &coordinatorError) { zipped in
            do { try manager.copyItem(at: zipped, to: zip) } catch { copyError = error }
        }
        if let coordinatorError { throw coordinatorError }
        if let copyError { throw copyError }
        try? manager.removeItem(at: files)
        return zip
    }

    static func clear() {
        try? FileManager.default.removeItem(at: folder)
    }
}
