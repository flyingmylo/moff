import SwiftUI

/// 居中提示卡，照 iOS 27 系统弹出框的样子：液态玻璃卡片、17 半粗标题、15 次级说明、胶囊按钮。
/// 导入失败明细 / 删除确认共用；点遮罩等于最保守的那个动作。
struct AlertCard<Message: View, Actions: View>: View {
    let title: String
    let onScrimTap: () -> Void
    @ViewBuilder let message: () -> Message
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
                .onTapGesture(perform: onScrimTap)
                .transition(.opacity)
            VStack(spacing: 0) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.label)
                message()
                VStack(spacing: 8) { actions() }
            }
            .padding(20)
            .frame(width: 270)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        }
    }
}

/// 卡内说明文字：15 label2 居中。
struct AlertMessage: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 15))
            .foregroundStyle(Palette.label2)
            .multilineTextAlignment(.center)
            .padding(.top, 2)
            .padding(.bottom, 16)
    }
}

/// 卡内胶囊按钮：整宽 44 高、tertiarySystemFill 底、17 号字；destructive 用系统红，其余 accent。
struct AlertButton: View {
    enum Role { case `default`, destructive }

    let title: String
    var role = Role.default
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17))
                .foregroundStyle(role == .destructive ? .red : Palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
