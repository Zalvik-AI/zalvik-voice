import Foundation

enum WorkerClientError: LocalizedError {
    case pythonNotFound(String)
    case backendScriptNotFound
    case workerExited(String)
    case cancelled
    case remoteError(String)

    var errorDescription: String? {
        switch self {
        case .pythonNotFound(let details):
            return "Python runtime not found. \(details)"
        case .backendScriptNotFound:
            return "Backend inference script (worker.py) could not be located."
        case .workerExited(let msg):
            return "Inference worker stopped unexpectedly: \(msg)"
        case .cancelled:
            return "Generation cancelled."
        case .remoteError(let msg):
            return msg
        }
    }
}

final class WorkerClient: @unchecked Sendable {
    private let ioQueue = DispatchQueue(label: "com.zalvik.voice.worker.io")
    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutBuffer = Data()
    private var reqCounter = 0

    private var pendingCallbacks: [String: (Result<[String: Any], Error>) -> Void] = [:]
    private var progressHandlers: [String: (SynthesisProgress) -> Void] = [:]
    private var readyContinuation: ((Result<DiscoveryReport, Error>) -> Void)?
    private var stderrTail: [String] = []

    var onStatusEvent: ((WorkerStatus) -> Void)?

    private(set) var resolvedPythonPath: String?
    private(set) var resolvedWorkerPath: String?

    static func findWorkerScript() -> String? {
        if let bundlePath = Bundle.main.resourceURL?.appendingPathComponent("backend/worker.py").path,
           FileManager.default.fileExists(atPath: bundlePath) {
            return bundlePath
        }
        let cwdCand = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("backend/worker.py").path
        if FileManager.default.fileExists(atPath: cwdCand) {
            return cwdCand
        }
        let docCand = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/ZalvikVoice/backend/worker.py").path
        if FileManager.default.fileExists(atPath: docCand) {
            return docCand
        }
        return nil
    }

