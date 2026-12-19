import SwiftUI

/// Which performance metrics the in-game overlay shows.
///
/// Reachable from the in-game menu so a metric can be turned on mid-session
/// without leaving the game. Writes the same UserDefaults keys as the settings
/// screen, so the two are always in agreement.
@MainActor
struct PerformanceHUDPanel: View {
    let onFinish: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DefaultsToggle("帧率", key: .perfFPS, onEnable: unhide)
                    DefaultsToggle("帧时间", key: .perfFrametime, onEnable: unhide)
                    DefaultsToggle("帧时间曲线", key: .perfFrametimeGraph, onEnable: unhide)
                    DefaultsToggle("内存", key: .perfRAM, onEnable: unhide)
                    DefaultsToggle("电量", key: .perfBattery, onEnable: unhide)
                } header: {
                    Text("显示")
                } footer: {
                    Text("启用任意指标后浮层即会显示。电量由 iOS 以几个百分点为步长上报。")
                }

                Section {
                    DefaultsToggle("实时日志", key: .perfLog, onEnable: unhide)
                } footer: {
                    Text("在屏幕上保留最近数百行日志，方便抓取问题报告。")
                }
            }
            .navigationTitle("性能浮层")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onFinish)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(.regularMaterial)
    }

    /// Turning any metric on clears the flag that hid the overlay wholesale,
    /// so enabling something here always makes it appear.
    private func unhide() {
        Bridge.performanceOverlayDidEnableMetric()
    }
}
