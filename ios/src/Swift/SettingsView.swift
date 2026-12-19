import SwiftUI

/// The settings screen.
///
/// Deliberately plain: a `Form` in a `NavigationStack`, built from stock
/// `Toggle`/`Slider`/`Picker` rows. On iOS 26 that is what produces correct
/// Liquid Glass — the navigation bar and any sheet chrome are glass, and the
/// content underneath is opaque and scrolls beneath it. Hand-rolling glass
/// behind list rows (which the UIKit screen used to do) both fights the design
/// system and costs a refraction pass per visible row.
///
/// Everything here is a system control, so Dynamic Type, VoiceOver labels and
/// values, high-contrast, and reduce-transparency are all inherited rather than
/// reimplemented.
@MainActor
struct SettingsView: View {
    @State private var model: SettingsModel
    @State private var runtimeLatch = RuntimeLatch.shared
    @AppStorage("tsubomi.orientationLockEnabled")
    private var orientationLockEnabled = false
    @AppStorage("tsubomi.orientationLock")
    private var orientationLock = OrientationLockOption.portrait.rawValue
    @AppStorage(NormalListArtwork.defaultsKey)
    private var normalListArtwork = NormalListArtwork.coverArt.rawValue
    @AppStorage(LibrarySortOption.defaultsKey)
    private var librarySort = LibrarySortOption.alphabetical.rawValue
    /// Invoked when the user is done; the host controller dismisses.
    private let onFinish: () -> Void

    @State private var showingResetConfirmation = false
    @State private var showingRuntimeNotice = false

    init(scope: SettingsModel.Scope, onFinish: @escaping () -> Void) {
        _model = State(initialValue: SettingsModel(scope: scope))
        self.onFinish = onFinish
    }

