import Foundation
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
