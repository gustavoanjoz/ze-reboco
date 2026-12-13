import SwiftUI
import MapKit
import CoreLocation

/// Novo endereço / editar endereço em mapa de tela cheia, com um painel embaixo.
///
/// 1. Começa pelo mínimo: CEP ou "Usar minha localização". O endereço só aparece depois disso.
/// 2. O mapa vai para o ponto; o pino fica fixo no centro e a pessoa arrasta o mapa para acertar.
///    Quando o mapa para, a rua e o bairro são atualizados pelo ponto do pino.
/// 3. Número, complemento, referência, tipo de local (Outro pede um apelido) e quem recebe.
struct AddressFormView: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var address: Address
    @State private var step: Step
    @State private var camera: MapCameraPosition
    @State private var cepError: String?
    @State private var locationError: String?
    @State private var isLookingUp = false
    @State private var isLocating = false
    @State private var isResolvingPin = false
    @State private var someoneElseReceives: Bool
    @State private var nickname: String
    /// Movimento do mapa feito pelo app (CEP, localização): não deve reescrever o endereço.
    @State private var skipNextPinLookup = false
    @State private var pinTask: Task<Void, Never>?
    @FocusState private var focused: Field?

    private enum Step { case start, details }
    private enum Field { case cep, number, complement, reference, nickname, recipientName, recipientPhone }

    private let isNew: Bool
    private let isFirstUse: Bool

    /// Centro de São Paulo enquanto não há ponto.
    private static let fallbackRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: -23.5505, longitude: -46.6333),
        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08))

    init(address: Address? = nil, isFirstUse: Bool = false) {
        let initial = address ?? Address()
        _address = State(initialValue: initial)
        _someoneElseReceives = State(initialValue: !initial.recipientName.isEmpty)
        _nickname = State(initialValue: initial.placeType == .outro ? initial.label : "")
        _step = State(initialValue: address == nil ? .start : .details)
        if let lat = initial.lat, let lng = initial.lng {
            _camera = State(initialValue: .region(MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: lat, longitude: lng),
                latitudinalMeters: 300, longitudinalMeters: 300)))
        } else {
            _camera = State(initialValue: .region(Self.fallbackRegion))
        }
        _skipNextPinLookup = State(initialValue: address != nil)
        isNew = address == nil
        self.isFirstUse = isFirstUse
    }

    var body: some View {
        NavigationStack {
            map
                .ignoresSafeArea()
                .safeAreaInset(edge: .bottom, spacing: 0) { panel }
                .navigationTitle(isFirstUse ? "Onde vamos entregar?" : (isNew ? "Novo endereço" : "Editar endereço"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(isFirstUse ? "Agora não" : "Cancelar") { dismiss() }
                    }
                }
                .interactiveDismissDisabled(isFirstUse && address.isValid)
                .task {
                    // Endereço novo: já pede a permissão de localização ao abrir a tela e, se a pessoa
                    // deixar, preenche o endereço sozinho. O botão "Usar minha localização" continua.
                    if isNew, step == .start, CLLocationManager().authorizationStatus != .denied {
                        useCurrentLocation(automatic: true)
                    }
                    // Endereço antigo sem coordenada: acha o ponto pelo texto.
                    if !isNew, address.lat == nil, let point = await LocationService.coordinate(for: address) {
                        moveCamera(to: point)
                    }
                }
        }
    }

    // MARK: Mapa

    private var map: some View {
        Map(position: $camera, interactionModes: step == .details ? [.pan, .zoom] : []) {
            UserAnnotation()
        }
        .mapControls { MapUserLocationButton() }
        .onMapCameraChange(frequency: .onEnd) { context in
            guard step == .details else { return }
            pinMoved(to: context.region.center)
        }
        .overlay {
            if step == .details { pin }
        }
        .overlay {
            // Antes do CEP ou da localização, o mapa fica apagado: ainda não é o endereço.
            if step == .start { Color.canvas.opacity(0.35).allowsHitTesting(false) }
        }
    }

    /// Pino fixo no centro; a ponta fica exatamente no centro do mapa.
    private var pin: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle().fill(Color.brand).frame(width: 40, height: 40)
                if isResolvingPin {
                    ProgressView().tint(.white)
                } else {
                    PhIcon(address.symbol, size: 20).foregroundStyle(.white)
                }
            }
            .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
            Rectangle().fill(Color.brand).frame(width: 3, height: 14)
            Ellipse().fill(.black.opacity(0.25)).frame(width: 12, height: 5)
        }
        .offset(y: -30)
        .allowsHitTesting(false)
        .accessibilityLabel("Pino do endereço. Arraste o mapa para ajustar.")
    }

    // MARK: Painel

    private var panel: some View {
        VStack(spacing: 0) {
            Capsule().fill(.secondary.opacity(0.4)).frame(width: 36, height: 5).padding(.top, Spacing.sm)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    switch step {
                    case .start: startContent
                    case .details: detailsContent
                    }
                }
                .padding(Spacing.md)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: step == .start ? 300 : 440)
            .fixedSize(horizontal: false, vertical: step == .start)
        }
        .background(Color.canvas, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 12, y: -2)
    }

    @ViewBuilder
    private var startContent: some View {
        Text("Comece pelo CEP")
            .font(.brand(.title3))
        HStack {
            TextField("00000-000", text: $address.cep)
                .keyboardType(.numberPad)
                .textContentType(.postalCode)
                .focused($focused, equals: .cep)
                .mask(.cep, $address.cep)
                .font(.inter(.title3, .semibold))
                .onChange(of: address.cep) { old, new in
                    if CEPService.digits(new).count == 8, old != new { lookUpCEP() }
                }
            if isLookingUp { ProgressView() }
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: 52)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
        if let cepError {
            Label(cepError, ph: "exclamationmark.circle").font(.inter(.footnote)).foregroundStyle(Color.danger)
        }

        HStack {
            Rectangle().fill(Color(.separator)).frame(height: 1)
            Text("ou").font(.inter(.footnote)).foregroundStyle(.secondary)
            Rectangle().fill(Color(.separator)).frame(height: 1)
        }

        Button {
            useCurrentLocation()
        } label: {
            HStack {
                if isLocating { ProgressView() } else { PhIcon("location.fill", size: 18) }
                Text("Usar minha localização")
            }
            .frame(maxWidth: .infinity)
        }
        .brandProminentButton()
        .disabled(isLocating)
        if let locationError {
            Label(locationError, ph: "exclamationmark.circle").font(.inter(.footnote)).foregroundStyle(Color.danger)
        }
    }

    @ViewBuilder
    private var detailsContent: some View {
        // Endereço lido do pino.
        HStack(alignment: .top, spacing: Spacing.sm) {
            IconBadge(symbol: "mappin.circle.fill", size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(address.street.isEmpty ? "Arraste o mapa até o local" : address.street)
                    .font(.inter(.body, .semibold))
                Text([address.neighborhood, address.city, address.state].filter { !$0.isEmpty }.joined(separator: ", "))
                    .font(.inter(.footnote))
                    .foregroundStyle(.secondary)
                Text("Pino no lugar errado? Arraste o mapa.")
                    .font(.inter(.caption))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            if isNew {
                Button("Trocar CEP") { step = .start; focused = .cep }
                    .font(.inter(.footnote, .semibold))
            }
        }

        HStack(spacing: Spacing.sm) {
            field("Número", text: $address.number, field: .number)
                .keyboardType(.numbersAndPunctuation)
                .frame(width: 110)
            field("Complemento (opcional)", text: $address.complement, field: .complement)
                .textContentType(.streetAddressLine2)
        }
        field("Ponto de referência (opcional)", text: $address.reference, field: .reference)

        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Tipo de local").font(.inter(.subheadline, .semibold))
            Picker("Tipo de local", selection: $address.placeType.animation()) {
                ForEach(PlaceType.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if address.placeType == .outro {
                field("Apelido (ex.: Casa da mãe, Sítio)", text: $nickname, field: .nickname)
            } else if address.placeType == .obra {
                Text("Em obra, diga na referência onde o entregador chega (portão, caçamba, mestre de obras).")
                    .font(.inter(.caption)).foregroundStyle(.secondary)
            }
        }

        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Quem recebe").font(.inter(.subheadline, .semibold))
            Picker("Quem recebe", selection: $someoneElseReceives.animation()) {
                Text("Eu").tag(false)
                Text("Outra pessoa").tag(true)
            }
            .pickerStyle(.segmented)
            if someoneElseReceives {
                field("Nome de quem recebe", text: $address.recipientName, field: .recipientName)
                    .textContentType(.name)
                field("Celular de quem recebe", text: $address.recipientPhone, field: .recipientPhone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .mask(.phone, $address.recipientPhone)
            }
        }

        Button {
            save()
        } label: {
            Text("Salvar endereço").frame(maxWidth: .infinity)
        }
        .brandProminentButton()
        .disabled(!canSave)
    }

    private func field(_ title: String, text: Binding<String>, field: Field) -> some View {
        TextField(title, text: text)
            .focused($focused, equals: field)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: 48)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
    }

    private var canSave: Bool {
        address.isValid && !isResolvingPin
            && (!someoneElseReceives || !address.recipientName.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    // MARK: Ações

    private func save() {
        var saved = address
        let trimmedNickname = nickname.trimmingCharacters(in: .whitespaces)
        saved.label = saved.placeType == .outro && !trimmedNickname.isEmpty ? trimmedNickname : saved.placeType.title
        if !someoneElseReceives {
            saved.recipientName = ""
            saved.recipientPhone = ""
        }
        // Endereço editado é recriado no servidor no próximo pedido.
        if !isNew { saved.remoteID = nil }
        account.save(saved)
        dismiss()
    }

    private func moveCamera(to point: CLLocationCoordinate2D) {
        skipNextPinLookup = true
        withAnimation(.smooth) {
            camera = .region(MKCoordinateRegion(center: point, latitudinalMeters: 300, longitudinalMeters: 300))
        }
        address.lat = point.latitude
        address.lng = point.longitude
    }

    /// O mapa parou: atualiza rua e bairro pelo ponto do pino (a não ser que o app tenha movido).
    private func pinMoved(to center: CLLocationCoordinate2D) {
        if skipNextPinLookup {
            skipNextPinLookup = false
            return
        }
        pinTask?.cancel()
        pinTask = Task {
            // Espera um pouco: o iPhone limita quantas buscas de endereço o app faz.
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            isResolvingPin = true
            defer { isResolvingPin = false }
            if let updated = try? await LocationService.address(at: center, base: address) {
                address = updated
            } else {
                address.lat = center.latitude
                address.lng = center.longitude
            }
        }
    }

    /// `automatic`: tentativa ao abrir a tela. Se a pessoa negar ou a localização falhar, fica quieto
    /// (sem mensagem de erro) e ela segue pelo CEP.
    private func useCurrentLocation(automatic: Bool = false) {
        locationError = nil
        isLocating = true
        Task {
            defer { isLocating = false }
            do {
                let found = try await LocationService.currentAddress(base: address)
                // Na tentativa automática, não atropela o que a pessoa já começou a fazer.
                if automatic, step != .start { return }
                address = found
                cepError = nil
                if let lat = address.lat, let lng = address.lng {
                    moveCamera(to: CLLocationCoordinate2D(latitude: lat, longitude: lng))
                }
                withAnimation(.snappy) { step = .details }
                if !automatic { focused = .number }
            } catch {
                guard !automatic else { return }
                locationError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    private func lookUpCEP() {
        cepError = nil
        isLookingUp = true
        Task {
            defer { isLookingUp = false }
            do {
                let result = try await CEPService.lookup(address.cep)
                address.street = result.logradouro
                address.neighborhood = result.bairro
                address.city = result.localidade
                address.state = result.uf
                address.lat = nil
                address.lng = nil
                if let point = await LocationService.coordinate(for: address) {
                    moveCamera(to: point)
                }
                withAnimation(.snappy) { step = .details }
                focused = .number
            } catch {
                cepError = error.localizedDescription
            }
        }
    }
}

#Preview {
    AddressFormView(isFirstUse: true).environment(AccountStore())
}
