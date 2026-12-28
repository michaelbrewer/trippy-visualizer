import AudioDSP
import AVFoundation
import CoreAudio
import Foundation

public enum AudioSourceKind: Equatable, Hashable, Sendable {
    case systemAudio
    case inputDevice(AudioDeviceID)
}

public struct AudioInputDevice: Identifiable, Equatable, Hashable, Sendable {
    public let id: AudioDeviceID
    public let name: String
}

/// Captures live audio natively on macOS using:
/// 1. Core Audio Process Tap (`AudioHardwareCreateProcessTap`, macOS 14.2+) for zero-driver Mac system audio.
/// 2. Direct Core Audio HAL IOProc for any microphone or external audio interface.
/// Both feed the same lock-free/preallocated `StereoAudioRingBuffer` with zero heap allocations on the audio thread.
public final class AudioCaptureManager {
    public let ringBuffer: StereoAudioRingBuffer
    public var onStatusChange: ((String) -> Void)?
    public private(set) var didExcludeSelfProcess: Bool = false

    private let ioQueue = DispatchQueue(label: "com.trippyvisualizer.audio.io", qos: .userInteractive)
    private let stateLock = NSLock()

    private var activeSource: AudioSourceKind = .systemAudio
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var activeDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var defaultOutputListenerBlock: AudioObjectPropertyListenerBlock?
    private var isListeningForDefaultOutput = false

    // Preallocated scratch buffer for >2 channel downmix inside IOProc (avoids audio-thread allocations)
    private var downmixScratch = [Float](repeating: 0, count: 8192 * 2)

    public init(ringBuffer: StereoAudioRingBuffer = StereoAudioRingBuffer()) {
        self.ringBuffer = ringBuffer
    }

    deinit {
        stop()
    }

    public func start(source: AudioSourceKind) {
        stop()
        stateLock.lock()
        activeSource = source
        stateLock.unlock()

        switch source {
        case .systemAudio:
            startSystemAudioTap()
        case .inputDevice(let deviceID):
            requestMicrophoneIfNeededAndStart(deviceID: deviceID)
        }
    }

