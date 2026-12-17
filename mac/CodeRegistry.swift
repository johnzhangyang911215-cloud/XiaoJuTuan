import Darwin
import Foundation

// Look up exactly one numeric record, only after verifying a live Desktop child.
// Do not enumerate projects, logs, jobs or session stores. No fallback to a CLI.
enum CodeRegistry {
    private static let directory = O_RDONLY | O_NOFOLLOW | O_DIRECTORY | O_CLOEXEC
    private static let maximumBytes = 16384

    static func read(home: URL, worker: CodeWorker, now: TimeInterval) -> CodeSignal {
        guard worker.pid > 1 else { return .invalid }
        let config = open(home.appendingPathComponent(".claude").path, directory)
        guard config >= 0 else { return errno == ENOENT ? .unreported : .invalid }
        defer { close(config) }
        let sessions = openat(config, "sessions", directory)
        guard sessions >= 0 else { return errno == ENOENT ? .unreported : .invalid }
        defer { close(sessions) }
        let name = "\(worker.pid).json"
        let fd = openat(sessions, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { return errno == ENOENT ? .unreported : .invalid }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == geteuid(),
              info.st_nlink == 1, info.st_size > 0, info.st_size <= maximumBytes else { return .invalid }
        var bytes = Data(count: Int(info.st_size))
        let count = bytes.withUnsafeMutableBytes { Darwin.read(fd, $0.baseAddress, $0.count) }
        // Discard a partial write or replacement during this read.
        var after = stat()
        guard count == info.st_size, fstatat(sessions, name, &after, AT_SYMLINK_NOFOLLOW) == 0,
              info.st_dev == after.st_dev, info.st_ino == after.st_ino, info.st_size == after.st_size,
              info.st_ctimespec.tv_sec == after.st_ctimespec.tv_sec,
              info.st_ctimespec.tv_nsec == after.st_ctimespec.tv_nsec else { return .invalid }
        let modified = Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1e9
        return CodeSignal.decode(bytes, worker: worker, modified: modified, now: now)
    }
}
