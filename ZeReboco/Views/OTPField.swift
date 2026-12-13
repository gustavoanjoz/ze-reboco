import SwiftUI

/// Código de verificação em caixinhas (6 por padrão).
///
/// Um único campo invisível recebe o texto, com `textContentType(.oneTimeCode)`: quando chega um
/// SMS (ou e-mail no app Mail) com código, o iOS sugere o número em cima do teclado e um toque
/// preenche tudo. Ao completar os dígitos, `onComplete` roda sozinho e a tela avança.
struct OTPField: View {
    @Binding var code: String
    var length = 6
    var onComplete: (String) -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($isFocused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(width: 1, height: 1)
                .opacity(0.02)
                .accessibilityLabel("Código de verificação")
                .onChange(of: code) { _, new in
                    let digits = String(new.filter(\.isNumber).prefix(length))
                    if digits != new { code = digits }
                    if digits.count == length { onComplete(digits) }
                }

            HStack(spacing: Spacing.sm) {
                ForEach(0..<length, id: \.self) { index in
                    box(at: index)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .accessibilityHidden(true)
        }
        .onAppear { isFocused = true }
    }

    private func box(at index: Int) -> some View {
        let chars = Array(code)
        let digit = index < chars.count ? String(chars[index]) : ""
        let isCurrent = isFocused && index == min(chars.count, length - 1)
        return Text(digit)
            .font(.brand(.title, .bold))
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isCurrent ? Color.brand : Color.clear, lineWidth: 2)
            )
    }
}

/// Rolagem com o conteúdo encostado na parte de baixo da tela (regra de design do Gustavo).
/// Se o conteúdo for maior que a tela, rola normalmente.
struct BottomAnchoredScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 0)
                    content
                }
                .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .bottom)
            }
            .scrollDismissesKeyboard(.interactively)
            .defaultScrollAnchor(.bottom)
        }
    }
}
