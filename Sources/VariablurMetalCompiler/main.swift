//
//  main.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if os(macOS)
import Foundation

enum CompilerFailure: Error, LocalizedError {
    case missing(String)
    case commandFailed(String)
    case outputOutsidePluginDirectory(String)

    var errorDescription: String? {
        switch self {
        case let .missing(name):
            return "Missing required argument: \(name)"
        case let .commandFailed(output):
            return output
        case let .outputOutsidePluginDirectory(path):
            return "Output path is outside the plugin work directory: \(path)"
        }
    }
}

func argument(_ name: String) throws -> String {
    guard let index = CommandLine.arguments.firstIndex(of: name),
        CommandLine.arguments.indices.contains(index + 1)
    else {
        throw CompilerFailure.missing(name)
    }
    return CommandLine.arguments[index + 1]
}

func runXcrun(_ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    process.arguments = arguments

    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe

    try process.run()
    let output = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw CompilerFailure.commandFailed(String(decoding: output, as: UTF8.self))
    }
}

func compile() throws {
    let input = try argument("--input")
    let output = try argument("--ios-output")
    let workDirectory = try argument("--work-directory")

    // Normalize both paths lexically: the output may not exist yet.
    let root = URL(fileURLWithPath: workDirectory).standardized.pathComponents
    let outputURL = URL(fileURLWithPath: output).standardized
    let directory = outputURL.deletingLastPathComponent()
    guard directory.pathComponents.starts(with: root) else {
        throw CompilerFailure.outputOutsidePluginDirectory(output)
    }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    let airURL = outputURL.deletingPathExtension().appendingPathExtension("air")
    defer {
        try? FileManager.default.removeItem(at: airURL)
    }

    try runXcrun([
        "--sdk", "iphoneos",
        "metal",
        "-c",
        "-fcikernel",
        "-fmodules=none",
        "-mios-version-min=14.0",
        input,
        "-o", airURL.path,
    ])

    try runXcrun([
        "--sdk", "iphoneos",
        "metallib",
        "-cikernel",
        airURL.path,
        "-o", outputURL.path,
    ])
}

do {
    try compile()
} catch {
    FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
    Foundation.exit(1)
}
#else
import Foundation

FileHandle.standardError.write(Data("VariablurMetalCompiler requires macOS.\n".utf8))
Foundation.exit(1)
#endif
