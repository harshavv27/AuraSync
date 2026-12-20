import SwiftUI
import Accelerate

struct Spectrum {
    var bands = [Double](repeating: 0, count: 23)
    var beat = false
    private var bass = 0.0
    private var lastBeat = 0.0
    private var buffer: [Float] = []
    private let fft = vDSP.FFT(log2n: 11, radix: .radix2, ofType: DSPSplitComplex.self)
    private let window: [Float] = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: 2048, isHalfWindow: false)

    mutating func update(_ samples: [Float], time: Double) {
        buffer.append(contentsOf: samples)
        guard buffer.count >= 2048, let fft else { return }
        let signal = vDSP.multiply(Array(buffer.suffix(2048)), window)
        buffer.removeAll(keepingCapacity: true)
        var real = stride(from: 0, to: 2048, by: 2).map { signal[$0] }
        var imag = stride(from: 1, to: 2048, by: 2).map { signal[$0] }
        real.withUnsafeMutableBufferPointer { r in
            imag.withUnsafeMutableBufferPointer { i in
                var input = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
                fft.transform(input: input, output: &input, direction: .forward)
            }
        }
        for i in bands.indices {
            let start = Int(pow(700.0, Double(i)/23))
            let end = max(start + 1, Int(pow(700.0, Double(i+1)/23)))
            var peak = 0.0
            for j in start..<end { peak = max(peak, Double(hypot(real[j], imag[j]))) }
            bands[i] = min(1, log1p(peak) / 5)
        }
        let low = bands.prefix(7).reduce(0,+) / 7
        beat = low > max(0.12, bass * 1.25) && time - lastBeat > 0.25
        if beat { lastBeat = time }
        bass = bass * 0.88 + low * 0.12
    }
}

struct Atmosphere: View {
    let mood: String
    let tint: Color
    let time: Double
    let beat: Bool
    var body: some View {
        Canvas { context, size in
            for i in 0..<74 {
                let seed = Double(i)
                let x = (seed * 179.7 + time * 9).truncatingRemainder(dividingBy: size.width + 80) - 40
                let y = (seed * 93.4 + time * (mood == "Sad" ? 370 : 12)).truncatingRemainder(dividingBy: size.height)
                switch mood {
                case "Sad":
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x - 5, y: y + 24))
                    context.stroke(path, with: .color(.white.opacity(0.36)), lineWidth: 1)
                case "Peaceful":
                    if i < 8 {
                        let rect = CGRect(x: x - 220, y: seed * 60, width: 450, height: 95)
                        context.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(colors: [.white.opacity(0.13), .clear]), center: CGPoint(x: x, y: rect.midY), startRadius: 0, endRadius: 200))
                    }
                case "Energetic":
                    let height = 25 + 85 * abs(sin(seed * 7 + time * 0.3))
                    let tower = CGRect(x: seed * size.width / 74, y: size.height - height, width: size.width / 76, height: height)
                    context.fill(Path(tower), with: .color(tint.opacity(beat ? 0.7 : 0.26)))
                default:
                    let radius = 2 + abs(sin(seed + time)) * 4
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: radius, height: radius)), with: .color(.white.opacity(0.55)))
                }
            }
        }.allowsHitTesting(false)
    }
}
