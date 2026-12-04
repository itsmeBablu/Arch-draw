import Foundation

/// Reads only the neutral plan from an extracted `.roomscan` directory package.
/// The caller is responsible for coordinating access to file-provider URLs.
public enum BauScanRoomPackage {
    public static let maximumPlanBytes = 16 * 1024 * 1024

    public static func readPlan(at url: URL) throws -> Data {
        guard url.isFileURL, url.pathExtension.lowercased() == "roomscan" else {
            throw ProjectError.invalid("Choose a Bau-Scan .roomscan package.")
        }
        let root = url.standardizedFileURL.resolvingSymlinksInPath()
        let rootInfo = try root.resourceValues(forKeys: [.isDirectoryKey])
        guard rootInfo.isDirectory == true else { throw ProjectError.invalid("The .roomscan package is not a directory.") }
        let target = root.appendingPathComponent("plan.json").resolvingSymlinksInPath().standardizedFileURL
        guard target.deletingLastPathComponent().path == root.standardizedFileURL.path else {
            throw ProjectError.invalid("The scan plan resolves outside its package.")
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: target.path)
        guard attributes[.type] as? FileAttributeType == .typeRegular,
              let size = (attributes[.size] as? NSNumber)?.int64Value,
              size >= 0, size <= Int64(maximumPlanBytes) else {
            throw ProjectError.invalid("The scan plan is not a regular file or is too large.")
        }
        let data = try Data(contentsOf: target)
        guard data.count <= maximumPlanBytes else { throw ProjectError.invalid("The scan plan is too large.") }
        return data
    }
}