    var body: some View {
        NavigationStack {
            Form {
                if !model.isPerGame && runtimeLatch.revealed {
                    runtimeSection
                }
                if !model.isPerGame {
                    generalSection
                    librarySection
                }
                videoSection
                graphicsSection
                audioSection
                if !model.isPerGame {
                    controlsSection
                    performanceOverlaySection
                    firmwareSection
                }
                if model.isPerGame {
                    perGameResetSection
                }
            }
            .navigationTitle(model.navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(model.navigationTitle)
                        .font(.headline)
                        .lineLimit(1)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        model.save()
                        // Per-game settings persist immediately in the native
                        // frontend. Global settings play after the core reports
                        // that its commit completed.
                        if model.isPerGame {
                            HomeSoundEffects.play(.sparkle)
                        }
                        onFinish()
                    }
                }
            }
            .alert("开发者模式已开启", isPresented: $showingRuntimeNotice) {
                Button("好", role: .cancel) {}
            }
        }
    }

    // MARK: - Sections

    private var generalSection: some View {
        Section {
            DefaultsToggle("界面音效", key: .soundEffects)
            DefaultsToggle("液态玻璃", key: .liquidGlassInGame)
            Toggle("方向锁定", isOn: $orientationLockEnabled)
                .onChange(of: orientationLockEnabled) { _, isEnabled in
                    Bridge.setOrientationLockEnabled(isEnabled)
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
            Text("通用")
        } footer: {
            Text("液态玻璃仅在游戏内关闭。")
        }
    }

    private var runtimeSection: some View {
        Section {
            Button {
                exportGames()
            } label: {
                Label("导出游戏", systemImage: "square.and.arrow.up")
            }
            Button {
                importGames()
            } label: {
                Label("导入游戏…", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("开发者")
        } footer: {
            Text("导出大型游戏库需要几分钟。完成后会弹出分享面板。")
        }
    }

    /// Export runs on a background thread and reports through the library's
    /// busy overlay and status toast - both of which live *behind* this sheet.
    /// So this closes Settings first, exactly as Done does, and the work is
    /// visible instead of appearing to do nothing at all.
    private func exportGames() {
        model.save()
        onFinish()
        LibraryStateBridge.setBusy("正在导出游戏…")
        Bridge.exportLibraryArchive()
    }

    /// Imports need the same treatment as exportGames(): once a file is picked,
    /// the install progress and its result toast are drawn on the library,
    /// behind this sheet. Leaving Settings up made a running import look like
    /// nothing had happened until the user dragged the sheet away themselves.
    /// The picker is presented once the sheet has actually gone - presenting
    /// into a controller that is still dismissing is dropped by UIKit.
    private func importGames() {
        model.save()
        onFinish()
        Bridge.presentLibraryArchiveImportPicker()
    }

    private var videoSection: some View {
        Section("视频") {
            Toggle("垂直同步", isOn: $model.vSync)
                .accessibilityHint("Synchronizes presentation to the display.")
            Toggle("着色器缓存", isOn: $model.shaderCache)
                .accessibilityHint("Reuses compiled shaders between sessions. Turn off to force regeneration when diagnosing a graphics fault.")
        }
    }

    private var graphicsSection: some View {
        Section {
            // A labelled slider rather than a stepper: the multiplier is
            // continuous and the exact number matters less than the direction.
            LabeledContent("Resolution") {
                Text(model.resolutionLabel)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Slider(value: $model.resolutionMultiplier, in: 0.5...2.0, step: 0.25) {
                Text("分辨率倍率")
            } minimumValueLabel: {
                Text("0.5×").font(.caption2)
            } maximumValueLabel: {
                Text("2×").font(.caption2)
            }
            .accessibilityValue(model.resolutionLabel)

            Toggle("高精度", isOn: $model.highAccuracy)
            Toggle("表面同步", isOn: $model.surfaceSync)
            Toggle("双缓冲", isOn: $model.doubleBuffer)
            Toggle("异步管线编译", isOn: $model.asyncPipelineCompilation)

            Picker("各向异性过滤", selection: $model.anisotropicFiltering) {
                ForEach(SettingsModel.anisotropicOptions, id: \.self) { value in
                    Text(SettingsModel.anisotropicLabel(value)).tag(value)
                }
            }
        } header: {
            Text("图形")
        } footer: {
            // Replaces the library's "?" button: the explanation belongs next
            // to the switches it is about, not behind a glyph on the home
            // screen. Kept to the three symptoms people actually report.
            Text("""
                画面不对？试试高精度。 \
                光照发白或缺失？再开启表面同步。 \
                角色模型破碎？请确认双缓冲已关闭。
                """)
        }
    }

    private var audioSection: some View {
        Section {
            Toggle("NGS 音频", isOn: $model.ngsAudio)
            LabeledContent("Audio backend", value: "SDL")
            Toggle("CPU 优化", isOn: $model.cpuOptimizations)
        } header: {
            Text("音频与 CPU")
        } footer: {
            Text("NGS 为完整的 Vita 音频模拟，仅在排查问题时关闭。")
        }
    }

    private var controlsSection: some View {
        Section {
            Button("虚拟按键…") {
                Bridge.presentControllerOptions()
            }
            DefaultsToggle("彩色按键", key: .coloredFaceButtons)
            NavigationLink("Face button layout") {
                FaceButtonLayoutView(model: model)
            }
        } header: {
            Text("控制")
        } footer: {
            Text("虚拟按键涵盖不透明度、缩放、布局、可见性与实体手柄自动隐藏。彩色按键会给屏幕上的 ✕ ○ □ △ 上色。部分第三方手柄按 Xbox 布局上报面键，若响应不对可在此重新映射。")
        }
    }

    private var performanceOverlaySection: some View {
        Section {
            DefaultsToggle("显示 FPS", key: .perfFPS, onEnable: enablePerfOverlay)
            DefaultsToggle("显示帧时间", key: .perfFrametime, onEnable: enablePerfOverlay)
            DefaultsToggle("显示帧时间曲线", key: .perfFrametimeGraph, onEnable: enablePerfOverlay)
            DefaultsToggle("显示内存占用", key: .perfRAM, onEnable: enablePerfOverlay)
            DefaultsToggle("显示电量百分比", key: .perfBattery, onEnable: enablePerfOverlay)
            DefaultsToggle("显示实时日志", key: .perfLog, onEnable: enablePerfOverlay)
        } header: {
            Text("性能浮层")
        } footer: {
            Text("启用任意指标后，游戏内会显示浮层。实时日志保留最近约 250 行，反馈问题时很有用。")
        }
    }

    private var librarySection: some View {
        Section {
            DefaultsToggle("显示标题 ID", key: .showTitleIDs, onChange: Bridge.reloadLibraryCells)
            DefaultsToggle("显示版本号", key: .showVersion, onChange: Bridge.reloadLibraryCells)
            DefaultsToggle("显示游戏大小", key: .showGameSize, onChange: Bridge.reloadLibraryCells)
            DefaultsToggle("宽幅封面", key: .wideCoverArt)
            DefaultsToggle("紧凑列表", key: .compactList)
            Picker("普通列表封面", selection: $normalListArtwork) {
                ForEach(NormalListArtwork.allCases) { option in
                    Text(option.title).tag(option.rawValue)
                }
            }
            .pickerStyle(.menu)
            Picker("排序方式", selection: $librarySort) {
                ForEach(LibrarySortOption.allCases) { option in
                    Text(option.title).tag(option.rawValue)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: librarySort) { _, newValue in
                LibraryState.shared.setSortOption(rawValue: newValue)
            }
            Button {
                // Same reason as exportGames(): the progress lives behind this
                // sheet, so close it first.
                model.save()
                onFinish()
                LibraryStateBridge.setBusy("正在导出存档…")
                Bridge.exportAllSaves()
            } label: {
                Label("导出全部游戏存档", systemImage: "square.and.arrow.up")
            }
            Button {
                // Same reason as importGames(): close Settings so the import
                // progress on the library is actually visible.
                model.save()
                onFinish()
                Bridge.presentAllSaveImportPicker()
            } label: {
                Label("导入全部游戏存档…", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("游戏库")
        } footer: {
            Text("普通列表可选封面图或方形游戏图标，紧凑列表固定用游戏图标。全存档压缩包包含存档、奖杯进度、游玩时长与最近游玩日期；导入会覆盖包内对应进度，其余游戏不受影响。")
        }
    }

    /// Enabling any metric un-hides an overlay the user dismissed in-game.
    private func enablePerfOverlay() {
        Bridge.performanceOverlayDidEnableMetric()
    }

    private var firmwareSection: some View {
        Section {
            LabeledContent("Firmware") {
                Text(model.firmwareVersion.isEmpty ? "未安装" : model.firmwareVersion)
                    .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
            .onTapGesture {
                if runtimeLatch.record(0x6D4E_13B7) {
                    showingRuntimeNotice = true
                }
            }
            if !model.firmwareReady && !model.missingFirmware.isEmpty {
                // A plain label, not an alert: this is steady-state
                // information, and the library already blocks launching.
                Label(model.missingFirmware, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            }
            LabeledContent("Version", value: AppInfo.versionDisplay)
                .contentShape(.rect)
                .onTapGesture {
                    if runtimeLatch.record(0xA29C_508D) {
                        showingRuntimeNotice = true
                    }
                }
            NavigationLink("更新内容") {
                ChangelogView()
            }
            Button {
                Bridge.openBugReportForm()
            } label: {
                Text("反馈问题")
                    .foregroundStyle(.red)
            }
            Button {
                Bridge.shareLogFile()
            } label: {
                Label("分享日志文件", systemImage: "square.and.arrow.up")
            }
            Button("基于 Vita3K 分支") {
                Bridge.open(urlString: "https://github.com/Vita3K/Vita3K")
            }
            Button("Developed by @halcyonpalace") {
                Bridge.open(urlString: "https://x.com/halcyonpalace")
            }
        } header: {
            Text("关于")
        }
    }

    private var perGameResetSection: some View {
        Section {
            Button("使用全局设置", role: .destructive) {
                showingResetConfirmation = true
            }
            .confirmationDialog(
                "移除此游戏的单独设置？",
                isPresented: $showingResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("使用全局设置", role: .destructive) {
                    model.resetPerGameOverrides()
                    onFinish()
                }
            } message: {
                Text("本游戏下次启动时将使用全局设置。")
            }
        } footer: {
            Text("这些设置仅作用于本游戏，下次启动时生效。")
        }
    }
}

/// Raw values are shared with NativeFrontend.mm. The lock is off by default;
/// once enabled, Portrait is its initial choice. Both landscape directions
/// remain explicit so controls and cables can sit on the user's preferred side.
enum OrientationLockOption: String, CaseIterable, Identifiable {
    case portrait
    case landscape
    case landscapeFlipped

    var id: String { rawValue }

    var title: String {
        switch self {
        case .portrait: "竖屏"
        case .landscape: "横屏"
        case .landscapeFlipped: "Landscape (Flipped)"
        }
    }
}

/// Face-button remapping, split out as its own screen: four related pickers is
/// more than a section should carry, and it keeps the root list short.
@MainActor
private struct FaceButtonLayoutView: View {
    @Bindable var model: SettingsModel

    private static let positions = ["Bottom", "Right", "Left", "Top"]

    var body: some View {
        Form {
            Section {
                picker("叉", selection: $model.bindCross)
                picker("圆圈", selection: $model.bindCircle)
                picker("方块", selection: $model.bindSquare)
                picker("三角", selection: $model.bindTriangle)
            } footer: {
                Text("选择每个 Vita 按键对应的实体键位。")
            }
        }
        .navigationTitle("面键")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func picker(_ label: String, selection: Binding<Int>) -> some View {
        Picker(label, selection: selection) {
            ForEach(Array(Self.positions.enumerated()), id: \.offset) { index, name in
                Text(name).tag(index)
            }
        }
    }
}
