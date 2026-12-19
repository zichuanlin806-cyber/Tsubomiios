import SwiftUI

/// Full-screen loading panel shown while a slow operation is running
/// (unpacking the bundled seed, importing a game/firmware, booting a title).
///
/// The declaration text sits on the background so it stays readable during the
/// first-launch data preparation, which can take a few minutes.
@MainActor
struct LoadingOverlay: View {
    let message: String
    @State private var breathe = false

    private static let declaration =
        "声明：本安装包仅供学习交流使用，游戏及素材版权归原作者与发行商所有，请支持正版。\n基于 Tsubomi（Vita3K iOS 移植，GPL-2.0）构建。"

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()

            VStack {
                Spacer()
                Text(Self.declaration)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.70))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 36)
            }

            VStack(spacing: 20) {
                Image("AppLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 132, height: 132)
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .scaleEffect(breathe ? 1.06 : 0.96)
                    .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: breathe)

                ProgressView()
                    .controlSize(.large)
                    .tint(.white)

                Text(message)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
            }
            .padding(28)
            .background(.regularMaterial, in: .rect(cornerRadius: 24, style: .continuous))
            .padding(40)
        }
        .onAppear { breathe = true }
    }
}
