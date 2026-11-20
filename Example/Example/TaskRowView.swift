import AppKit
import SwiftUI

struct TaskRowView: View {
    @ObservedObject var task: ArchiveTask
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "archivebox")
                .font(.title2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(task.sources.map(\.lastPathComponent).joined(separator: ", "))
                    .lineLimit(2)
                    .help(task.sources.map(\.path).joined(separator: "\n"))
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(statusColor)
                    .textSelection(.enabled)
            }
            Spacer()
            switch task.status {
            case .pending:
                cancelButton
            case .running:
                // 库的百分比及剩余时间目前是定时模拟值，示例不将其展示为实际进度。
                ProgressView().controlSize(.small)
                cancelButton
            case .cancelling:
                ProgressView().controlSize(.small)
            case .completed:
                Button("在 Finder 中显示") {
                    NSWorkspace.shared.activateFileViewerSelecting([task.destination])
                }
            case .cancelled, .failed:
                EmptyView()
            }
        }
        .padding(16)
    }

    private var cancelButton: some View {
        Button(action: cancel) {
            Image(systemName: "xmark.circle")
        }
        .buttonStyle(.plain)
        .help("取消任务")
        .accessibilityLabel("取消任务")
    }

    private var title: String {
        switch task.operation {
        case .compress: return "压缩任务"
        case .extract: return "解压任务"
        }
    }

    private var statusText: String {
        switch task.status {
        case .pending: return "等待中"
        case .running: return "处理中"
        case .cancelling: return "正在取消…"
        case .completed: return "已完成"
        case .cancelled: return "已取消"
        case .failed(let error): return "失败：\(error.localizedDescription)"
        }
    }

    private var statusColor: Color {
        switch task.status {
        case .failed: return .red
        case .completed: return .green
        case .cancelling: return .orange
        default: return .secondary
        }
    }
}
