import Foundation
import CoreLocation

struct GPXExporter {

    static func export(session: WorkoutSession) -> String {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let hrLookup = Dictionary(grouping: session.heartRatePoints) { Int($0.timestamp.timeIntervalSince1970) }
        let srLookup = Dictionary(grouping: session.strokeRatePoints) { Int($0.timestamp.timeIntervalSince1970) }

        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="RowPro"
             xmlns="http://www.topografix.com/GPX/1/1"
             xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
             xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1"
             xsi:schemaLocation="http://www.topografix.com/GPX/1/1 http://www.topografix.com/GPX/1/1/gpx.xsd">
          <metadata>
            <name>\(escapeXML(session.name))</name>
            <desc>Rowing session - \(formatDuration(session.duration))</desc>
            <time>\(df.string(from: session.startDate))</time>
          </metadata>
          <trk>
            <name>\(escapeXML(session.name))</name>
            <type>Rowing</type>
            <trkseg>

        """

        for point in session.locationPoints {
            let key = Int(point.timestamp.timeIntervalSince1970)

            xml += "      <trkpt lat=\"\(point.latitude)\" lon=\"\(point.longitude)\">\n"
            xml += "        <ele>\(String(format: "%.1f", point.altitude))</ele>\n"
            xml += "        <time>\(df.string(from: point.timestamp))</time>\n"
            xml += "        <extensions>\n"
            xml += "          <gpxtpx:TrackPointExtension>\n"
            if let hr = hrLookup[key]?.last {
                xml += "            <gpxtpx:hr>\(Int(hr.bpm))</gpxtpx:hr>\n"
            }
            if let sr = srLookup[key]?.last {
                xml += "            <gpxtpx:cad>\(Int(sr.strokesPerMinute))</gpxtpx:cad>\n"
            }
            xml += "            <gpxtpx:speed>\(String(format: "%.2f", point.speed))</gpxtpx:speed>\n"
            xml += "          </gpxtpx:TrackPointExtension>\n"
            xml += "        </extensions>\n"
            xml += "      </trkpt>\n"
        }

        xml += """
            </trkseg>
          </trk>
        </gpx>

        """

        return xml
    }

    private static func escapeXML(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "'", with: "&apos;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func formatDuration(_ duration: TimeInterval) -> String {
        let h = Int(duration) / 3600
        let m = (Int(duration) % 3600) / 60
        let s = Int(duration) % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}
