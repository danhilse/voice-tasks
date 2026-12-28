//
//  BulkTaskInputSheet.swift
//  test tasks
//
//  Created by Echo Roberts on 1/19/26.
//

import SwiftUI
import CoreData

struct BulkTaskInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.managedObjectContext) private var viewContext

    @State private var inputText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingError = false
    @State private var showingPreview = false
    @State private var parsedTasks: [ParsedTask] = []

    @StateObject private var speechService = SpeechRecognitionService()

    private let parsingService = TaskParsingService()

    var body: some View {
        NavigationView {
            ZStack {
                VStack(spacing: 0) {
                    inputSection
                    exampleSection
                }

                if isLoading {
                    loadingOverlay
                }
            }
            .navigationTitle("Add Multiple Tasks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Parse") {
                        parseInput()
                    }
                    .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                }
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage ?? "An unknown error occurred")
            }
            .onDisappear {
                // Covers Cancel, swipe-to-dismiss, and completion: stop the recorder,
                // release the audio session, and delete the temp file.
                speechService.cancel()
            }
            .sheet(isPresented: $showingPreview) {
                ParsedTasksPreviewSheet(
                    parsedTasks: parsedTasks,
                    onComplete: {
                        dismiss()
                    }
                )
            }
        }
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Describe your tasks in natural language")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Spacer()

                recordButton
            }
            .padding(.horizontal)
            .padding(.top)

            TextEditor(text: $inputText)
                .frame(minHeight: 200)
                .padding(8)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)
                .overlay(
                    Group {
                        if inputText.isEmpty && !speechService.isRecording {
                            Text("Buy groceries tomorrow, urgent meeting Monday, call dentist next week...")
                                .foregroundColor(.gray.opacity(0.5))
                                .padding(.horizontal, 28)
                                .padding(.top, 24)
                                .allowsHitTesting(false)
                        }
                    },
                    alignment: .topLeading
                )
                .overlay(
                    Group {
                        if speechService.isTranscribing {
                            transcribingOverlay
                        }
                    }
                )
        }
    }

    private var recordButton: some View {
        Button {
            handleRecordTap()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: speechService.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.title2)
                    .foregroundColor(speechService.isRecording ? .red : .blue)
                    .symbolEffect(.pulse, isActive: speechService.isRecording)

                if speechService.isRecording {
                    Text("Stop")
                        .font(.subheadline)
                        .foregroundColor(.red)
                }
            }
        }
        .disabled(isLoading || speechService.isTranscribing)
    }

    private var transcribingOverlay: some View {
        VStack(spacing: 8) {
            ProgressView()
            Text("Transcribing...")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGray6).opacity(0.9))
        .cornerRadius(12)
        .padding(.horizontal)
    }

    private var exampleSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tips")
                .font(.headline)
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 6) {
                tipRow(icon: "calendar", text: "Include dates: \"tomorrow\", \"next Monday\", \"Jan 25\"")
                tipRow(icon: "exclamationmark.triangle", text: "Set priority: \"urgent\", \"ASAP\", \"low priority\"")
                tipRow(icon: "list.bullet", text: "List multiple tasks separated by commas or new lines")
            }
            .padding(.horizontal)

            Spacer()
        }
        .padding(.top, 24)
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)
            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                Text("Analyzing tasks...")
                    .font(.headline)
            }
            .padding(32)
            .background(.regularMaterial)
            .cornerRadius(16)
        }
    }

    private func parseInput() {
        isLoading = true
        HapticManager.light()

        _Concurrency.Task {
            do {
                let tasks = try await parsingService.parseTasks(from: inputText)
                await MainActor.run {
                    parsedTasks = tasks
                    isLoading = false
                    HapticManager.success()
                    showingPreview = true
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    errorMessage = error.localizedDescription
                    HapticManager.warning()
                    showingError = true
                }
            }
        }
    }

    private func handleRecordTap() {
        if speechService.isRecording {
            stopRecordingAndTranscribe()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        _Concurrency.Task {
            // Check and request permissions if needed
            if !speechService.isAuthorized {
                let granted = await speechService.requestPermissions()
                guard granted else {
                    errorMessage = "Microphone and speech recognition permissions are required to dictate tasks."
                    showingError = true
                    return
                }
            }

            do {
                try speechService.startRecording()
                HapticManager.medium()
            } catch {
                errorMessage = error.localizedDescription
                HapticManager.warning()
                showingError = true
            }
        }
    }

    private func stopRecordingAndTranscribe() {
        guard let audioURL = speechService.stopRecording() else {
            errorMessage = "No audio was recorded."
            showingError = true
            return
        }

        HapticManager.light()

        _Concurrency.Task {
            do {
                let transcription = try await speechService.transcribeAudioFile(url: audioURL)

                // Append transcription to existing text
                if inputText.isEmpty {
                    inputText = transcription
                } else {
                    inputText += " " + transcription
                }

                HapticManager.success()
                speechService.cleanupAudioFile()
            } catch {
                errorMessage = error.localizedDescription
                HapticManager.warning()
                showingError = true
                speechService.cleanupAudioFile()
            }
        }
    }
}

#Preview {
    BulkTaskInputSheet()
        .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
