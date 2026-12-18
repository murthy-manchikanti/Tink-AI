import SwiftUI
import SwiftUIMath
import UniformTypeIdentifiers
import Vision
import PDFKit

private struct ChatMessage: Identifiable {
    let id = UUID()
    let content: String
    let isUser: Bool
}

private struct ChatSession: Identifiable {
    let id = UUID()
    var title = "New chat"
    var context = ChatContext()
    var messages: [ChatMessage] = []
    var attachment: Attachment?
    var isUploading = false
    var uploadError: String?
}

private struct Attachment: Sendable {
    let name: String
    let text: String
}

private let ink = Color(red: 0.09, green: 0.13, blue: 0.21)
private let accent = Color(red: 0.24, green: 0.37, blue: 0.88)
private let mint = Color(red: 0.67, green: 0.94, blue: 0.82)

struct ContentView: View {
    @AppStorage("solverOnly") private var solverOnly = false
    @State private var engine = LLMEngine()
    @State private var query = ""
    @State private var sessions = [ChatSession()]
    @State private var selection: UUID?
    @State private var respondingTo: UUID?
    @State private var responseTask: Task<Void, Never>?
    @State private var isStopping = false
    @State private var importingFor: UUID?
    @State private var showImporter = false
    @State private var loadingModel = true
    @FocusState private var composerFocused: Bool

    private var session: ChatSession? {
        sessions.first { $0.id == selection }
    }

