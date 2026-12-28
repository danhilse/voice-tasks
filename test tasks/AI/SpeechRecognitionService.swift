//
//  SpeechRecognitionService.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import Foundation
import Speech
import AVFoundation
import Combine

enum SpeechRecognitionError: LocalizedError {
    case notAuthorized
    case recognizerUnavailable
    case recordingFailed(String)
    case transcriptionFailed(String)
    case noAudioFile

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Speech recognition is not authorized. Please enable it in Settings."
        case .recognizerUnavailable:
            return "Speech recognition is not available on this device."
        case .recordingFailed(let message):
            return "Recording failed: \(message)"
        case .transcriptionFailed(let message):
            return "Transcription failed: \(message)"
        case .noAudioFile:
            return "No audio file to transcribe."
        }
    }
}

@MainActor
class SpeechRecognitionService: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var isTranscribing = false
    @Published var authorizationStatus: SFSpeechRecognizerAuthorizationStatus = .notDetermined
    @Published var microphoneAuthorized = false

    private var audioRecorder: AVAudioRecorder?
    private var audioFileURL: URL?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale.current)

    override init() {
        super.init()
        checkAuthorizationStatus()
    }

    func checkAuthorizationStatus() {
        authorizationStatus = SFSpeechRecognizer.authorizationStatus()

        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            microphoneAuthorized = true
        default:
            microphoneAuthorized = false
        }
    }

    func requestPermissions() async -> Bool {
        // Request speech recognition permission
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }

        authorizationStatus = speechStatus

        guard speechStatus == .authorized else {
            return false
        }

        // Request microphone permission
        let micStatus = await AVAudioApplication.requestRecordPermission()
        microphoneAuthorized = micStatus

        return micStatus
    }

    var isAuthorized: Bool {
        authorizationStatus == .authorized && microphoneAuthorized
    }

    func startRecording() throws {
        // Discard any file left over from a previous recording
        cleanupAudioFile()

        let tempDir = FileManager.default.temporaryDirectory
        let fileName = "task_dictation_\(UUID().uuidString).m4a"
        audioFileURL = tempDir.appendingPathComponent(fileName)

        guard let url = audioFileURL else {
            throw SpeechRecognitionError.recordingFailed("Could not create audio file URL")
        }

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try audioSession.setActive(true)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        audioRecorder = try AVAudioRecorder(url: url, settings: settings)
        audioRecorder?.record()
        isRecording = true
    }

    func stopRecording() -> URL? {
        audioRecorder?.stop()
        isRecording = false

        let audioSession = AVAudioSession.sharedInstance()
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)

        return audioFileURL
    }

    func transcribeAudioFile(url: URL) async throws -> String {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw SpeechRecognitionError.recognizerUnavailable
        }

        guard authorizationStatus == .authorized else {
            throw SpeechRecognitionError.notAuthorized
        }

        isTranscribing = true
        defer {
            isTranscribing = false
            recognitionTask = nil
        }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false

        // Prefer on-device recognition for privacy/speed when available
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        // The recognizer can call back more than once (e.g. a final result followed by
        // an error, or an error after cancellation). Only the first terminal callback resumes.
        let resumeOnce = ResumeOnce()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
                recognitionTask = recognizer.recognitionTask(with: request) { result, error in
                    if let result, result.isFinal {
                        let transcription = result.bestTranscription.formattedString
                        resumeOnce.run { continuation.resume(returning: transcription) }
                    } else if let error {
                        resumeOnce.run {
                            continuation.resume(throwing: SpeechRecognitionError.transcriptionFailed(error.localizedDescription))
                        }
                    }
                }
            }
        } onCancel: {
            _Concurrency.Task { @MainActor in self.recognitionTask?.cancel() }
        }
    }

    /// Stops any in-progress recording or transcription and deletes the temp audio file.
    /// Safe to call at any time (e.g. when the dictation sheet is dismissed).
    func cancel() {
        recognitionTask?.cancel()
        recognitionTask = nil

        if isRecording {
            audioRecorder?.stop()
            isRecording = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        audioRecorder = nil

        cleanupAudioFile()
    }

    func cleanupAudioFile() {
        guard let url = audioFileURL else { return }
        try? FileManager.default.removeItem(at: url)
        audioFileURL = nil
    }
}

/// Thread-safe one-shot guard for resuming a continuation from a callback
/// that may fire more than once.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func run(_ body: () -> Void) {
        lock.lock()
        let shouldRun = !done
        done = true
        lock.unlock()
        if shouldRun { body() }
    }
}
