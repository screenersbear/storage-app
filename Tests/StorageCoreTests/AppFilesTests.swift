import XCTest
@testable import StorageCore

final class AppFilesTests: XCTestCase {
    private let home = "/Users/sam"
    private func files(_ markers: Set<String> = []) -> AppFiles {
        AppFiles(home: home, exists: { markers.contains($0) })
    }

    func testFilesThatAppsLoadAreNotSpareCopies() {
        // The kinds of files a real cleanup took from working apps on 17 December 2026.
        for path in [
            "/Applications/Sim.app/Contents/Frameworks/Electron Framework.framework/Versions/A/Resources/icudtl.dat",
            "/Applications/Photo Editor 2027/Presets/Styles.asl",
            "/Library/Application Support/Sync/sync-tool",
            "/opt/homebrew/Cellar/x/lib/libx.dylib",
            "/private/var/db/cache.bin",
            home + "/Applications/Mine.app/Contents/MacOS/Mine",
            home + "/Library/Caches/dev/electron/icudtl.dat",
            home + "/Library/Preferences/Editor Settings/Styles.psp",
            home + "/Library/Application Support/Cutter/venv/lib/python3.12/site-packages/av/libavcodec.dylib",
            home + "/Documents/site/node_modules/@tool/binding/tool.node",
            home + "/Documents/py/lib/site-packages/cv2/cv2.so",
            home + "/Movies/CacheClip/audio/2/a.pfl",
            home + "/Documents/tool build/lib/big.dylib",
            home + "/.ollama/models/blobs/sha256-1",
            home + "/.Trash/old.zip",
            home + "/Downloads/Installer.APP/Contents/Resources/big.dat",
            home + "/Pictures/Photos Library.photoslibrary/originals/A/1.heic",
            home + "/Library/CloudStorage/Drive-sam/My Drive/Tool.app/Contents/lib.dylib",
        ] {
            XCTAssertTrue(files().belongsToAnApp(path), path)
        }
    }

    func testHisOwnFilesStillCount() {
        for path in [
            home + "/Downloads/IMG_1 2.JPG",
            home + "/Downloads/Tool.app.zip",
            home + "/Documents/app notes/plan.pdf",
            home + "/Pictures/2026.12 shoot/one.cr3",
            home + "/Library/CloudStorage/Drive-sam/My Drive/Photos/one.jpg",
            home + "/Library/Mobile Documents/com~apple~CloudDocs/Readings/book.pdf",
            home + "/LibraryScans/page.tiff",
            "/Users/Shared/Catalog/one.raw",
            "/Volumes/Card/DCIM/one.raw",
        ] {
            XCTAssertFalse(files().belongsToAnApp(path), path)
        }
    }

    func testCodeProjectsAndPythonSetupsAreLeftAlone() {
        let project = home + "/Developer/game"
        let python = home + "/Documents/env"
        let some = files([project + "/.git", python + "/pyvenv.cfg"])
        XCTAssertTrue(some.belongsToAnApp(project + "/music.mp3"))
        XCTAssertTrue(some.belongsToAnApp(project + "/assets/audio/music.mp3"))
        XCTAssertTrue(some.belongsToAnApp(python + "/share/big.dat"))
        XCTAssertFalse(some.belongsToAnApp(home + "/Developer/music.mp3"))
        XCTAssertFalse(some.belongsToAnApp(home + "/Developer/game renders/music.mp3"))
    }

    func testAProjectMarkerInTheHomeFolderHidesNothing() {
        let some = files([home + "/.git", "/Users/.git", "/.git"])
        XCTAssertFalse(some.belongsToAnApp(home + "/Downloads/a.zip"))
        XCTAssertFalse(some.belongsToAnApp("/Users/loose.zip"))
    }

    func testSetsKeepOnlyHisOwnFilesAndNeedTwo() {
        let library = "/Applications/A.app/Contents/lib.dylib"
        let sets = [
            DuplicateSet(key: "apps", fileSize: 9, allocatedEach: 9, paths: [library, "/Applications/B.app/Contents/lib.dylib"]),
            DuplicateSet(key: "one of his", fileSize: 9, allocatedEach: 9, paths: [library, home + "/Downloads/lib.dylib"]),
            DuplicateSet(key: "two of his", fileSize: 9, allocatedEach: 9,
                         paths: [library, home + "/Downloads/b.zip", home + "/Documents/a.zip"]),
        ]
        let kept = files().own(sets)
        XCTAssertEqual(kept.map(\.key), ["two of his"])
        XCTAssertEqual(kept.first?.paths, [home + "/Downloads/b.zip", home + "/Documents/a.zip"], "same order")
        XCTAssertEqual(kept.first?.wasted, 9)
    }

    func testTheSearchNeverOffersAppFiles() throws {
        let disk = try TestDisk()
        let bytes = (0..<40_000).map { UInt8($0 % 251) }
        for path in ["One.app/Contents/lib.dylib", "Two.app/Contents/lib.dylib", "env/big.dat", "Photos/a.raw", "Old/a.raw"] {
            try disk.file(path, bytes: bytes)
        }
        try disk.file("env/pyvenv.cfg", size: 10)
        let root = try disk.scanner().scan().root
        // The temp folder itself sits in a system place, so the rules look at the paths as if in his home folder.
        let top = disk.root
        let rules = AppFiles(home: home, exists: { FileManager.default.fileExists(atPath: top + $0.dropFirst(10)) })
        let candidates = DuplicateFinder.candidates(in: root, minimumSize: 1_000)
        XCTAssertEqual(candidates.count, 5)
        let asIfAtHome = candidates.map { file in
            DuplicateCandidate(path: home + file.path.dropFirst(top.count), size: file.size, allocated: file.allocated)
        }
        let own = Set(rules.own(asIfAtHome).map { top + $0.path.dropFirst(home.count) })
        let found = DuplicateFinder.find(candidates.filter { own.contains($0.path) })
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(Set(found.first?.paths ?? []), [disk.path("Photos/a.raw"), disk.path("Old/a.raw")])
    }
}