    private var canSend: Bool {
        !loadingModel && respondingTo == nil && session?.isUploading == false
            && !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 210, ideal: 238)
        } detail: {
            VStack(spacing: 0) {
                header
                Divider()
                conversation
                composer
            }
            .background(Color(nsColor: .controlBackgroundColor))
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 740, minHeight: 540)
        .tint(accent)
        .onAppear { if selection == nil { selection = sessions.first?.id } }
        .task { await loadModel() }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, .pdf, .image],
                      onCompletion: importFile)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 11) {
                Image("LoadingLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Tink").font(.system(size: 23, weight: .bold, design: .rounded))
                    Text("Math & physics tutor").font(.caption).foregroundStyle(.white.opacity(0.72))
                }
            }

            Button(action: newChat) {
                Label("New chat", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(11)
                    .foregroundStyle(ink)
                    .background(mint, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("n", modifiers: .command)

            VStack(alignment: .leading, spacing: 8) {
                Text("Chats")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.68))
                    .padding(.leading, 8)
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(sessions.reversed()) { chat in
                            Button {
                                selection = chat.id
                            } label: {
                                HStack(spacing: 9) {
                                    Image(systemName: "bubble.left")
                                        .foregroundStyle(chat.id == selection ? mint : .white.opacity(0.65))
                                    Text(chat.title).lineLimit(1)
                                    Spacer(minLength: 0)
                                    if chat.attachment != nil {
                                        Image(systemName: "paperclip").font(.caption)
                                    }
                                }
                                .padding(9)
                                .background(.white.opacity(chat.id == selection ? 0.15 : 0),
                                            in: RoundedRectangle(cornerRadius: 8))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Delete chat", role: .destructive) { deleteChat(chat.id) }
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(.white)
        .background(ink)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text(session?.title ?? "New chat")
                .font(.headline)
                .lineLimit(1)
            Spacer()
            if loadingModel {
                ProgressView().controlSize(.small)
                Text(engine.statusMessage).foregroundStyle(.secondary)
            } else if engine.isModelAvailable {
                Toggle("Solver only", isOn: $solverOnly)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(respondingTo != nil)
                    .help("Skip Gemma and use only built-in calculations. Attachments require Gemma.")
                    .onChange(of: solverOnly) { _, enabled in
                        if enabled { engine.releaseModel() }
                    }
            } else {
                Button("Retry model load") {
                    loadingModel = true
                    Task { await loadModel() }
                }
            }
        }
        .font(.caption)
        .padding(.horizontal, 24)
        .padding(.vertical, 13)
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    if let session, session.messages.isEmpty {
                        welcome
                    }
                    if let session {
                        ForEach(session.messages) { message in
                            messageView(message.content, isUser: message.isUser)
                        }
                    }
                    if respondingTo == selection, respondingTo != nil {
                        if engine.outputText.isEmpty {
                            HStack(spacing: 9) {
                                ProgressView().controlSize(.small)
                                Text("Working through the problem…").foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        } else {
                            messageView(engine.outputText, isUser: false)
                        }
                    }
                    Color.clear.frame(height: 1).id("latest")
                }
                .frame(maxWidth: 770)
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: engine.outputText) { _, _ in
                if respondingTo == selection { proxy.scrollTo("latest", anchor: .bottom) }
            }
            .onChange(of: session?.messages.count) { _, _ in
                proxy.scrollTo("latest", anchor: .bottom)
            }
            .onChange(of: selection) { _, _ in
                if session?.messages.isEmpty == false { proxy.scrollTo("latest", anchor: .bottom) }
            }
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 28) {
                    welcomeText
                    Spacer(minLength: 8)
                    Math(#"\int_0^1 x^2\,dx = \frac{1}{3}"#)
                        .mathFont(.init(name: .latinModern, size: 29))
                        .foregroundStyle(mint)
                        .fixedSize()
                        .accessibilityHidden(true)
                }
                welcomeText
            }
            .padding(25)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 20)
                    .fill(LinearGradient(colors: [ink, Color(red: 0.19, green: 0.26, blue: 0.51)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }

            Text("Try a problem").font(.subheadline.weight(.semibold))
            HStack(spacing: 10) {
                example("Differentiation", icon: "function", prompt: "Differentiate x² sin(x) using the product rule.")
                example("Integration", icon: "chart.xyaxis.line", prompt: "Find the area under y = x² from x = 0 to x = 1.")
                example("Physics", icon: "atom", prompt: "How far does a ball travel when thrown at 20 m/s at a 30° angle on level ground?")
            }
        }
    }

    private var welcomeText: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("What are you working on?")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Ask a math or physics question, or attach a worksheet.")
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    private func example(_ title: String, icon: String, prompt: String) -> some View {
        Button {
            query = prompt
            composerFocused = true
        } label: {
            HStack(spacing: 7) {
                Image(systemName: icon).foregroundStyle(.primary)
                Text(title).fontWeight(.medium)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func messageView(_ text: String, isUser: Bool) -> some View {
        VStack(alignment: isUser ? .trailing : .leading, spacing: 8) {
            Label(isUser ? "You" : "Tink", systemImage: isUser ? "person.crop.circle" : "function")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            MathMessageView(text: text)
                .padding(14)
                .background(.primary.opacity(isUser ? 0.09 : 0.045), in: RoundedRectangle(cornerRadius: 14))
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !loadingModel && !engine.isModelAvailable {
                Label(engine.statusMessage, systemImage: "exclamationmark.circle")
                    .font(.caption).foregroundStyle(.red)
            }
            if let session {
                if session.isUploading {
                    ProgressView("Reading attachment…").controlSize(.small)
                }
                if let error = session.uploadError {
                    Label(error, systemImage: "exclamationmark.circle")
                        .font(.caption).foregroundStyle(.red)
                }
                if let file = session.attachment {
                    HStack(spacing: 7) {
                        Label(file.name, systemImage: "doc.text")
                            .lineLimit(1)
                        Button {
                            updateChat(session.id) {
                                $0.attachment = nil
                                $0.uploadError = nil
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove attachment")
                        .disabled(session.isUploading)
                    }
                    .font(.caption)
                    .padding(8)
                    .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
                }
            }

            HStack(alignment: .center, spacing: 12) {
                Button {
                    importingFor = selection
                    showImporter = true
                } label: {
                    Image(systemName: "paperclip").font(.system(size: 17))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .help("Attach a text file, PDF, or image")
                .accessibilityLabel("Attach file")
                .disabled(session == nil || session?.isUploading == true)

                TextField("Ask a question…", text: $query, axis: .vertical)
                    .lineLimit(1...5)
                    .textFieldStyle(.plain)
                    .focused($composerFocused)

                if respondingTo != nil {
                    Button {
                        isStopping = true
                        responseTask?.cancel()
                    } label: {
                        Label(isStopping ? "Stopping…" : "Stop", systemImage: "stop.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isStopping ? Color.secondary : .white)
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .background(isStopping ? .primary.opacity(0.07) : accent,
                                        in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(isStopping)
                    .help("Stop generating the current answer")
                } else {
                    Button(action: send) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(canSend ? .white : .secondary)
                            .frame(width: 36, height: 36)
                            .background(canSend ? accent : .primary.opacity(0.07),
                                        in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                    .keyboardShortcut(.return, modifiers: .command)
                    .help("Send (⌘ Return)")
                    .accessibilityLabel("Send question")
                }
            }
            .padding(9)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 15))
            .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(.primary.opacity(0.13)) }
        }
        .frame(maxWidth: 770)
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
    }

    private func loadModel() async {
        engine.checkModel()
        loadingModel = false
    }

    private func newChat() {
        let chat = ChatSession()
        sessions.append(chat)
        selection = chat.id
        query = ""
        composerFocused = true
    }

    private func deleteChat(_ id: UUID) {
        sessions.removeAll { $0.id == id }
        if sessions.isEmpty {
            newChat()
        } else if selection == id {
            selection = sessions.last?.id
        }
    }

    private func updateChat(_ id: UUID, _ update: (inout ChatSession) -> Void) {
        guard let index = sessions.firstIndex(where: { $0.id == id }) else { return }
        update(&sessions[index])
    }

    private func send() {
        guard canSend, let session else { return }
        let question = query.trimmingCharacters(in: .whitespacesAndNewlines)
        query = ""
        respondingTo = session.id
        updateChat(session.id) {
            if $0.messages.isEmpty { $0.title = String(question.prefix(48)) }
            $0.messages.append(ChatMessage(content: question, isUser: true))
        }

        var context = session.context
        let resolved = session.attachment == nil ? context.resolve(question) : question
        let reference = session.messages.isEmpty ? "" : context.reference
        responseTask = Task {
            let answer = await engine.ask(question, resolved: resolved, reference: reference, fileName: session.attachment?.name,
                                          fileText: session.attachment?.text, solverOnly: solverOnly)
            updateChat(session.id) {
                $0.messages.append(ChatMessage(content: answer, isUser: false))
                if !Task.isCancelled {
                    context.record(question: question, answer: answer)
                    $0.context = context
                }
            }
            respondingTo = nil
            responseTask = nil
            isStopping = false
            engine.outputText = ""
        }
    }

    private func importFile(_ result: Result<URL, Error>) {
        guard let id = importingFor else { return }
        importingFor = nil
        guard let url = try? result.get() else { return }
        updateChat(id) {
            $0.isUploading = true
            $0.uploadError = nil
        }

        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try readAttachment(url) }
            }.value
            updateChat(id) {
                $0.isUploading = false
                switch result {
                case .success(let attachment): $0.attachment = attachment
                case .failure(let error): $0.uploadError = error.localizedDescription
                }
            }
        }
    }
}

private enum AttachmentError: LocalizedError {
    case noText

    var errorDescription: String? {
        "No readable text was found. Try a text file, a PDF with selectable text, or a clear image."
    }
}

private nonisolated func readAttachment(_ url: URL) throws -> Attachment {
    let hasAccess = url.startAccessingSecurityScopedResource()
    defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

    let type = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)
        ?? UTType(filenameExtension: url.pathExtension)
    let text: String
    if type?.conforms(to: .image) == true {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        try VNImageRequestHandler(url: url).perform([request])
        text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    } else if type?.conforms(to: .pdf) == true {
        text = PDFDocument(url: url)?.string ?? ""
    } else {
        text = try String(contentsOf: url, encoding: .utf8)
    }

    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AttachmentError.noText }
    return Attachment(name: url.lastPathComponent, text: text)
}
