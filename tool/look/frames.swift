// Frames of a recording as PNG files.  swift tool/look/frames.swift in.mov out_folder from to step
import AVFoundation
import AppKit
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let g = AVAssetImageGenerator(asset: asset)
g.appliesPreferredTrackTransform = true
g.requestedTimeToleranceBefore = .zero
g.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 30)
g.maximumSize = CGSize(width: 600, height: 1400)
try FileManager.default.createDirectory(atPath: a[2], withIntermediateDirectories: true)
var t = Double(a[3])!
var i = 0
while t <= Double(a[4])! {
  if let image = try? g.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
    let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: String(format: "%@/%03d.png", a[2], i)))
  }
  i += 1
  t += Double(a[5])!
}
