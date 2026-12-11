import Foundation
import CoreAudio
import AudioToolbox

/// Observes the system's default output device. Fires when the user switches
/// outputs — typical events: AirPods/headphones connected or disconnected,
/// Bluetooth speaker connected, HDMI display audio selected. The NotchController
/// uses this to show a brief "connected" live activity.
final class DeviceMonitor: ObservableObject {

    struct Device: Equatable {
        var id: AudioDeviceID
        var name: String
        var transport: Transport

        enum Transport: Equatable {
            case bluetooth
            case usb
            case airplay
            case builtIn
            case hdmi
            case aggregate
            case unknown

            /// Suitable SF Symbol for this device transport.
            var symbol: String {
                switch self {
                case .bluetooth: return "airpodspro"   // AirPods-ish glyph
                case .usb, .aggregate: return "headphones"
                case .airplay: return "airplayaudio"
                case .builtIn: return "laptopcomputer"
                case .hdmi: return "display"
                case .unknown: return "speaker.wave.2.fill"
                }
            }

            var humanLabel: String {
                switch self {
                case .bluetooth: return "Connected"
                case .usb, .aggregate: return "Connected"
                case .airplay: return "AirPlay"
                case .builtIn: return "Now Playing"
                case .hdmi: return "Connected"
                case .unknown: return "Connected"
                }
            }
        }
    }

    @Published private(set) var currentDevice: Device?

    /// Fires when the active output device changes. First attachment is
    /// suppressed so the app launching doesn't trigger a HUD.
    var onDeviceChanged: ((Device) -> Void)?

    private var defaultDeviceListener: AudioObjectPropertyListenerBlock?
    private var ignoreFirst = true

    init() {
        attachSystemListener()
        readInitialDevice()
    }

    // MARK: - System default-device listener

    private func attachSystemListener() {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.handleDeviceChange()
            }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &addr, DispatchQueue.main, block
        )
        if status == noErr {
            defaultDeviceListener = block
        }
    }

    private func readInitialDevice() {
        currentDevice = Self.currentOutputDevice()
        ignoreFirst = false
    }

    private func handleDeviceChange() {
        guard let new = Self.currentOutputDevice() else { return }
        let old = currentDevice
        currentDevice = new
        if ignoreFirst {
            ignoreFirst = false
            return
        }
        if old?.id != new.id {
            onDeviceChanged?(new)
        }
    }

    // MARK: - Device discovery

    private static func currentOutputDevice() -> Device? {
        var id: AudioDeviceID = kAudioDeviceUnknown
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &addr, 0, nil, &size, &id
        ) == noErr else { return nil }

        let name = deviceName(id) ?? "Audio Output"
        let transport = deviceTransport(id)
        return Device(id: id, name: name, transport: transport)
    }

    private static func deviceName(_ id: AudioDeviceID) -> String? {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<CFString?>.size)
        let status = AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &name)
        if status != noErr { return nil }
        return name?.takeRetainedValue() as String?
    }

    private static func deviceTransport(_ id: AudioDeviceID) -> Device.Transport {
        var transport: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &transport) == noErr else {
            return .unknown
        }

        switch transport {
        case kAudioDeviceTransportTypeBluetooth,
             kAudioDeviceTransportTypeBluetoothLE:
            return .bluetooth
        case kAudioDeviceTransportTypeUSB:
            return .usb
        case kAudioDeviceTransportTypeAirPlay:
            return .airplay
        case kAudioDeviceTransportTypeBuiltIn:
            return .builtIn
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort:
            return .hdmi
        case kAudioDeviceTransportTypeAggregate:
            return .aggregate
        default:
            return .unknown
        }
    }
}