    public func stop() {
        removeDefaultOutputListener()

        stateLock.lock()
        let device = activeDeviceID
        let proc = ioProcID
        let agg = aggregateDeviceID
        let tap = tapID
        activeDeviceID = AudioObjectID(kAudioObjectUnknown)
        ioProcID = nil
        aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
        stateLock.unlock()

        if device != AudioObjectID(kAudioObjectUnknown), let proc {
            AudioDeviceStop(device, proc)
            AudioDeviceDestroyIOProcID(device, proc)
        }
        if agg != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyAggregateDevice(agg)
        }
        if tap != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyProcessTap(tap)
        }
    }

    /// Lists physical/virtual macOS input devices (microphones, USB audio interfaces, etc.).
    public static func listInputDevices() -> [AudioInputDevice] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr,
              size > 0
        else { return [] }

        let count = Int(size) / MemoryLayout<AudioDeviceID>.size
        var ids = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &ids) == noErr else {
            return []
        }

        return ids.compactMap { id -> AudioInputDevice? in
            guard hasInputStreams(deviceID: id) else { return nil }
            let name = deviceName(for: id) ?? "Audio Input \(id)"
            // Hide our own transient private aggregate tap if visible
            if name.hasPrefix("TrippyVisualizer System Tap") { return nil }
            return AudioInputDevice(id: id, name: name)
        }
    }

    public static func defaultInputDeviceID() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var id = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id) == noErr,
              id != AudioObjectID(kAudioObjectUnknown)
        else { return nil }
        return id
    }

    // MARK: - Native System Audio Process Tap (macOS 14.2+)

    private func startSystemAudioTap() {
        var excludedProcesses: [AudioObjectID] = []
        if let selfProcessObj = Self.translateCurrentProcessToAudioObject() {
            excludedProcesses.append(selfProcessObj)
        }
        didExcludeSelfProcess = !excludedProcesses.isEmpty

        let tapDesc = CATapDescription(stereoGlobalTapButExcludeProcesses: excludedProcesses)
        tapDesc.name = "TrippyVisualizer System Audio"
        tapDesc.uuid = UUID()
        tapDesc.isPrivate = true
        tapDesc.muteBehavior = .unmuted

        var createdTapID = AudioObjectID(kAudioObjectUnknown)
        let tapStatus = AudioHardwareCreateProcessTap(tapDesc, &createdTapID)
        guard tapStatus == noErr, createdTapID != AudioObjectID(kAudioObjectUnknown) else {
            notifyStatus("System audio tap failed (OSStatus \(tapStatus))")
            return
        }

        let tapUID = tapDesc.uuid.uuidString
        var aggregateDesc: [String: Any] = [
            kAudioAggregateDeviceNameKey: "TrippyVisualizer System Tap",
            kAudioAggregateDeviceUIDKey: "com.trippyvisualizer.tap.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapDriftCompensationKey: true,
                    kAudioSubTapUIDKey: tapUID
                ]
            ]
        ]

        // Clock the aggregate tap against the current default output device when available
        if let outputID = Self.defaultOutputDeviceID(),
           let outputUID = Self.deviceUID(for: outputID) {
            aggregateDesc[kAudioAggregateDeviceMainSubDeviceKey] = outputUID
            aggregateDesc[kAudioAggregateDeviceSubDeviceListKey] = [
                [kAudioSubDeviceUIDKey: outputUID]
            ]
        }

        var createdAggregateID = AudioObjectID(kAudioObjectUnknown)
        let aggStatus = AudioHardwareCreateAggregateDevice(aggregateDesc as CFDictionary, &createdAggregateID)
        guard aggStatus == noErr, createdAggregateID != AudioObjectID(kAudioObjectUnknown) else {
            AudioHardwareDestroyProcessTap(createdTapID)
            notifyStatus("Aggregate device failed (OSStatus \(aggStatus))")
            return
        }

        // Query tap stream format for exact sample rate
        if let asbd = Self.tapStreamFormat(tapID: createdTapID), asbd.mSampleRate > 0 {
            ringBuffer.setSampleRate(asbd.mSampleRate)
        } else if let rate = Self.deviceSampleRate(deviceID: createdAggregateID) {
            ringBuffer.setSampleRate(rate)
        }

        stateLock.lock()
        tapID = createdTapID
        aggregateDeviceID = createdAggregateID
        stateLock.unlock()

        installDefaultOutputListener()
        attachIOProcAndStart(deviceID: createdAggregateID, label: "System Audio")
    }

    private func requestMicrophoneIfNeededAndStart(deviceID: AudioDeviceID) {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            startInputDevice(deviceID: deviceID)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                guard let self else { return }
                if granted {
                    self.startInputDevice(deviceID: deviceID)
                } else {
                    self.notifyStatus("Microphone permission denied")
                }
            }
        default:
            notifyStatus("Grant Microphone access in System Settings")
        }
    }

    private func startInputDevice(deviceID: AudioDeviceID) {
        if let rate = Self.deviceSampleRate(deviceID: deviceID) {
            ringBuffer.setSampleRate(rate)
        }
        let name = Self.deviceName(for: deviceID) ?? "Audio Input"
        attachIOProcAndStart(deviceID: deviceID, label: name)
    }

    private func attachIOProcAndStart(deviceID: AudioDeviceID, label: String) {
        var procID: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, ioQueue) { [weak self] _, inInputData, _, _, _ in
            guard let self else { return }
            self.ingestAudioBufferList(inInputData)
        }

        guard status == noErr, let procID else {
            notifyStatus("Audio IOProc failed (OSStatus \(status))")
            stop()
            return
        }

        stateLock.lock()
        activeDeviceID = deviceID
        ioProcID = procID
        stateLock.unlock()

        let startStatus = AudioDeviceStart(deviceID, procID)
        if startStatus != noErr {
            notifyStatus("Audio start failed (OSStatus \(startStatus))")
            stop()
            return
        }

        notifyStatus("Listening: \(label)")
    }

    /// Real-time audio thread callback: handles interleaved stereo, planar stereo, mono, and multi-channel float32 buffers.
    private func ingestAudioBufferList(_ inputPtr: UnsafePointer<AudioBufferList>) {
        let bufferList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputPtr))
        guard !bufferList.isEmpty else { return }

        if bufferList.count >= 2,
           let lData = bufferList[0].mData,
           let rData = bufferList[1].mData,
           bufferList[0].mNumberChannels == 1,
           bufferList[1].mNumberChannels == 1 {
            // Non-interleaved (planar) stereo float32
            let frameCount = min(
                Int(bufferList[0].mDataByteSize),
                Int(bufferList[1].mDataByteSize)
            ) / MemoryLayout<Float>.size
            guard frameCount > 0 else { return }
            let lPtr = lData.assumingMemoryBound(to: Float.self)
            let rPtr = rData.assumingMemoryBound(to: Float.self)
            ringBuffer.writePlanar(left: lPtr, right: rPtr, frameCount: frameCount)
            return
        }

        // Single buffer (interleaved stereo, mono, or multi-channel)
        let first = bufferList[0]
        guard let data = first.mData, first.mDataByteSize > 0 else { return }
        let channels = max(1, Int(first.mNumberChannels))
        let totalFloats = Int(first.mDataByteSize) / MemoryLayout<Float>.size
        let frameCount = totalFloats / channels
        guard frameCount > 0 else { return }

        let floatPtr = data.assumingMemoryBound(to: Float.self)
        if channels == 2 {
            ringBuffer.writeInterleaved(floatPtr, frameCount: frameCount)
        } else if channels == 1 {
            ringBuffer.writePlanar(left: floatPtr, right: floatPtr, frameCount: frameCount)
        } else {
            let maxFrames = downmixScratch.count / 2
            let count = min(frameCount, maxFrames)
            downmixScratch.withUnsafeMutableBufferPointer { dst in
                guard let base = dst.baseAddress else { return }
                for i in 0..<count {
                    base[i * 2] = floatPtr[i * channels]
                    base[i * 2 + 1] = floatPtr[i * channels + 1]
                }
                ringBuffer.writeInterleaved(base, frameCount: count)
            }
        }
    }

    // MARK: - Default Output Change Auto-Restart

    private func installDefaultOutputListener() {
        guard !isListeningForDefaultOutput else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self else { return }
            self.stateLock.lock()
            let isSystem = self.activeSource == .systemAudio
            self.stateLock.unlock()
            guard isSystem else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self else { return }
                self.start(source: .systemAudio)
            }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
        if status == noErr {
            defaultOutputListenerBlock = block
            isListeningForDefaultOutput = true
        }
    }

    private func removeDefaultOutputListener() {
        guard isListeningForDefaultOutput, let block = defaultOutputListenerBlock else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
        defaultOutputListenerBlock = nil
        isListeningForDefaultOutput = false
    }

    private func notifyStatus(_ message: String) {
        DispatchQueue.main.async { [weak self] in
            self?.onStatusChange?(message)
        }
    }

    // MARK: - Core Audio Property Helpers

    private static func translateCurrentProcessToAudioObject() -> AudioObjectID? {
        var pid = ProcessInfo.processInfo.processIdentifier
        var processObject = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            UInt32(MemoryLayout<pid_t>.size),
            &pid,
            &size,
            &processObject
        )
        guard status == noErr, processObject != AudioObjectID(kAudioObjectUnknown) else { return nil }
        return processObject
    }

    private static func defaultOutputDeviceID() -> AudioDeviceID? {
        var id = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id) == noErr,
              id != AudioObjectID(kAudioObjectUnknown)
        else { return nil }
        return id
    }

    private static func deviceUID(for deviceID: AudioDeviceID) -> String? {
        var cfStr: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &cfStr) == noErr,
              let uid = cfStr?.takeRetainedValue() as String?
        else { return nil }
        return uid
    }

    private static func deviceName(for deviceID: AudioDeviceID) -> String? {
        var cfStr: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &cfStr) == noErr,
              let name = cfStr?.takeRetainedValue() as String?
        else { return nil }
        return name
    }

    private static func hasInputStreams(deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size) == noErr else { return false }
        return size > 0
    }

    private static func tapStreamFormat(tapID: AudioObjectID) -> AudioStreamBasicDescription? {
        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &asbd) == noErr else { return nil }
        return asbd
    }

    private static func deviceSampleRate(deviceID: AudioDeviceID) -> Double? {
        var rate: Float64 = 0
        var size = UInt32(MemoryLayout<Float64>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &rate) == noErr, rate > 0 else {
            return nil
        }
        return rate
    }
}
