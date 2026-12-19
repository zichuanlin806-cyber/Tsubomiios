import SwiftUI

/// On-screen controller settings: opacity, size, behaviour, which controls are
/// shown, and the entry point to the layout editor.
///
/// A stock grouped Form, so it matches the app's other settings screens rather
/// than being a bespoke panel as the UIKit version was.
@MainActor
struct ControllerOptionsView: View {
    @State private var model = ControlsModel.shared
    /// Called when the user chooses to reposition controls: the presenter has
    /// to dismiss this sheet so the overlay underneath is reachable.
    let onEditLayout: () -> Void
    let onFinish: () -> Void

    @State private var confirmingReset = false

    @AppStorage("tsubomi.orientationLockEnabled") private var orientationLockEnabled = false
    @AppStorage("tsubomi.orientationLock")
    private var orientationLock = OrientationLockOption.portrait.rawValue

    /// Which layout the visibility switches apply to. Positions and visibility
    /// are stored per orientation, so editing one must not silently change the
    /// other — this makes which is being edited explicit.
    @State private var editingOrientation: Orientation = .landscape

    private enum Orientation: String, CaseIterable, Identifiable {
        case landscape, portrait
        var id: String { rawValue }
        var title: String { self == .landscape ? "横屏" : "竖屏" }
        /// A representative size, so ControlsModel resolves the right layout.
        var probeSize: CGSize {
            self == .landscape ? CGSize(width: 2, height: 1) : CGSize(width: 1, height: 2)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                // Layout first: repositioning is what this sheet is opened for
                // most often, and it used to sit below two sliders.
                Section {
                    Button {
                        onEditLayout()
                    } label: {
                        Label("调整位置", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    }
                    Button(role: .destructive) {
                        confirmingReset = true
                    } label: {
                        Label("重置布局", systemImage: "arrow.uturn.backward")
                    }
                } header: {
                    Text("布局")
                } footer: {
                    Text("横屏与竖屏位置分别存储。")
                }

                Section {
                    LabeledContent("不透明度") {
                        Text(percent(model.opacity))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(value: $model.opacity, in: 0.15...1.0) {
                        Text("不透明度")
                    } minimumValueLabel: {
                        Image(systemName: "circle.lefthalf.filled").font(.caption2)
                    } maximumValueLabel: {
                        Image(systemName: "circle.fill").font(.caption2)
                    }

                    LabeledContent("大小") {
                        Text(percent(model.scale))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(value: $model.scale, in: 0.65...1.45) {
                        Text("大小")
                    } minimumValueLabel: {
                        Image(systemName: "textformat.size.smaller").font(.caption2)
                    } maximumValueLabel: {
                        Image(systemName: "textformat.size.larger").font(.caption2)
                    }
                } header: {
                    Text("外观")
                } footer: {
                    Text("修改会实时应用到面板后的控件。")
                }

                orientationSection

                Section {
                    Toggle("动态摇杆", isOn: $model.dynamicSticks)
                } header: {
                    Text("摇杆")
                } footer: {
                    Text("摇杆会以手指落点为中心。将禁用 Vita 触摸屏。")
                }

                Section {
                    Toggle("使用实体手柄时隐藏", isOn: $model.hideWhenPhysical)
                    Picker("触感反馈", selection: $model.hapticStrength) {
                        ForEach(HapticStrength.allCases) { strength in
                            Text(strength.title).tag(strength)
                        }
                    }
                    Toggle("对齐参考线", isOn: $model.snapGuides)
                    DefaultsToggle("彩色按键", key: .coloredFaceButtons)
                    // The same preference as Settings › General, as Colored
                    // face buttons already is. Repeated here because this is
                    // the only controls screen reachable mid-game, and judging
                    // the trade means seeing it over the game.
                    DefaultsToggle("液态玻璃", key: .liquidGlassInGame)
                } header: {
                    Text("行为")
                } footer: {
                    Text("手指落到屏幕控件上时会触发一次触感反馈，控件之间的 Vita 触摸屏区域不会触发。液态玻璃仅在游戏内关闭。")
                }

                visibilitySection
            }
            .navigationTitle("控制")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onFinish)
                }
            }
            .confirmationDialog("重置控制布局？",
                                isPresented: $confirmingReset,
                                titleVisibility: .visible) {
                Button("重置布局", role: .destructive) {
                    model.resetLayout()
                }
            } message: {
                Text("横屏与竖屏布局都将恢复默认。")
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(.regularMaterial)
    }

    /// Moved here from the in-game menu's own list: it belongs with the other
    /// screen-level choices rather than sitting between Layout Options and
    /// Trophies, and the menu is shorter for it.
    private var orientationSection: some View {
        Section {
            Toggle("方向锁定", isOn: $orientationLockEnabled)
                .onChange(of: orientationLockEnabled) { _, enabled in
                    Bridge.setOrientationLockEnabled(enabled)
                }
            if orientationLockEnabled {
                Picker("锁定方向", selection: $orientationLock) {
                    ForEach(OrientationLockOption.allCases) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                }
                .onChange(of: orientationLock) { _, newValue in
                    Bridge.applyOrientationLock(newValue)
                }
            }
        } header: {
            Text("方向")
        } footer: {
            Text("游戏运行时将应用锁定在选定方向。")
        }
    }

    private var visibilitySection: some View {
        Section {
            Picker("布局", selection: $editingOrientation) {
                ForEach(Orientation.allCases) { orientation in
                    Text(orientation.title).tag(orientation)
                }
            }
            .pickerStyle(.segmented)

            ForEach(ControlsModel.definitions) { definition in
                Toggle(definition.accessibilityLabel, isOn: visibilityBinding(for: definition))
                    // A stick's own switch means nothing while the screen
                    // halves are the sticks.
                    .disabled(isStick(definition) && model.dynamicSticks)
            }
        } header: {
            Text("可见控件")
        } footer: {
            Text(model.dynamicSticks
                ? "Turn off any control a game does not use. The stick switches are unavailable while Dynamic Joystick is on."
                : "Turn off any control a game does not use. The Vita touchscreen still works through the gaps between controls.")
        }
    }

    private func isStick(_ definition: ControlDefinition) -> Bool {
        if case .stick = definition.kind { return true }
        return false
    }

    private func visibilityBinding(for definition: ControlDefinition) -> Binding<Bool> {
        let size = editingOrientation.probeSize
        return Binding(
            get: { model.isVisible(definition.id, in: size) },
            set: { model.setVisible($0, for: definition.id, in: size) }
        )
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}
