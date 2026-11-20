import Combine
import Foundation
import SwiftLibarchive

@MainActor
final class ArchiveTaskManager: ObservableObject {
    static let shared = ArchiveTaskManager()

    @Published private(set) var tasks: [ArchiveTask] = []
    @Published private(set) var runningTaskCount = 0
    @Published private(set) var pendingQueue: [UUID] = []
    let maxConcurrentTasks = 2

    private init() {}

    func zip(sources: [URL]) {
        guard let first = sources.first else { return }
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(first.deletingPathExtension().lastPathComponent)-\(UUID().uuidString).zip")
        enqueue(ArchiveTask(operation: .compress(.zip(nil)), sources: sources, destination: destination))
    }

    func unzip(source: URL, password: String? = nil) {
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(source.deletingPathExtension().lastPathComponent)-\(UUID().uuidString)", isDirectory: true)
        enqueue(ArchiveTask(operation: .extract(password: password), sources: [source], destination: destination))
    }

    func cancelTask(_ id: UUID) {
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        switch task.status {
        case .pending:
            pendingQueue.removeAll { $0 == id }
            task.status = .cancelled
            task.releaseAccess()
        case .running:
            task.status = .cancelling
            if let libraryTaskID = task.libraryTaskID {
                switch task.operation {
                case .compress: SwiftLibarchive.shared.cancelCompress(taskId: libraryTaskID)
                case .extract: SwiftLibarchive.shared.cancelExtract(taskId: libraryTaskID)
                }
            }
            // 请求取消不代表工作已停止；完成回调才释放并发名额。
        case .cancelling, .completed, .cancelled, .failed:
            break
        }
    }

    func cancelAllTasks() {
        for task in tasks {
            cancelTask(task.id)
        }
    }

    func cleanupCompletedTasks() {
        tasks.removeAll { $0.status.isFinished }
    }

    private func enqueue(_ task: ArchiveTask) {
        tasks.append(task)
        pendingQueue.append(task.id)
        processQueue()
    }

    private func processQueue() {
        while runningTaskCount < maxConcurrentTasks, !pendingQueue.isEmpty {
            let id = pendingQueue.removeFirst()
            guard let task = tasks.first(where: { $0.id == id }) else { continue }
            task.status = .running
            runningTaskCount += 1
            start(task)
        }
    }

    private func start(_ task: ArchiveTask) {
        // 多文件压缩的参数错误可能同步回调，统一排到主队列，确保先保存任务 ID。
        let completion: SwiftLibarchive.CompletionCallback = { result in
            DispatchQueue.main.async {
                self.finish(task, result: result)
            }
        }

        switch task.operation {
        case .compress(let format):
            task.libraryTaskID = SwiftLibarchive.shared.compress(
                sources: task.sources.map(\.path),
                to: task.destination.path,
                format: format,
                completion: completion
            )
        case .extract(let password):
            guard let source = task.sources.first else {
                finish(task, result: .failure(.openFileFailed))
                return
            }
            task.libraryTaskID = SwiftLibarchive.shared.extract(
                archivePath: source.path,
                to: task.destination.path,
                password: password,
                completion: completion
            )
        }
    }

    private func finish(_ task: ArchiveTask, result: Result<Void, SwiftLibarchive.ArchiveError>) {
        guard !task.status.isFinished else { return }
        switch result {
        case .success:
            // 若工作在取消请求前已经完成，应保留真实的成功结果。
            task.status = .completed
        case .failure(.operationCancelled):
            task.status = .cancelled
        case .failure(let error):
            task.status = .failed(error)
        }
        task.libraryTaskID = nil
        task.releaseAccess()
        runningTaskCount -= 1
        processQueue()
    }
}
