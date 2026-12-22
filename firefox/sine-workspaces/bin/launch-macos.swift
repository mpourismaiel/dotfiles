#!/usr/bin/env swift
// Run with the macOS command line tools. Never fall back to a default profile.
import AppKit

func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data((reason + "\n").utf8))
    exit(1)
}

var args = Array(CommandLine.arguments.dropFirst())
let preview = args.first == "--dry-run"
if preview { args.removeFirst() }
guard args.count == 2 else {
    fail("Usage: launch-macos.swift [--dry-run] /path/to/Firefox.app /path/to/profile")
}

let app = URL(fileURLWithPath: args[0]).resolvingSymlinksInPath()
let profile = URL(fileURLWithPath: args[1]).resolvingSymlinksInPath()
let files = FileManager.default
guard files.isExecutableFile(atPath: app.appendingPathComponent("Contents/MacOS/firefox").path),
      files.isReadableFile(atPath: profile.appendingPathComponent("prefs.js").path) else {
    fail("Expected a Firefox app and an existing, readable profile with prefs.js.")
}

// Multiple processes can share a bundle ID. Only activate the one holding this
// profile's lock, and never send a quit command to any of them.
func owner() throws -> NSRunningApplication? {
    let lock = profile.appendingPathComponent(".parentlock")
    guard files.fileExists(atPath: lock.path) else { return nil }
    let task = Process()
    let output = Pipe()
    task.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
    task.arguments = ["-nP", "-t", lock.path]
    task.standardOutput = output
    try task.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    // A leftover file with no open descriptors is normal after a clean exit.
    if task.terminationReason == .exit && task.terminationStatus == 1 && data.isEmpty {
        return nil
    }
    guard task.terminationReason == .exit && task.terminationStatus == 0 else {
        fail("Could not check the Firefox profile lock.")
    }
    for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
        guard let pid = Int32(line), let running = NSRunningApplication(processIdentifier: pid),
              !running.isTerminated else { continue }
        if running.bundleURL?.resolvingSymlinksInPath().path == app.path { return running }
    }
    fail("The profile lock is open in another process. Check the Firefox app and profile paths.")
}

if let running = try owner() {
    if preview { print("Activate PID \(running.processIdentifier)") }
    else {
        running.unhide()
        running.activate(options: [])
    }
} else {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    task.arguments = ["-n", app.path, "--args", "-no-remote", "-profile", profile.path]
    if preview { print(task.arguments!) }
    else {
        try task.run()
        task.waitUntilExit()
        exit(task.terminationStatus)
    }
}
