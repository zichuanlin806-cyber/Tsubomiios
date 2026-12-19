import SwiftUI

/// The in-game menu, reached from the floating button on the controller
/// overlay.
///
/// A sheet with detents rather than a hand-built card: it comes with the
/// system's own Liquid Glass chrome, drag-to-dismiss, and correct behaviour
/// under Reduce Motion — none of which the UIKit overlay's bespoke panel had.
@MainActor
struct GameMenuView: View {
    let onResume: () -> Void
    let onEditLayout: () -> Void
    let onTrophies: () -> Void
    let onPerformanceHUD: () -> Void
    let onHideMenuButton: () -> Void
    let onQuit: () -> Void

    @State private var confirmingQuit = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row("继续游戏", subtitle: nil, symbol: "play.fill", action: onResume)
                }
                Section {
                    row("布局选项",
                        subtitle: "控制、方向锁定、缩放与透明度",
                        symbol: "gamecontroller.fill",
                        action: onEditLayout)
                    row("奖杯",
                        subtitle: "进度与解锁日期",
                        symbol: "trophy.fill",
                        action: onTrophies)
                    row("性能浮层",
                        subtitle: "FPS、帧时间、内存与电量",
                        symbol: "gauge.with.dots.needle.67percent",
                        action: onPerformanceHUD)
                    row("隐藏菜单按钮",
                        subtitle: "三指轻点即可恢复",
                        symbol: "eye.slash.fill",
                        action: onHideMenuButton)
                }
                Section {
                    Button(role: .destructive) {
                        confirmingQuit = true
                    } label: {
                        Label("退出游戏", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                    // Anchored to the button, not to the List. Attached higher
                    // up, the popover pointed at whatever row happened to be
                    // near the top of the sheet instead of at Quit Game.
                    .confirmationDialog("退出到游戏库？",
                                        isPresented: $confirmingQuit,
                                        titleVisibility: .visible) {
                        Button("退出游戏", role: .destructive, action: onQuit)
                    } message: {
                        // Losing unsaved progress is not recoverable, so this
                        // asks first. The UIKit menu quit immediately.
                        Text("游戏内尚未保存的进度将会丢失。")
                    }
                } footer: {
                    Text("退出后回到游戏库。请先在游戏内存档——模拟器不会替你保存进度。")
                }
            }
            .navigationTitle("游戏")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onResume)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // The game is still rendering behind this; a glass background keeps it
        // visible rather than hiding it behind an opaque sheet.
        .presentationBackground(.regularMaterial)
    }

    private func row(
        _ title: String,
        subtitle: String?,
        symbol: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.body)
                    .foregroundStyle(.tint)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
