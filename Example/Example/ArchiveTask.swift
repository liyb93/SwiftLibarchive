import Combine
import Foundation
import SwiftLibarchive

@MainActor
final class ArchiveTask: ObservableObject, Identifiable {
    enum Operation {
        case compress(SwiftLibarchive.ArchiveFormat)
        case extract(password: String?)
    }

    enum Status {
        case pending
        case running
        case cancelling
        case completed
        case cancelled
        case failed(Error)

        var isFinished: Bool {
            switch self {
            case .completed, .cancelled, .failed: return true
            case .pending, .running, .cancelling: return false
            }
        }
    }

    let id = UUID()
    let operation: Operation
    let sources: [URL]
    let destination: URL
    var libraryTaskID: UUID?
    private let accessedURLs: [URL]

    @Published var status: Status = .pending

    init(operation: Operation, sources: [URL], destination: URL) {
        self.operation = operation
        self.sources = sources
        self.destination = destination
        // 排队期间也要保留文件选择器授予的访问权限。
        accessedURLs = sources.filter { $0.startAccessingSecurityScopedResource() }
    }

    func releaseAccess() {
        accessedURLs.forEach { $0.stopAccessingSecurityScopedResource() }
    }
}
