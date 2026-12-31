import Foundation
import CoreLocation

struct FITExporter {

    private static let fitEpoch: Date = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal.date(from: DateComponents(year: 1989, month: 12, day: 31))!
    }()

    private static func fitTimestamp(_ date: Date) -> UInt32 {
        UInt32(date.timeIntervalSince(fitEpoch))
    }

    static func export(session: WorkoutSession) -> Data {
        var records = Data()

        // --- Definition + Data: file_id (mesg 0) ---
        records.append(definitionMessage(localId: 0, globalMesgNum: 0, fields: [
            (fieldNum: 0, size: 1, baseType: 0x00),  // type: enum
            (fieldNum: 1, size: 2, baseType: 0x84),  // manufacturer: uint16
            (fieldNum: 3, size: 4, baseType: 0x86),  // serial_number: uint32z
            (fieldNum: 4, size: 4, baseType: 0x86),  // time_created: uint32
        ]))
        var fileId = Data()
        fileId.append(UInt8(4)) // type = activity
        fileId.appendLittleEndian(UInt16(1)) // manufacturer = Garmin (placeholder)
        fileId.appendLittleEndian(UInt32(12345)) // serial
        fileId.appendLittleEndian(fitTimestamp(session.startDate))
        records.append(dataMessage(localId: 0, payload: fileId))

        // --- Definition: record (mesg 20) ---
        records.append(definitionMessage(localId: 1, globalMesgNum: 20, fields: [
            (fieldNum: 253, size: 4, baseType: 0x86),  // timestamp
            (fieldNum: 0,   size: 4, baseType: 0x85),  // position_lat: sint32 (semicircles)
            (fieldNum: 1,   size: 4, baseType: 0x85),  // position_long: sint32
            (fieldNum: 2,   size: 4, baseType: 0x86),  // altitude: uint32 (scaled)
            (fieldNum: 3,   size: 1, baseType: 0x02),  // heart_rate: uint8
            (fieldNum: 4,   size: 1, baseType: 0x02),  // cadence: uint8
            (fieldNum: 5,   size: 4, baseType: 0x86),  // distance: uint32 (scaled *100)
            (fieldNum: 6,   size: 2, baseType: 0x84),  // speed: uint16 (scaled *1000)
        ]))

        // --- Data: record for each point ---
        let hrLookup = Dictionary(grouping: session.heartRatePoints) { Int($0.timestamp.timeIntervalSince1970) }
        let srLookup = Dictionary(grouping: session.strokeRatePoints) { Int($0.timestamp.timeIntervalSince1970) }
        var cumulativeDistance: Double = 0
        var prevLoc: CLLocation?
        for point in session.locationPoints {
            let loc = point.clLocation
            if let prev = prevLoc { cumulativeDistance += loc.distance(from: prev) }
            prevLoc = loc
            let key = Int(point.timestamp.timeIntervalSince1970)
            let hr = hrLookup[key]?.last?.bpm ?? 0
            let sr = srLookup[key]?.last?.strokesPerMinute ?? 0
            var rec = Data()
            rec.appendLittleEndian(fitTimestamp(point.timestamp))
            rec.appendLittleEndian(degreesToSemicircles(point.latitude))
            rec.appendLittleEndian(degreesToSemicircles(point.longitude))
            rec.appendLittleEndian(UInt32((point.altitude + 500.0) * 5.0))
            rec.append(UInt8(min(255, Int(hr))))
            rec.append(UInt8(min(255, Int(sr))))
            rec.appendLittleEndian(UInt32(cumulativeDistance * 100.0))
            rec.appendLittleEndian(UInt16(min(65535, Int(point.speed * 1000.0))))
            records.append(dataMessage(localId: 1, payload: rec))
        }

        // --- Definition + Data: session (mesg 18) ---
        records.append(definitionMessage(localId: 2, globalMesgNum: 18, fields: [
            (fieldNum: 253, size: 4, baseType: 0x86),  // timestamp
            (fieldNum: 2,   size: 4, baseType: 0x86),  // start_time
            (fieldNum: 7,   size: 4, baseType: 0x86),  // total_elapsed_time (ms)
            (fieldNum: 9,   size: 4, baseType: 0x86),  // total_distance (*100)
            (fieldNum: 11,  size: 2, baseType: 0x84),  // total_calories
            (fieldNum: 5,   size: 1, baseType: 0x00),  // sport: enum
        ]))
        var sess = Data()
        sess.appendLittleEndian(fitTimestamp(session.endDate ?? Date()))
        sess.appendLittleEndian(fitTimestamp(session.startDate))
        sess.appendLittleEndian(UInt32(session.duration * 1000.0))
        sess.appendLittleEndian(UInt32(session.distance * 100.0))
        sess.appendLittleEndian(UInt16(min(65535, Int(session.calories))))
        sess.append(UInt8(15)) // sport = rowing
        records.append(dataMessage(localId: 2, payload: sess))

        // --- Build full file ---
        let dataSize = UInt32(records.count)
        var file = Data()
        // Header (14 bytes)
        file.append(UInt8(14)) // header size
        file.append(UInt8(20)) // protocol version 2.0
        file.appendLittleEndian(UInt16(2100)) // profile version 21.00
        file.appendLittleEndian(dataSize)
        file.append(contentsOf: [0x2E, 0x46, 0x49, 0x54]) // ".FIT"
        let headerCRC = crc16(Data(file.prefix(12)))
        file.appendLittleEndian(headerCRC)
        // Records
        file.append(records)
        // File CRC
        let fileCRC = crc16(file)
        file.appendLittleEndian(fileCRC)

        return file
    }

    // MARK: - FIT message encoding

    private static func definitionMessage(
        localId: UInt8,
        globalMesgNum: UInt16,
        fields: [(fieldNum: UInt8, size: UInt8, baseType: UInt8)]
    ) -> Data {
        var data = Data()
        data.append(0x40 | (localId & 0x0F)) // record header: definition
        data.append(0) // reserved
        data.append(0) // architecture: little-endian
        data.appendLittleEndian(globalMesgNum)
        data.append(UInt8(fields.count))
        for f in fields {
            data.append(f.fieldNum)
            data.append(f.size)
            data.append(f.baseType)
        }
        return data
    }

    private static func dataMessage(localId: UInt8, payload: Data) -> Data {
        var data = Data()
        data.append(localId & 0x0F) // record header: data
        data.append(payload)
        return data
    }

    private static func degreesToSemicircles(_ degrees: Double) -> Int32 {
        Int32(degrees * (Double(Int32.max) / 180.0))
    }

    // MARK: - CRC-16

    private static func crc16(_ data: Data) -> UInt16 {
        let table: [UInt16] = [
            0x0000, 0xCC01, 0xD801, 0x1400, 0xF001, 0x3C00, 0x2800, 0xE401,
            0xA001, 0x6C00, 0x7800, 0xB401, 0x5000, 0x9C01, 0x8801, 0x4400
        ]
        var crc: UInt16 = 0
        for byte in data {
            var tmp = table[Int(crc & 0xF)]
            crc = (crc >> 4) & 0x0FFF
            crc = crc ^ tmp ^ table[Int(byte & 0xF)]
            tmp = table[Int(crc & 0xF)]
            crc = (crc >> 4) & 0x0FFF
            crc = crc ^ tmp ^ table[Int((byte >> 4) & 0xF)]
        }
        return crc
    }
}

// MARK: - Data helpers

private extension Data {
    mutating func appendLittleEndian(_ value: UInt16) {
        var v = value.littleEndian
        append(contentsOf: withUnsafeBytes(of: &v) { Array($0) })
    }

    mutating func appendLittleEndian(_ value: UInt32) {
        var v = value.littleEndian
        append(contentsOf: withUnsafeBytes(of: &v) { Array($0) })
    }

    mutating func appendLittleEndian(_ value: Int32) {
        var v = value.littleEndian
        append(contentsOf: withUnsafeBytes(of: &v) { Array($0) })
    }
}
