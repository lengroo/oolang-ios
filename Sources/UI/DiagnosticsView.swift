import SwiftUI

/// The diagnostics log: what failed and when, so a bug on the device can be read back
/// instead of described from memory. Only failures and key events are kept — the last
/// 200 — normal requests are not recorded.
struct DiagnosticsView: View {
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var store = DiagnosticsStore.shared

    @State private var showClearConfirm = false

    var body: some View {
        List {
            if store.entries.isEmpty {
                Text("暂无记录：网络失败、登录失效、验证码和签到结果会记在这里。")
                    .font(.footnote)
                    .foregroundStyle(OolongTheme.secondaryText)
                    .transition(.opacity)
            }
            ForEach(store.entries) { event in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(event.kind.label)
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(OolongTheme.emphasisSoft, in: Capsule())
                            .foregroundStyle(OolongTheme.emphasis)
                        Text(event.message)
                            .font(.subheadline)
                        Spacer()
                        Text(event.date, format: .dateTime.month().day().hour().minute())
                            .font(.caption)
                            .foregroundStyle(OolongTheme.secondaryText)
                    }
                    if !event.detail.isEmpty {
                        Text(event.detail)
                            .font(.footnote)
                            .foregroundStyle(OolongTheme.secondaryText)
                    }
                }
            }
        }
        .animation(OolongMotion.settle, value: store.entries.count)
        .navigationTitle("诊断日志")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: store.exportText()) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("分享诊断日志")
                .disabled(store.entries.isEmpty)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    showClearConfirm = true
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("清空诊断日志")
                .disabled(store.entries.isEmpty)
            }
        }
        .confirmationDialog("清空诊断日志？", isPresented: $showClearConfirm) {
            Button("清空", role: .destructive) { withAnimation(OolongMotion.dismiss) { store.clear() } }
            Button("取消", role: .cancel) {}
        }
        .modifier(PushDepthReporter())
    }
}