    static func findPythonExecutable(customPath: String) -> String? {
        let fm = FileManager.default
        var candidates: [String] = []
        let trimmed = customPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { candidates.append(trimmed) }
        if let envPy = ProcessInfo.processInfo.environment["ZALVIKVOICE_PYTHON"], !envPy.isEmpty {
            candidates.append(envPy)
        }
        let home = fm.homeDirectoryForCurrentUser
        candidates.append(home.appendingPathComponent("Documents/ZalvikVoice/.venv/bin/python").path)
        candidates.append(home.appendingPathComponent("Library/Application Support/ZalvikVoice/runtime/.venv/bin/python").path)
        candidates.append(home.appendingPathComponent("Library/Application Support/VoiceStudio/runtime/project/.venv/bin/python").path)
        candidates.append("/opt/homebrew/bin/python3")
        candidates.append("/usr/local/bin/python3")

        for path in candidates where fm.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    func start(customPythonPath: String = "") async throws -> DiscoveryReport {
        try await withCheckedThrowingContinuation { continuation in
            ioQueue.async { [weak self] in
                guard let self else { return }
                if self.process?.isRunning == true {
                    self.performCallLocked(op: "discover", params: [:]) { res in
                        switch res {
                        case .success(let dict):
                            if let report = Self.decode(DiscoveryReport.self, from: dict) {
                                continuation.resume(returning: report)
                            } else {
                                continuation.resume(throwing: WorkerClientError.remoteError("Invalid discovery response"))
                            }
                        case .failure(let err):
                            continuation.resume(throwing: err)
                        }
                    }
                    return
                }

                guard let workerPath = Self.findWorkerScript() else {
                    continuation.resume(throwing: WorkerClientError.backendScriptNotFound)
                    return
                }
                guard let pythonPath = Self.findPythonExecutable(customPath: customPythonPath) else {
                    continuation.resume(throwing: WorkerClientError.pythonNotFound(
                        "Point Settings → Python Runtime to a Python 3.11+ environment with mlx-audio, kittentts, and sherpa-onnx."
                    ))
                    return
                }

                self.resolvedPythonPath = pythonPath
                self.resolvedWorkerPath = workerPath
                self.stdoutBuffer.removeAll()
                self.stderrTail.removeAll()

                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: pythonPath)
                proc.arguments = ["-B", workerPath]

                var env = ProcessInfo.processInfo.environment
                env["PYTHONUNBUFFERED"] = "1"
                env["PYTHONDONTWRITEBYTECODE"] = "1"
                env["HF_HUB_OFFLINE"] = "1"
                env["TRANSFORMERS_OFFLINE"] = "1"
                let existingPath = env["PATH"] ?? "/usr/bin:/bin"
                env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:\(existingPath)"
                proc.environment = env

                let inPipe = Pipe()
                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardInput = inPipe
                proc.standardOutput = outPipe
                proc.standardError = errPipe

                self.readyContinuation = { res in
                    continuation.resume(with: res)
                }

                self.ioQueue.asyncAfter(deadline: .now() + 25.0) { [weak self] in
                    guard let self, let cont = self.readyContinuation else { return }
                    self.readyContinuation = nil
                    self.process?.terminate()
                    let tail = self.stderrTail.suffix(6).joined(separator: "\n")
                    cont(.failure(WorkerClientError.workerExited("Timed out waiting 25s for worker ready handshake. \(tail)")))
                }

                outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                    let data = handle.availableData
                    self?.ioQueue.async {
                        if data.isEmpty {
                            handle.readabilityHandler = nil
                            return
                        }
                        self?.handleStdoutData(data)
                    }
                }

                errPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                    let data = handle.availableData
                    self?.ioQueue.async {
                        if data.isEmpty {
                            handle.readabilityHandler = nil
                            return
                        }
                        if let txt = String(data: data, encoding: .utf8) {
                            for line in txt.split(separator: "\n") {
                                self?.stderrTail.append(String(line))
                                if (self?.stderrTail.count ?? 0) > 40 {
                                    self?.stderrTail.removeFirst()
                                }
                            }
                        }
                    }
                }

                proc.terminationHandler = { [weak self] terminated in
                    self?.ioQueue.async {
                        self?.handleProcessExit(status: terminated.terminationStatus)
                    }
                }

                do {
                    try proc.run()
                    self.process = proc
                    self.stdinHandle = inPipe.fileHandleForWriting
                } catch {
                    self.readyContinuation = nil
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func call(
        op: String,
        params: [String: Any] = [:],
        onProgress: ((SynthesisProgress) -> Void)? = nil
    ) async throws -> [String: Any] {
        try await withCheckedThrowingContinuation { continuation in
            ioQueue.async { [weak self] in
                guard let self else { return }
                if self.process?.isRunning != true {
                    continuation.resume(throwing: WorkerClientError.workerExited("Inference worker is not running."))
                    return
                }
                self.performCallLocked(op: op, params: params, onProgress: onProgress) { res in
                    continuation.resume(with: res)
                }
            }
        }
    }

    func sendCancel() {
        ioQueue.async { [weak self] in
            guard let self, self.process?.isRunning == true else { return }
            self.performCallLocked(op: "cancel", params: [:]) { _ in }
        }
    }

    func shutdownSync() {
        let sem = DispatchSemaphore(value: 0)
        ioQueue.async { [weak self] in
            guard let self, let proc = self.process, proc.isRunning else {
                sem.signal()
                return
            }
            let payload: [String: Any] = ["id": "shutdown", "op": "shutdown", "params": [:]]
            if let data = try? JSONSerialization.data(withJSONObject: payload),
               let handle = self.stdinHandle {
                try? handle.write(contentsOf: data + Data([0x0A]))
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.6) {
                if proc.isRunning { proc.terminate() }
                sem.signal()
            }
        }
        _ = sem.wait(timeout: .now() + 1.0)
    }

    private func performCallLocked(
        op: String,
        params: [String: Any],
        onProgress: ((SynthesisProgress) -> Void)? = nil,
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        reqCounter += 1
        let rid = String(reqCounter)
        pendingCallbacks[rid] = completion
        if let onProgress { progressHandlers[rid] = onProgress }

        let payload: [String: Any] = ["id": rid, "op": op, "params": params]
        do {
            let data = try JSONSerialization.data(withJSONObject: payload)
            guard let handle = stdinHandle else {
                throw WorkerClientError.workerExited("Worker stdin closed")
            }
            try handle.write(contentsOf: data + Data([0x0A]))
        } catch {
            pendingCallbacks.removeValue(forKey: rid)
            progressHandlers.removeValue(forKey: rid)
            completion(.failure(error))
        }
    }

    private func handleStdoutData(_ data: Data) {
        stdoutBuffer.append(data)
        while let nlRange = stdoutBuffer.range(of: Data([0x0A])) {
            let lineData = stdoutBuffer.subdata(in: 0..<nlRange.lowerBound)
            stdoutBuffer.removeSubrange(0...nlRange.lowerBound)
            guard !lineData.isEmpty,
                  let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] else { continue }
            handleFrameLocked(obj)
        }
    }

    private func handleFrameLocked(_ obj: [String: Any]) {
        let type = obj["type"] as? String ?? ""
        if type == "ready" {
            if let cont = readyContinuation {
                readyContinuation = nil
                if let dataDict = obj["data"] as? [String: Any],
                   let report = Self.decode(DiscoveryReport.self, from: dataDict) {
                    cont(.success(report))
                } else {
                    cont(.failure(WorkerClientError.remoteError("Malformed discovery payload.")))
                }
            }
            return
        }

        if type == "event" {
            if (obj["event"] as? String) == "status",
               let dataDict = obj["data"] as? [String: Any],
               let status = Self.decode(WorkerStatus.self, from: dataDict) {
                DispatchQueue.main.async { self.onStatusEvent?(status) }
            }
            return
        }

        let rid = obj["id"] as? String ?? ""
        if type == "progress" {
            if let handler = progressHandlers[rid] {
                let prog = SynthesisProgress(
                    stage: obj["stage"] as? String ?? "",
                    message: obj["message"] as? String ?? "",
                    percent: obj["percent"] as? Double ?? 0,
                    chunk: obj["chunk"] as? Int ?? 0,
                    totalChunks: obj["total_chunks"] as? Int ?? 1
                )
                DispatchQueue.main.async { handler(prog) }
            }
            return
        }

        if type == "result" {
            progressHandlers.removeValue(forKey: rid)
            if let cb = pendingCallbacks.removeValue(forKey: rid) {
                cb(.success(obj["data"] as? [String: Any] ?? [:]))
            }
            return
        }

        if type == "error" {
            progressHandlers.removeValue(forKey: rid)
            if let statusDict = obj["status"] as? [String: Any],
               let status = Self.decode(WorkerStatus.self, from: statusDict) {
                DispatchQueue.main.async { self.onStatusEvent?(status) }
            }
            let cancelled = obj["cancelled"] as? Bool ?? false
            let msg = obj["message"] as? String ?? "Unknown worker error"
            if let cb = pendingCallbacks.removeValue(forKey: rid) {
                cb(.failure(cancelled ? WorkerClientError.cancelled : WorkerClientError.remoteError(msg)))
            }
        }
    }

    private func handleProcessExit(status: Int32) {
        let tail = stderrTail.suffix(6).joined(separator: "\n")
        cleanupLocked(error: WorkerClientError.workerExited("Exit code \(status). \(tail)"))
    }

    private func cleanupLocked(error: Error) {
        process = nil
        stdinHandle = nil
        if let cont = readyContinuation {
            readyContinuation = nil
            cont(.failure(error))
        }
        let callbacks = pendingCallbacks
        pendingCallbacks.removeAll()
        progressHandlers.removeAll()
        for (_, cb) in callbacks { cb(.failure(error)) }
    }

    static func decode<T: Decodable>(_ type: T.Type, from object: Any) -> T? {
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
