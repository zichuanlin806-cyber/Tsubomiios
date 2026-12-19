import SwiftUI
import UIKit

/// 汉化组感谢画面。在游戏启动前显示 3 秒，显示完立即移除，
/// 不作为游戏进程的覆盖层存在。
@MainActor
struct StaffCreditView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image("StaffCredit")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }
}

@objc(TsubomiStaffCreditHost)
@MainActor
final class StaffCreditHost: NSObject {
    @objc static func creditViewController() -> UIViewController {
        let controller = UIHostingController(rootView: StaffCreditView())
        controller.view.backgroundColor = .black
        controller.view.isOpaque = true
        return controller
    }
}
