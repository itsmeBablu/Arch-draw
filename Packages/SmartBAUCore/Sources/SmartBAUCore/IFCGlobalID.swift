import Foundation

/// Fixed values are part of the experimental export's identity mapping.
enum IFCIdentityRole: UInt8 {
    case ground = 0, site, building, projectSite, siteBuilding, buildingStoreys
    case storeyContents, openingVoid, voidRelationship, fillingRelationship
    case wallQuantities, wallQuantitiesRelationship
}

/// IFC's 22-character representation of a 128-bit UUID and stable mappings
/// for generated IFC identities. This does not validate IFC models.
public enum IFCGlobalID {
    private static let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_$")

    /// Stable one-to-one mapping for the reserved ground level, which otherwise
    /// has the same model UUID in every project. Do not change this mapping for
    /// existing exports. The exporter checks for collisions with model IDs.
    public static func groundStoreyUUID(projectID: UUID) -> UUID {
        derivedUUID(base: projectID, role: .ground)
    }

    static func derivedUUID(base: UUID, role: IFCIdentityRole) -> UUID {
        let input = withUnsafeBytes(of: base.uuid) { Array($0) }
        // XOR is bijective; bytes 6 and 8 stay unchanged to preserve UUID version/variant.
        let mask: [UInt8] = [0x53, 0x6d, 0x61, 0x72, 0x74, 0x42, 0, 0x55, 0, 0x41, 0x72, 0x63, 0x68, 0x47, 0x72, 0x64 ^ role.rawValue]
        let b = zip(input, mask).map { $0 ^ $1 }
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    public static func encode(_ uuid: UUID) -> String {
        let bytes = withUnsafeBytes(of: uuid.uuid) { Array($0) }
        var result = ""
        for digit in 0..<22 {
            var value = 0
            for bit in 0..<6 {
                let source = digit * 6 + bit - 4 // Four leading zero bits in the 132-bit encoding.
                value <<= 1
                if source >= 0 { value |= Int((bytes[source / 8] >> (7 - source % 8)) & 1) }
            }
            result.append(alphabet[value])
        }
        return result
    }

    public static func decode(_ value: String) -> UUID? {
        let characters = Array(value)
        guard characters.count == 22 else { return nil }
        let digits = characters.compactMap { alphabet.firstIndex(of: $0) }
        guard digits.count == 22, digits[0] < 4 else { return nil }
        var bytes = [UInt8](repeating: 0, count: 16)
        for bit in 0..<128 {
            let source = bit + 4
            let value = (digits[source / 6] >> (5 - source % 6)) & 1
            bytes[bit / 8] |= UInt8(value << (7 - bit % 8))
        }
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}
