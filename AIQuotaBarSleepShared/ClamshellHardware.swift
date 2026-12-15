import Foundation
import IOKit

public enum ClamshellHardware {
    // The kernel publishes this property on hardware with a physical lid.
    // An open lid is false; an absent property means there is no lid.
    public static let isSupported = lidIsClosed() != nil

    public static func lidIsClosed() -> Bool? {
        let service = IOServiceGetMatchingService(
            kIOMainPortDefault,
            IOServiceMatching("IOPMrootDomain")
        )
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }

        return IORegistryEntryCreateCFProperty(
            service,
            "AppleClamshellState" as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue() as? Bool
    }
}
