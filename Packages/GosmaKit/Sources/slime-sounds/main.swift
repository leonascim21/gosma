import AVFAudio
import SlimeSound

guard CommandLine.arguments.count == 2 else {
    print("usage: slime-sounds <output-directory>")
    exit(64)
}
let directory = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

for recipe in Recipe.all {
    let file = directory.appending(path: "\(recipe.name).wav")
    try WAV.encode(recipe.render()).write(to: file)
    print(file.path)
}
for layer in Layer.all {
    let file = directory.appending(path: "\(layer.name).m4a")
    try writeLossless(layer.render().pcm, to: file)
    print(file.path)
}

/// Apple Lossless: AAC would leave a gap where the music loops.
func writeLossless(_ pcm: [Int16], to url: URL) throws {
    let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatAppleLossless, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 2,
        AVEncoderBitDepthHintKey: 16,
    ]
    let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatInt16, interleaved: true)
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(pcm.count / 2))!
    buffer.frameLength = buffer.frameCapacity
    buffer.int16ChannelData![0].update(from: pcm, count: pcm.count)
    try file.write(from: buffer)
}
