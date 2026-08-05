// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import CoreServices

/// Watches a set of directories with FSEvents and invokes `onChange` (on the
/// main queue, debounced) when anything under them changes. Encapsulates the
/// CoreServices C bridge so AppState doesn't deal with `Unmanaged`/`FSEventStream`
/// directly. `deinit` tears the stream down, so a dangling callback can't fire.
///
/// Deliberately NOT `@MainActor`: an isolated `stop()` couldn't be called from
/// the nonisolated `deinit`, and that teardown is load-bearing. Main-queue
/// discipline holds by construction instead — the FSEvents stream is bound to
/// `DispatchQueue.main` and the debounce Timer fires on the main run loop —
/// which is what lets the callback assume main-actor isolation below.
final class FileWatcherService {
    /// Called on the main queue after changes settle.
    var onChange: (@MainActor () -> Void)?

    private var stream: FSEventStreamRef?
    private var debounceTimer: Timer?

    /// Start watching the given directory paths, replacing any previous watch.
    func watch(paths: [String]) {
        stop()
        guard !paths.isEmpty else { return }

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            { _, info, _, _, _, _ in
                guard let info else { return }
                let service = Unmanaged<FileWatcherService>.fromOpaque(info).takeUnretainedValue()
                DispatchQueue.main.async { [weak service] in
                    guard let service else { return }
                    service.debounceTimer?.invalidate()
                    // Weak capture: a fired-but-uninvalidated timer must not keep
                    // the service alive past stop()/deinit.
                    service.debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak service] _ in
                        // The timer was scheduled on the main run loop, so
                        // this block provably runs on the main thread.
                        MainActor.assumeIsolated {
                            service?.onChange?()
                        }
                    }
                }
            },
            &context,
            paths as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.3,
            UInt32(kFSEventStreamCreateFlagUseCFTypes)
        ) else { return }

        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
        FSEventStreamStart(stream)
    }

    func stop() {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            self.stream = nil
        }
        debounceTimer?.invalidate()
        debounceTimer = nil
    }

    deinit {
        stop()
    }
}
