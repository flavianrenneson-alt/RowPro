import Foundation
import CoreLocation

struct TCXExporter {

    static func export(session: WorkoutSession) -> String {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <TrainingCenterDatabase
            xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2"
            xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
            xsi:schemaLocation="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2 http://www.garmin.com/xmlschemas/TrainingCenterDatabasev2.xsd">
          <Activities>
            <Activity Sport="Other">
              <Id>\(df.string(from: session.startDate))</Id>
              <Lap StartTime="\(df.string(from: session.startDate))">
                <TotalTimeSeconds>\(String(format: "%.1f", session.duration))</TotalTimeSeconds>
                <DistanceMeters>\(String(format: "%.1f", session.distance))</DistanceMeters>
                <Calories>\(Int(session.calories))</Calories>
                <Intensity>Active</Intensity>
                <TriggerMethod>Manual</TriggerMethod>

        """

        if session.averageHeartRate > 0 {
            xml += "          <AverageHeartRateBpm><Value>\(Int(session.averageHeartRate))</Value></AverageHeartRateBpm>\n"
        }
        if session.maxHeartRate > 0 {
            xml += "          <MaximumHeartRateBpm><Value>\(Int(session.maxHeartRate))</Value></MaximumHeartRateBpm>\n"
        }

        xml += "          <Track>\n"

        let hrLookup = Dictionary(grouping: session.heartRatePoints) { Int($0.timestamp.timeIntervalSince1970) }
        let srLookup = Dictionary(grouping: session.strokeRatePoints) { Int($0.timestamp.timeIntervalSince1970) }

        var cumulativeDistance: Double = 0
        var prevLocation: CLLocation?

        for point in session.locationPoints {
            let loc = point.clLocation
            if let prev = prevLocation {
                cumulativeDistance += loc.distance(from: prev)
            }
            prevLocation = loc

            let key = Int(point.timestamp.timeIntervalSince1970)

            xml += "            <Trackpoint>\n"
            xml += "              <Time>\(df.string(from: point.timestamp))</Time>\n"
            xml += "              <Position>\n"
            xml += "                <LatitudeDegrees>\(point.latitude)</LatitudeDegrees>\n"
            xml += "                <LongitudeDegrees>\(point.longitude)</LongitudeDegrees>\n"
            xml += "              </Position>\n"
            xml += "              <AltitudeMeters>\(String(format: "%.1f", point.altitude))</AltitudeMeters>\n"
            xml += "              <DistanceMeters>\(String(format: "%.1f", cumulativeDistance))</DistanceMeters>\n"
            if let hr = hrLookup[key]?.last {
                xml += "              <HeartRateBpm><Value>\(Int(hr.bpm))</Value></HeartRateBpm>\n"
            }
            if let sr = srLookup[key]?.last {
                xml += "              <Cadence>\(Int(sr.strokesPerMinute))</Cadence>\n"
            }
            xml += "              <Extensions>\n"
            xml += "                <ns3:TPX xmlns:ns3=\"http://www.garmin.com/xmlschemas/ActivityExtension/v2\">\n"
            xml += "                  <ns3:Speed>\(String(format: "%.2f", point.speed))</ns3:Speed>\n"
            xml += "                </ns3:TPX>\n"
            xml += "              </Extensions>\n"
            xml += "            </Trackpoint>\n"
        }

        xml += """
                  </Track>
                </Lap>
                <Notes>\(escapeXML(session.name))</Notes>
              </Activity>
            </Activities>
          </TrainingCenterDatabase>

        """

        return xml
    }

    private static func escapeXML(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
