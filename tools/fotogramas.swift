// Extrae fotogramas de un video (grabación de pantalla de Google Street View, etc.) sin necesidad de ffmpeg.
// Uso: fotogramas <video> <carpeta_salida> <cuantos> [inicio_s] [fin_s]
// Salida: frame_NNN_TTTs.jpg (completo, máx. 2000 px) y url_NNN.jpg (recorte ampliado de la barra de direcciones de
// Chrome, donde Google Maps escribe las COORDENADAS de la cámara: @lat,lon,...). Ver tools/fotogramas.sh y tools/gps_a_metros.py.
import AVFoundation
import AppKit

let args = CommandLine.arguments
guard args.count >= 4 else { print("uso: fotogramas <video> <carpeta> <cuantos> [inicio] [fin]"); exit(1) }
let url = URL(fileURLWithPath: args[1])
let outDir = args[2]
let count = max(1, Int(args[3]) ?? 20)
let asset = AVURLAsset(url: url)
let dur = CMTimeGetSeconds(asset.duration)
let size = asset.tracks(withMediaType: .video).first?.naturalSize ?? .zero
print("duracion_s=\(dur) tamano=\(Int(size.width))x\(Int(size.height))")
if dur <= 0 { print("no se pudo leer el video"); exit(2) }
let start = args.count > 4 ? Double(args[4]) ?? 0 : 0
let end = args.count > 5 ? Double(args[5]) ?? dur : dur
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
gen.maximumSize = CGSize(width: 2000, height: 2000)
for i in 0..<count {
    let t = count == 1 ? start : start + (end - start) * Double(i) / Double(count - 1)
    let time = CMTime(seconds: min(t, dur - 0.05), preferredTimescale: 600)
    do {
        let cg = try gen.copyCGImage(at: time, actualTime: nil)
        let rep = NSBitmapImageRep(cgImage: cg)
        let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.88])!
        try data.write(to: URL(fileURLWithPath: String(format: "%@/frame_%03d_%06.1fs.jpg", outDir, i, t)))
        // recorte de la barra de direcciones (aprox. 8-12 % de alto, 12-80 % de ancho en Chrome de macOS)
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let rect = CGRect(x: w * 0.12, y: h * 0.085, width: w * 0.68, height: h * 0.04)
        if let crop = cg.cropping(to: rect) {
            let r2 = NSBitmapImageRep(cgImage: crop)
            let d2 = r2.representation(using: .png, properties: [:])!
            try d2.write(to: URL(fileURLWithPath: String(format: "%@/url_%03d.png", outDir, i)))
        }
    } catch { print("fallo en \(t): \(error)") }
}
print("ok")
