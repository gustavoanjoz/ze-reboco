import UIKit
import Vision

/// Busca por foto, toda feita no próprio iPhone (Vision, grátis e sem internet):
/// 1. classifica o objeto da foto (martelo, balde, lâmpada…), em inglês;
/// 2. lê o texto da embalagem (marca, nome, medida), em português;
/// 3. traduz tudo em termos de busca do catálogo.
/// A foto não sai do aparelho.
enum VisualSearch {
    struct Reading: Sendable {
        /// Rótulos do classificador da Apple, do mais provável ao menos provável.
        var labels: [String] = []
        /// Palavras lidas na embalagem.
        var words: [String] = []
    }

    static func read(_ image: UIImage) async -> Reading {
        guard let cgImage = image.cgImage else { return Reading() }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            let classify = VNClassifyImageRequest()
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.recognitionLanguages = ["pt-BR", "en-US"]
            text.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
            try? handler.perform([classify, text])

            var reading = Reading()
            reading.labels = (classify.results ?? [])
                .filter { $0.confidence >= 0.08 }
                .sorted { $0.confidence > $1.confidence }
                .prefix(15)
                .map { $0.identifier.replacingOccurrences(of: "_", with: " ").lowercased() }
            let lines = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            var seen = Set<String>()
            for line in lines {
                for word in line.split(whereSeparator: { !$0.isLetter }) where word.count >= 4 {
                    let lower = word.lowercased()
                    if !stopWords.contains(lower), seen.insert(lower).inserted { reading.words.append(lower) }
                }
            }
            return reading
        }.value
    }

    /// Rótulo da Apple (inglês) → termos de busca em português. Basta o rótulo conter a chave.
    static func terms(forLabel label: String) -> [String] {
        dictionary.first { label.contains($0.key) }?.terms ?? []
    }

    private static let dictionary: [(key: String, terms: [String])] = [
        ("screwdriver", ["chave de fenda", "chave"]),
        ("hammer", ["martelo"]),
        ("wrench", ["chave inglesa", "chave"]),
        ("pliers", ["alicate"]),
        ("drill", ["furadeira", "broca"]),
        ("saw", ["serrote", "serra"]),
        ("tape measure", ["trena"]),
        ("ruler", ["trena", "régua"]),
        ("level", ["nível"]),
        ("ladder", ["escada"]),
        ("bucket", ["balde"]),
        ("paintbrush", ["pincel", "tinta"]),
        ("brush", ["pincel", "escova"]),
        ("roller", ["rolo", "tinta"]),
        ("paint", ["tinta"]),
        ("light bulb", ["lâmpada"]),
        ("bulb", ["lâmpada"]),
        ("lamp", ["lâmpada"]),
        ("flashlight", ["lanterna"]),
        ("battery", ["pilha"]),
        ("faucet", ["torneira"]),
        ("sink", ["torneira", "sifão"]),
        ("shower", ["chuveiro"]),
        ("toilet", ["vaso", "assento"]),
        ("pipe", ["cano", "tubo"]),
        ("hose", ["mangueira"]),
        ("cable", ["fio", "cabo"]),
        ("wire", ["fio"]),
        ("extension cord", ["extensão"]),
        ("plug", ["tomada", "plugue"]),
        ("outlet", ["tomada"]),
        ("switch", ["interruptor"]),
        ("screw", ["parafuso"]),
        ("nail", ["prego"]),
        ("bolt", ["parafuso", "porca"]),
        ("nut", ["porca"]),
        ("hinge", ["dobradiça"]),
        ("padlock", ["cadeado"]),
        ("lock", ["fechadura", "cadeado"]),
        ("tape", ["fita"]),
        ("tap", ["torneira"]),
        ("glue", ["cola"]),
        ("adhesive", ["cola"]),
        ("glove", ["luva"]),
        ("goggles", ["óculos"]),
        ("helmet", ["capacete"]),
        ("mask", ["máscara"]),
        ("shovel", ["pá"]),
        ("rake", ["rastelo", "ancinho"]),
        ("watering can", ["regador"]),
        ("flowerpot", ["vaso"]),
        ("pot", ["vaso"]),
        ("plant", ["vaso", "terra", "adubo"]),
        ("flower", ["vaso", "adubo"]),
        ("soil", ["terra", "adubo"]),
        ("grass", ["semente", "grama"]),
        ("broom", ["vassoura"]),
        ("mop", ["rodo", "esfregão"]),
        ("sponge", ["esponja"]),
        ("brick", ["tijolo", "bloco"]),
        ("cement", ["cimento", "argamassa"]),
        ("concrete", ["cimento", "concreto"]),
        ("tile", ["piso", "rejunte"]),
        ("sand", ["areia"]),
        ("wood", ["madeira"]),
        ("lumber", ["madeira"]),
        ("sandpaper", ["lixa"]),
        ("door", ["fechadura", "dobradiça"]),
        ("window", ["vedação", "silicone"]),
        ("tool", ["ferramenta"]),
    ]

    /// Palavras comuns de embalagem que não ajudam a achar o produto.
    private static let stopWords: Set<String> = [
        "para", "com", "uso", "cada", "contém", "contem", "peso", "líquido", "liquido", "indústria",
        "industria", "brasileira", "brasil", "made", "china", "lote", "validade", "fabricação",
        "fabricacao", "cuidado", "atenção", "atencao", "manter", "alcance", "crianças", "criancas",
        "modo", "produto", "marca", "registrada", "www", "http", "https", "sac", "cnpj", "ltda",
        "this", "with", "from", "the", "and",
    ]
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
