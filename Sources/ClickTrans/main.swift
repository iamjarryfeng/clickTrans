import AppKit

let cliArguments = CommandLine.arguments
if let index = cliArguments.firstIndex(of: "--translate"), index + 1 < cliArguments.count {
    runCLIAction(.translate, text: cliArguments[index + 1])
}
if let index = cliArguments.firstIndex(of: "--explain"), index + 1 < cliArguments.count {
    runCLIAction(.explain, text: cliArguments[index + 1])
}

let application = NSApplication.shared
if let index = cliArguments.firstIndex(of: "--render-preview"), index + 1 < cliArguments.count {
    PreviewRenderer.run(outputDir: cliArguments[index + 1])
}
if let index = cliArguments.firstIndex(of: "--render-gif"), index + 1 < cliArguments.count {
    PreviewRenderer.runGIF(outputPath: cliArguments[index + 1])
}
let appDelegate = AppDelegate()
application.delegate = appDelegate
application.setActivationPolicy(.accessory)
application.run()
