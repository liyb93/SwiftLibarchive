import AppKit
import SwiftUI

struct TaskListView: View {
    @ObservedObject private var manager = ArchiveTaskManager.shared
    @State private var archivesToExtract: [URL] = []
    @State private var password = ""
    @State private var showingPassword = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(manager.tasks) { task in
                    TaskRowView(task: task) { manager.cancelTask(task.id) }
                    Divider()
                }
            }
        }
        .overlay {
            if manager.tasks.isEmpty {
                ContentUnavailableView("暂无任务", systemImage: "tray",
                                       description: Text("使用工具栏选择文件进行压缩或解压"))
            }
        }
        .frame(minWidth: 600, minHeight: 400)
        .toolbar {
            ToolbarItemGroup {
                Text("\(manager.runningTaskCount) 运行中 · \(manager.pendingQueue.count) 等待中")
                    .font(.caption)
                Button("压缩", systemImage: "archivebox") { selectFiles(forExtraction: false) }
                Button("解压", systemImage: "archivebox.fill") { selectFiles(forExtraction: true) }
                Button("全部取消") { manager.cancelAllTasks() }
                    .disabled(manager.runningTaskCount == 0 && manager.pendingQueue.isEmpty)
                Button("清理记录") { manager.cleanupCompletedTasks() }
                    .disabled(manager.tasks.isEmpty)
            }
        }
        .sheet(isPresented: $showingPassword) {
            VStack(alignment: .leading, spacing: 16) {
                Text("解压密码").font(.headline)
                Text("未加密的压缩包请留空。所选文件将使用同一个密码。")
                    .font(.caption)
                SecureField("密码（可选）", text: $password)
                HStack {
                    Spacer()
                    Button("取消") {
                        archivesToExtract = []
                        password = ""
                        showingPassword = false
                    }
                    .keyboardShortcut(.cancelAction)
                    Button("解压") {
                        for source in archivesToExtract {
                            manager.unzip(source: source, password: password.isEmpty ? nil : password)
                        }
                        archivesToExtract = []
                        password = ""
                        showingPassword = false
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
            .frame(width: 380)
        }
    }

    private func selectFiles(forExtraction: Bool) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = !forExtraction
        panel.canChooseFiles = true
        panel.message = forExtraction ? "选择要解压的压缩包" : "选择要压缩的文件或文件夹"

        let completion: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, !panel.urls.isEmpty else { return }
            if forExtraction {
                archivesToExtract = panel.urls
                password = ""
                showingPassword = true
            } else {
                manager.zip(sources: panel.urls)
            }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: completion)
        } else {
            panel.begin(completionHandler: completion)
        }
    }
}
