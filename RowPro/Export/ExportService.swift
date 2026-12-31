import Foundation

enum ExportFormat: String, CaseIterable, Identifiable {
    case gpx, fit, tcx, csv

    var id: String { rawValue }

    var fileExtension: String { rawValue }

    var mimeType: String {
        switch self {
        case .gpx: return "application/gpx+xml"
        case .fit: return "application/vnd.ant.fit"
        case .tcx: return "application/vnd.garmin.tcx+xml"
        case .csv: return "text/csv"
        }
    }

    var displayName: String {
        switch self {
        case .gpx: return "GPX (GPS Exchange)"
        case .fit: return "FIT (Garmin)"
        case .tcx: return "TCX (Training Center)"
        case .csv: return "CSV (Tableur)"
        }
    }
}

final class ExportService {

    static let shared = ExportService()

    private init() {}

    func export(session: WorkoutSession, format: ExportFormat) throws -> URL {
        let fileName = sanitizeFileName(session.name) + "_\(formatDate(session.startDate)).\(format.fileExtension)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        switch format {
        case .gpx:
            let content = GPXExporter.export(session: session)
            try content.write(to: url, atomically: true, encoding: .utf8)
        case .tcx:
            let content = TCXExporter.export(session: session)
            try content.write(to: url, atomically: true, encoding: .utf8)
        case .csv:
            let content = CSVExporter.export(session: session)
            try content.write(to: url, atomically: true, encoding: .utf8)
        case .fit:
            let data = FITExporter.export(session: session)
            try data.write(to: url)
        }

        return url
    }

    static func exportAll(sessions: [WorkoutSession], format: ExportFormat) -> URL? {
        guard !sessions.isEmpty else { return nil }
        let combined = sessions.map { CSVExporter.export(session: $0) }.joined(separator: "\n\n")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("RowPro_all_sessions.\(format.fileExtension)")
        try? combined.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func sanitizeFileName(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return name.unicodeScalars
            .filter { allowed.contains($0) }
            .map { String($0) }
            .joined()
            .prefix(50)
            .description
            .lowercased()
    }

    private func formatDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd_HHmmss"
        return f.string(from: date)
    }
}
