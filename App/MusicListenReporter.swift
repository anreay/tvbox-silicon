import Foundation
import Observation
import TVCore

/// What the listener plays, kept for the year log only: the Yingxia account that carried these charts is gone, so
/// nothing leaves the device.
@MainActor final class MusicListenReporter {
    static let shared = MusicListenReporter()

    /// Percent of the song: below it, a song skipped at once doesn't count.
    static let minimumProgress = 2.0

    private init() {}

    /// From the player, once the song has played `minimumProgress` percent.
    func played(_ track: MusicTrack, at date: Date = Date()) {
        guard Incognito.remembers(playing: track.source?.context) else { return }
        YearLogStore.shared.played(track, at: date)
    }

    /// Nothing waits on the device; kept so the app's scene-phase handling stays as upstream has it.
    func flush() {}

    func flushIfDue() {}
}
