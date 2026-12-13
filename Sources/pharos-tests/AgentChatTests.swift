import Foundation
import PharosCore
import SQLite3

func testAgentEditorKinds() {
    expect(AgentEditorKind.allCases.count >= 20, "all agent editors registered (found \(AgentEditorKind.allCases.count))")
    expectEq(AgentEditorKind.cursor.displayName, "Cursor", "cursor name")
    expectEq(AgentEditorKind.trae.displayName, "Trae", "trae name")
    expectEq(AgentEditorKind.vscode.displayName, "VS Code", "vscode name")
    expectEq(AgentEditorKind.antigravity.displayName, "Antigravity", "antigravity name")
    expectEq(AgentEditorKind.qoder.displayName, "Qoder", "qoder name")
    expectEq(AgentEditorKind.cherryStudio.displayName, "Cherry Studio", "cherry studio name")
    expectEq(AgentEditorKind.codeBuddy.displayName, "CodeBuddy", "codebuddy name")
    expectEq(AgentEditorKind.kiro.displayName, "Kiro", "kiro name")
    expectEq(AgentEditorKind.doubao.displayName, "豆包 (Doubao)", "doubao name")
    expectEq(AgentEditorKind.chatgpt.displayName, "ChatGPT / Codex", "chatgpt name")
    expectEq(AgentEditorKind.marvis.displayName, "Marvis AI", "marvis name")
    expectEq(AgentEditorKind.wechatDevTools.displayName, "微信开发者工具", "wechat devtools name")
    expectEq(AgentEditorKind.hbuilder.displayName, "HBuilderX", "hbuilder name")
    expectEq(AgentEditorKind.deepseek.displayName, "DeepSeek", "deepseek name")
    expectEq(AgentEditorKind.autoClaw.displayName, "AutoClaw", "autoclaw name")
    expectEq(AgentEditorKind.ccSwitch.displayName, "CC Switch", "ccSwitch name")
    expectEq(AgentEditorKind.yDevSphere.displayName, "YDevSphere", "ydevsphere name")
    expectEq(AgentEditorKind.devin.displayName, "Devin", "devin name")

    for ed in AgentEditorKind.allCases {
        let paths = ed.knownStoragePaths(home: "/Users/test")
        expect(!paths.isEmpty, "\(ed.rawValue) has known storage paths")
        if !ed.appNames.isEmpty {
            expect(!ed.bundleIdentifiers.isEmpty, "\(ed.rawValue) has bundle identifiers")
        }
    }
}

func testSyntheticSQLiteReaders() {
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-synthetic-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    // 1. Antigravity test
    let agPath = tmp.appendingPathComponent("conversation_summaries.db").path
    var agDb: OpaquePointer?
    if sqlite3_open(agPath, &agDb) == SQLITE_OK {
        sqlite3_exec(agDb, "CREATE TABLE conversation_summaries (conversation_id TEXT, title TEXT, preview TEXT, step_count INT, last_modified_time TEXT, workspace_uris TEXT);", nil, nil, nil)
        sqlite3_exec(agDb, "INSERT INTO conversation_summaries VALUES ('ag-1', 'Build Antigravity App', 'Preview text', 10, '2026-03-01T12:00:00Z', 'file:///Users/test/workspace');", nil, nil, nil)
        sqlite3_close(agDb)

        let convs = AgentSQLiteReader.readAntigravityConversations(dbPath: agPath)
        expectEq(convs.count, 1, "Antigravity parsed 1 session")
        expectEq(convs.first?.id, "ag-1", "Antigravity id match")
        expectEq(convs.first?.title, "Build Antigravity App", "Antigravity title match")
        expectEq(convs.first?.messageCount, 10, "Antigravity step count match")
    }

    // 2. Qoder test
    let qdPath = tmp.appendingPathComponent("qoder_local.db").path
    var qdDb: OpaquePointer?
    if sqlite3_open(qdPath, &qdDb) == SQLITE_OK {
        sqlite3_exec(qdDb, "CREATE TABLE chat_session (session_id TEXT, session_title TEXT, project_name TEXT, mode TEXT, gmt_create INT, gmt_modified INT);", nil, nil, nil)
        sqlite3_exec(qdDb, "INSERT INTO chat_session VALUES ('qd-1', 'Fix Navbar Component', 'MyProject', 'agent', 1780000000000, 1780000001000);", nil, nil, nil)
        sqlite3_close(qdDb)

        let convs = AgentSQLiteReader.readQoderConversations(dbPath: qdPath)
        expectEq(convs.count, 1, "Qoder parsed 1 session")
        expectEq(convs.first?.id, "qd-1", "Qoder id match")
        expectEq(convs.first?.title, "Fix Navbar Component", "Qoder title match")
        expectEq(convs.first?.snippet, "MyProject", "Qoder snippet match")
    }

    // 3. Cherry Studio test
    let csPath = tmp.appendingPathComponent("cherry_agents.db").path
    var csDb: OpaquePointer?
    if sqlite3_open(csPath, &csDb) == SQLITE_OK {
        sqlite3_exec(csDb, "CREATE TABLE sessions (id TEXT, name TEXT, updated_at TEXT, created_at TEXT);", nil, nil, nil)
        sqlite3_exec(csDb, "INSERT INTO sessions VALUES ('cs-1', 'Marketing Agent', '2026-05-01T10:00:00Z', '2026-05-01T09:00:00Z');", nil, nil, nil)
        sqlite3_close(csDb)

        let convs = AgentSQLiteReader.readCherryStudioConversations(dbPath: csPath)
        expectEq(convs.count, 1, "Cherry Studio parsed 1 session")
        expectEq(convs.first?.id, "cs-1", "Cherry Studio id match")
        expectEq(convs.first?.title, "Marketing Agent", "Cherry Studio title match")
    }

    // 4. CodeBuddy test
    let cbPath = tmp.appendingPathComponent("codebuddy-sessions.vscdb").path
    var cbDb: OpaquePointer?
    if sqlite3_open(cbPath, &cbDb) == SQLITE_OK {
        sqlite3_exec(cbDb, "CREATE TABLE ItemTable (key TEXT, value TEXT);", nil, nil, nil)
        let jsonVal = "{\"conversationId\":\"cb-1\",\"title\":\"Refactor Parser\",\"cwd\":\"/Users/dev/project\",\"createdAt\":1780000000000,\"updatedAt\":1780000002000}"
        let insertSQL = "INSERT INTO ItemTable VALUES ('session:cb-1', '\(jsonVal)');"
        sqlite3_exec(cbDb, insertSQL, nil, nil, nil)
        sqlite3_close(cbDb)

        let convs = AgentSQLiteReader.readCodeBuddyConversations(dbPath: cbPath)
        expectEq(convs.count, 1, "CodeBuddy parsed 1 session")
        expectEq(convs.first?.id, "cb-1", "CodeBuddy id match")
        expectEq(convs.first?.title, "Refactor Parser", "CodeBuddy title match")
    }

    // 5. Copilot test
    let cpPath = tmp.appendingPathComponent("session-store.db").path
    var cpDb: OpaquePointer?
    if sqlite3_open(cpPath, &cpDb) == SQLITE_OK {
        sqlite3_exec(cpDb, "CREATE TABLE sessions (id TEXT, summary TEXT, agent_name TEXT, cwd TEXT, created_at TEXT, updated_at TEXT);", nil, nil, nil)
        sqlite3_exec(cpDb, "INSERT INTO sessions VALUES ('cp-1', 'Explain algorithm', 'copilot', '/Users/test', '2026-02-01T12:00:00Z', '2026-02-01T12:05:00Z');", nil, nil, nil)
        sqlite3_close(cpDb)

        let convs = AgentSQLiteReader.readCopilotConversations(dbPath: cpPath)
        expectEq(convs.count, 1, "Copilot parsed 1 session")
        expectEq(convs.first?.id, "cp-1", "Copilot id match")
        expectEq(convs.first?.title, "Explain algorithm", "Copilot summary match")
    }

    // 6. Trae Modular Agent Sessions test
    let traeModular = tmp.appendingPathComponent("TraeModular")
    let sandboxDir = traeModular.appendingPathComponent("sandbox")
    try? FileManager.default.createDirectory(at: sandboxDir, withIntermediateDirectories: true)
    let sJson = """
    {
      "name": "session-trae-test",
      "permission": [
        { "dir_type": "workspace", "file_inherit_user": "/Users/test/Workspace/SuperProject" }
      ]
    }
    """
    try? sJson.write(to: sandboxDir.appendingPathComponent("session-trae-test.json"), atomically: true, encoding: .utf8)
    let traeConvs = AgentSQLiteReader.readTraeAgentDatabaseSessions(modularDir: traeModular.path)
    expect(traeConvs.contains(where: { $0.id == "session-trae-test" }), "Trae agent session parsed")

    // 7. OpenCode / MiniMax opencode.db test
    let opPath = tmp.appendingPathComponent("opencode.db").path
    var opDb: OpaquePointer?
    if sqlite3_open(opPath, &opDb) == SQLITE_OK {
        sqlite3_exec(opDb, "CREATE TABLE session (id TEXT, title TEXT, time_created INT, time_updated INT, directory TEXT);", nil, nil, nil)
        sqlite3_exec(opDb, "INSERT INTO session VALUES ('ses-1', 'Build API', 1780000000000, 1780000001000, '/Users/test/api');", nil, nil, nil)
        sqlite3_close(opDb)

        let convs = AgentSQLiteReader.readOpenCodeSessions(dbPath: opPath)
        expectEq(convs.count, 1, "OpenCode parsed 1 session")
        expectEq(convs.first?.id, "ses-1", "OpenCode id match")
        expectEq(convs.first?.title, "Build API", "OpenCode title match")
    }

    // 8. Marvis data.db test
    let mvPath = tmp.appendingPathComponent("marvis_data.db").path
    var mvDb: OpaquePointer?
    if sqlite3_open(mvPath, &mvDb) == SQLITE_OK {
        sqlite3_exec(mvDb, "CREATE TABLE conversations (conversation_id TEXT, title TEXT, created_at TEXT, updated_at TEXT);", nil, nil, nil)
        sqlite3_exec(mvDb, "INSERT INTO conversations VALUES ('mv-1', 'Chat with Marvis', '2026-09-28T04:56:15Z', '2026-09-28T05:00:00Z');", nil, nil, nil)
        sqlite3_close(mvDb)

        let convs = AgentSQLiteReader.readMarvisConversations(dbPath: mvPath)
        expectEq(convs.count, 1, "Marvis parsed 1 session")
        expectEq(convs.first?.id, "mv-1", "Marvis id match")
        expectEq(convs.first?.title, "Chat with Marvis", "Marvis title match")
    }
}

func testWorkspaceJsonParsing() {
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-ws-test-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    // Test 1: points to existing dir
    let validJson = """
    { "folder": "file://\(tmp.path)" }
    """
    let jsonPath = tmp.appendingPathComponent("workspace.json")
    try? validJson.write(to: jsonPath, atomically: true, encoding: .utf8)

    let parsed1 = AgentScanner.parseWorkspaceJson(dirPath: tmp.path)
    expectEq(parsed1.path, tmp.path, "parsed path matches")
    expectEq(parsed1.isOrphaned, false, "valid folder is not orphaned")
    expectEq(parsed1.name, tmp.lastPathComponent, "valid folder name")

    // Test 2: points to non-existent dir
    let deadPath = "/path/to/definitely/dead/project_\(UUID().uuidString)"
    let deadJson = """
    { "folder": "file://\(deadPath)" }
    """
    try? deadJson.write(to: jsonPath, atomically: true, encoding: .utf8)

    let parsed2 = AgentScanner.parseWorkspaceJson(dirPath: tmp.path)
    expectEq(parsed2.path, deadPath, "parsed dead path matches")
    expectEq(parsed2.isOrphaned, true, "missing folder is orphaned")
}

func testSQLiteMagicHeader() {
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-sqlite-test-\(UUID().uuidString).db")
    defer { try? FileManager.default.removeItem(at: tmp) }

    // Dummy text file
    try? "not a sqlite file".write(to: tmp, atomically: true, encoding: .utf8)
    expectEq(AgentSQLiteReader.isSQLiteFile(atPath: tmp.path), false, "plain text is not sqlite")

    // Real SQLite file
    try? FileManager.default.removeItem(at: tmp)
    var db: OpaquePointer?
    let rc = sqlite3_open(tmp.path, &db)
    expectEq(rc, SQLITE_OK, "sqlite3_open succeeds")
    sqlite3_exec(db, "CREATE TABLE test (id INT);", nil, nil, nil)
    sqlite3_close(db)

    expectEq(AgentSQLiteReader.isSQLiteFile(atPath: tmp.path), true, "real sqlite file recognized")
    expectEq(AgentSQLiteReader.isEncryptedOrCustomDatabase(atPath: tmp.path), false, "real sqlite is not encrypted")

    // Encrypted dummy file (binary bytes without SQLite header)
    try? FileManager.default.removeItem(at: tmp)
    let encryptedData = Data([0x90, 0x3E, 0x89, 0x59, 0x65, 0x49, 0x46, 0x99, 0xA2, 0xF9, 0xB4, 0x21, 0xF7, 0xB8, 0x6A, 0xDF])
    try? encryptedData.write(to: tmp)
    expectEq(AgentSQLiteReader.isSQLiteFile(atPath: tmp.path), false, "encrypted bytes is not plain sqlite")
    expectEq(AgentSQLiteReader.isEncryptedOrCustomDatabase(atPath: tmp.path), true, "encrypted .db recognized as encrypted")
}

private func makeEntry(
    id: String? = nil, editor: AgentEditorKind = .cursor, scope: AgentDatabaseScope, file: String, dir: String,
    size: UInt64 = 10, mtime: Date = Date(timeIntervalSince1970: 1_000), orphaned: Bool = false,
    name: String = "db", convs: [AgentConversationSummary] = []
) -> AgentDatabaseEntry {
    AgentDatabaseEntry(
        id: id ?? file, editor: editor, scope: scope, filePath: file, fileName: (file as NSString).lastPathComponent,
        storageDirectory: dir, fileSizeBytes: size, lastModified: mtime, workspacePath: orphaned ? "/nonexistent" : nil,
        workspaceName: name, isOrphaned: orphaned, conversationCount: convs.count, conversations: convs
    )
}

func testAgentDatabaseBackupAndDelete() {
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-db-mgmt-\(UUID().uuidString)")
    let wsRoot = tmp.appendingPathComponent("workspaceStorage")
    let wsDir = wsRoot.appendingPathComponent("abc123")
    try? FileManager.default.createDirectory(at: wsDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }
    let known = [AgentKnownPath(label: "ws", fullPath: wsRoot.path, scope: .workspace, isDirectory: true)]

    let dbFile = wsDir.appendingPathComponent("state.vscdb")
    try? "dummy db content".write(to: dbFile, atomically: true, encoding: .utf8)
    try? "wal".write(toFile: dbFile.path + "-wal", atomically: true, encoding: .utf8)
    let entry = makeEntry(scope: .workspace, file: dbFile.path, dir: wsDir.path, size: 16, orphaned: true, name: "Dead/Project")

    let backup = tmp.appendingPathComponent(AgentDatabaseManager.suggestedBackupName(for: entry, now: Date(timeIntervalSince1970: 0)))
    do {
        try AgentDatabaseManager.backupEntry(entry, to: backup)
        expect(FileManager.default.fileExists(atPath: backup.path), "backup file created at chosen URL")
        expect(FileManager.default.fileExists(atPath: backup.path + "-wal"), "backup keeps -wal")
        expect(!backup.lastPathComponent.contains("/"), "backup name has no slash")
        expect(backup.lastPathComponent.hasPrefix("cursor_Dead_Project_"), "backup name sanitised")
    } catch {
        expect(false, "backupEntry failed: \(error)")
    }
    do {
        try AgentDatabaseManager.backupEntry(entry, to: backup)
        expect(false, "backup must not overwrite an existing file")
    } catch {}

    // Refused deletes leave the file in place.
    let outside = makeEntry(scope: .workspace, file: backup.path, dir: tmp.path)
    do {
        try AgentDatabaseManager.deleteEntry(outside, knownPaths: known, appRunning: false)
        expect(false, "delete outside known paths must throw")
    } catch {
        expect(FileManager.default.fileExists(atPath: backup.path), "refused delete keeps file")
    }

    do {
        let freed = try AgentDatabaseManager.deleteEntry(entry, knownPaths: known, appRunning: true)
        expectEq(freed, 16, "freed bytes reported")
        expect(!FileManager.default.fileExists(atPath: wsDir.path), "orphaned workspace folder removed")
        expect(FileManager.default.fileExists(atPath: wsRoot.path), "workspace root itself kept")
    } catch {
        expect(false, "deleteEntry failed: \(error)")
    }
}

func testAgentDeletePolicy() {
    let root = "/Users/t/Library/Application Support/Cursor/User"
    let known = [
        AgentKnownPath(label: "g", fullPath: "\(root)/globalStorage/state.vscdb", scope: .global),
        AgentKnownPath(label: "w", fullPath: "\(root)/workspaceStorage", scope: .workspace, isDirectory: true),
        AgentKnownPath(label: "c", fullPath: "/Users/t/.cache/idx", scope: .vectorCache, isDirectory: true),
    ]
    let ws = "\(root)/workspaceStorage/abc"

    let global = makeEntry(scope: .global, file: "\(root)/globalStorage/state.vscdb", dir: "\(root)/globalStorage")
    expectEq(AgentDeletePolicy.evaluate(global, knownPaths: known, appRunning: false), .allowed(target: "\(root)/globalStorage/state.vscdb", isDirectory: false), "global DB deletable with confirmation")

    let liveWs = makeEntry(scope: .workspace, file: "\(ws)/state.vscdb", dir: ws)
    expectEq(AgentDeletePolicy.evaluate(liveWs, knownPaths: known, appRunning: false), .allowed(target: "\(ws)/state.vscdb", isDirectory: false), "workspace DB deletable when app closed")
    expectEq(AgentDeletePolicy.evaluate(liveWs, knownPaths: known, appRunning: true), .allowed(target: "\(ws)/state.vscdb", isDirectory: false), "workspace DB deletable with confirmation even while app runs")

    let orphan = makeEntry(scope: .workspace, file: "\(ws)/state.vscdb", dir: ws, orphaned: true)
    expectEq(AgentDeletePolicy.evaluate(orphan, knownPaths: known, appRunning: true), .allowed(target: ws, isDirectory: true), "orphaned workspace folder deletable even while app runs")

    let deepOrphan = makeEntry(scope: .workspace, file: "\(ws)/x/state.vscdb", dir: "\(ws)/x", orphaned: true)
    expectEq(AgentDeletePolicy.evaluate(deepOrphan, knownPaths: known, appRunning: false), .outsideKnownPaths, "orphan folder must be a direct child of the root")

    let rootAsDir = makeEntry(scope: .workspace, file: "\(root)/workspaceStorage/state.vscdb", dir: "\(root)/workspaceStorage", orphaned: true)
    expectEq(AgentDeletePolicy.evaluate(rootAsDir, knownPaths: known, appRunning: false), .outsideKnownPaths, "workspace root itself never removed")

    let traversal = makeEntry(scope: .workspace, file: "\(root)/workspaceStorage/../../../../.ssh/id_rsa", dir: ws)
    expectEq(AgentDeletePolicy.evaluate(traversal, knownPaths: known, appRunning: false), .outsideKnownPaths, "path traversal rejected")

    let forensic = makeEntry(scope: .workspace, file: "/Users/t/forensics/database.db", dir: "/Users/t/forensics")
    expectEq(AgentDeletePolicy.evaluate(forensic, knownPaths: known, appRunning: false), .outsideKnownPaths, "copies outside known paths untouched")

    let cache = makeEntry(scope: .vectorCache, file: "/Users/t/.cache/idx/k.db", dir: "/Users/t/.cache/idx")
    expectEq(AgentDeletePolicy.evaluate(cache, knownPaths: known, appRunning: false), .allowed(target: "/Users/t/.cache/idx/k.db", isDirectory: false), "cache DB deletable")

    let nestedRoot = "/Users/t/Library/Application Support/微信开发者工具"
    let nestedKnown = [AgentKnownPath(label: "wc", fullPath: nestedRoot, scope: .workspace, isDirectory: true)]
    let nestedDir = "\(nestedRoot)/hash123/Default/Editor/1.78/user-data/User/workspaceStorage/proj456"
    let nestedOrphan = makeEntry(scope: .workspace, file: "\(nestedDir)/state.vscdb", dir: nestedDir, orphaned: true)
    expectEq(AgentDeletePolicy.evaluate(nestedOrphan, knownPaths: nestedKnown, appRunning: false), .allowed(target: nestedDir, isDirectory: true), "nested profile workspaceStorage orphan deletable")

    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-orphans-\(UUID().uuidString)")
    let wsRoot = tmp.appendingPathComponent("workspaceStorage")
    let good = wsRoot.appendingPathComponent("good")
    try? FileManager.default.createDirectory(at: good, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }
    try? "x".write(to: good.appendingPathComponent("state.vscdb"), atomically: true, encoding: .utf8)
    let tmpKnown = [AgentKnownPath(label: "w", fullPath: wsRoot.path, scope: .workspace, isDirectory: true)]
    let orphans = [
        makeEntry(scope: .workspace, file: good.appendingPathComponent("state.vscdb").path, dir: good.path, size: 5, orphaned: true),
        makeEntry(scope: .workspace, file: "/elsewhere/state.vscdb", dir: "/elsewhere", size: 7, orphaned: true),
    ]
    let result = AgentDatabaseManager.cleanOrphanedEntries(orphans, knownPaths: { _ in tmpKnown })
    expectEq(result.deletedIds.count, 1, "one orphan cleaned")
    expectEq(result.skipped, 1, "orphan outside known paths skipped")
    expectEq(result.bytesFreed, 5, "only cleaned bytes counted")
}

func testAgentChatCatalog() {
    let c1 = AgentConversationSummary(id: "a", title: "Fix navbar", updatedAt: Date(timeIntervalSince1970: 300))
    let c2 = AgentConversationSummary(id: "b", title: "Refactor store", createdAt: Date(timeIntervalSince1970: 500), snippet: "PharosCore")
    let c3 = AgentConversationSummary(id: "c", title: "Undated")
    let entries = [
        makeEntry(id: "e1", editor: .cursor, scope: .workspace, file: "/a/1.db", dir: "/a", size: 100, mtime: Date(timeIntervalSince1970: 10), name: "Beta", convs: [c1, c3]),
        makeEntry(id: "e2", editor: .cursor, scope: .global, file: "/a/2.db", dir: "/a", size: 50, mtime: Date(timeIntervalSince1970: 30), name: "alpha", convs: [c2]),
        makeEntry(id: "e3", editor: .trae, scope: .vectorCache, file: "/b/3.db", dir: "/b", size: 300, mtime: Date(timeIntervalSince1970: 20), orphaned: true, name: "Gamma"),
    ]

    let sums = AgentChatCatalog.summarize(entries)
    expectEq(sums.map(\.editor), [.trae, .cursor], "summaries sorted by size")
    let cursor = sums.first { $0.editor == .cursor }
    expectEq(cursor?.totalBytes, 150, "cursor total")
    expectEq(cursor?.workspaceBytes, 100, "cursor workspace bytes")
    expectEq(cursor?.globalBytes, 50, "cursor global bytes")
    expectEq(cursor?.databaseCount, 2, "cursor db count")
    expectEq(cursor?.conversationCount, 3, "cursor conversation count")
    expectEq(cursor?.lastModified, Date(timeIntervalSince1970: 30), "cursor latest mtime")
    expectEq(sums.first?.orphanedCount, 1, "trae orphan count")

    expectEq(AgentChatCatalog.sorted(entries, by: .sizeDesc).map(\.id), ["e3", "e1", "e2"], "sort by size")
    expectEq(AgentChatCatalog.sorted(entries, by: .mtimeDesc).map(\.id), ["e2", "e3", "e1"], "sort by mtime")
    expectEq(AgentChatCatalog.sorted(entries, by: .nameAsc).map(\.id), ["e2", "e1", "e3"], "sort by name, case-insensitive")

    expect(AgentChatCatalog.matches(entries[0], query: "  NAVBAR "), "matches conversation title, trimmed and case-insensitive")
    expect(AgentChatCatalog.matches(entries[1], query: "pharoscore"), "matches conversation snippet")
    expect(AgentChatCatalog.matches(entries[2], query: "/b/"), "matches file path")
    expect(!AgentChatCatalog.matches(entries[2], query: "navbar"), "no false match")
    expect(AgentChatCatalog.matches(entries[2], query: ""), "empty query matches all")

    let refs = AgentChatCatalog.conversations(for: .cursor, in: entries)
    expectEq(refs.map(\.conversation.id), ["b", "a", "c"], "merged conversations newest first, undated last")
    expectEq(refs.first?.databaseName, "alpha", "conversation knows its database")
    expectEq(refs.first?.scope, .global, "conversation knows its scope")
    expectEq(AgentChatCatalog.conversations(for: .cursor, in: entries, query: "fix").map(\.conversation.id), ["a"], "conversation search")
    expectEq(Set(refs.map(\.id)).count, refs.count, "conversation ref ids unique")

    expect(!AgentChatCatalog.isTruncated(entries), "small DBs not truncated")
    let many = (0..<100).map { AgentConversationSummary(id: "\($0)", title: "t") }
    expect(AgentChatCatalog.isTruncated([makeEntry(scope: .global, file: "/x", dir: "/", convs: many)]), "DB at reader cap is truncated")
}

func testLiveAgentScanner() {
    let list = AgentScanner.scan()
    print("Detected \(list.count) AI agent databases (\(list.filter(\.isOrphaned).count) orphaned).")
    for entry in list.prefix(5) {
        let mb = Double(entry.fileSizeBytes) / (1024 * 1024)
        print("  - [\(entry.editor.displayName)] \(entry.fileName) (\(String(format: "%.1f", mb)) MB, \(entry.conversationCount) convs): \(entry.workspaceName)")
    }
    expect(list.count > 0, "found local AI agent databases")
}

func testCustomApplicationScanner() {
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-custom-app-\(UUID().uuidString)")
    let home = tmp.appendingPathComponent("fake-home")
    let appBundle = tmp.appendingPathComponent("MyCustomAI.app")
    let contents = appBundle.appendingPathComponent("Contents")
    try? FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    // 1. Write Info.plist
    let plist: [String: Any] = [
        "CFBundleIdentifier": "com.example.mycustomai",
        "CFBundleName": "MyCustomAI",
        "CFBundleDisplayName": "My Custom AI",
        "CFBundleExecutable": "MyCustomAI"
    ]
    let plistData = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    try? plistData?.write(to: contents.appendingPathComponent("Info.plist"))

    // 2. Create Application Support directories & databases
    let appSupport = home.appendingPathComponent("Library/Application Support/My Custom AI")
    let wsDir = appSupport.appendingPathComponent("User/workspaceStorage/ws101")
    try? FileManager.default.createDirectory(at: wsDir, withIntermediateDirectories: true)

    // A. SQLite database in appSupport root
    let dbPath = appSupport.appendingPathComponent("conversations.db").path
    var db: OpaquePointer?
    if sqlite3_open(dbPath, &db) == SQLITE_OK {
        sqlite3_exec(db, "CREATE TABLE chats (id TEXT, title TEXT, created_at TEXT);", nil, nil, nil)
        sqlite3_exec(db, "INSERT INTO chats VALUES ('c1', 'Custom chat session 1', '2026-10-18 12:00:00');", nil, nil, nil)
        sqlite3_close(db)
    }

    // B. VSCode-style workspaceStorage state.vscdb
    let wsDbPath = wsDir.appendingPathComponent("state.vscdb").path
    if sqlite3_open(wsDbPath, &db) == SQLITE_OK {
        sqlite3_exec(db, "CREATE TABLE ItemTable (key TEXT, value TEXT);", nil, nil, nil)
        sqlite3_close(db)
    }
    let wsJson: [String: Any] = ["folder": "file:///Users/test/workspace/myproject"]
    if let d = try? JSONSerialization.data(withJSONObject: wsJson) {
        try? d.write(to: wsDir.appendingPathComponent("workspace.json"))
    }

    // 3. Scan the application
    let entries = AgentScanner.scanApplication(at: appBundle.path, homeDirectory: home.path)
    expect(entries.count >= 2, "found at least 2 databases in custom app (found \(entries.count))")

    for entry in entries {
        expectEq(entry.editor, .custom, "editor kind is custom")
        expectEq(entry.customEditorName, "My Custom AI", "resolved name matches CFBundleDisplayName")
        expectEq(entry.customAppPath, appBundle.path, "customAppPath recorded")
    }

    // Verify conversation parsing from generic reader
    if let convDb = entries.first(where: { $0.fileName == "conversations.db" }) {
        expectEq(convDb.conversationCount, 1, "parsed 1 conversation from chats table")
        expectEq(convDb.conversations.first?.title, "Custom chat session 1", "conversation title matches")
    }

    // 4. Summarize and verify grouping
    let summaries = AgentChatCatalog.summarize(entries)
    expectEq(summaries.count, 1, "custom app summarized into 1 card")
    expectEq(summaries.first?.displayName, "My Custom AI", "summary displays custom name")
    expectEq(summaries.first?.customAppPath, appBundle.path, "summary preserves app path")

    // 5. Test scan with customAppPaths
    let allEntries = AgentScanner.scan(homeDirectory: home.path, customAppPaths: [appBundle.path])
    expect(allEntries.contains { $0.customEditorName == "My Custom AI" }, "scan(customAppPaths:) includes custom app")
}

func testIncrementalAgentScanning() {
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-inc-\(UUID().uuidString)")
    let home = tmp.appendingPathComponent("fake-home")
    let wsDir = home.appendingPathComponent("Library/Application Support/Cursor/User/workspaceStorage/test-ws-hash")
    let liveProject = tmp.appendingPathComponent("my-live-project")

    try? FileManager.default.createDirectory(at: wsDir, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: liveProject, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    // 1. Create workspace.json
    let wsJson: [String: Any] = ["folder": "file://\(liveProject.path)"]
    if let d = try? JSONSerialization.data(withJSONObject: wsJson) {
        try? d.write(to: wsDir.appendingPathComponent("workspace.json"))
    }

    // 2. Create state.vscdb with 1 initial session
    let dbPath = wsDir.appendingPathComponent("state.vscdb").path
    var db: OpaquePointer?
    if sqlite3_open(dbPath, &db) == SQLITE_OK {
        sqlite3_exec(db, "CREATE TABLE composerHeaders (composerId TEXT, createdAt INT, lastUpdatedAt INT, value TEXT);", nil, nil, nil)
        let jsonVal = "{\"name\":\"Initial First Session\",\"unifiedMode\":\"agent\"}"
        sqlite3_exec(db, "INSERT INTO composerHeaders VALUES ('c1', 1780000000000, 1780000000000, '\(jsonVal)');", nil, nil, nil)
        sqlite3_close(db)
    }

    // Initial Scan (cold scan)
    let initialEntries = AgentScanner.scan(homeDirectory: home.path)
    expectEq(initialEntries.count, 1, "Cold scan found exactly 1 database")
    guard let firstEntry = initialEntries.first else {
        expect(false, "Expected firstEntry to exist")
        return
    }
    expectEq(firstEntry.conversationCount, 1, "First scan parsed 1 conversation")
    expectEq(firstEntry.conversations.first?.title, "Initial First Session", "Conversation title matches")
    expectEq(firstEntry.isOrphaned, false, "Live workspace is not orphaned")
    expect(firstEntry.fingerprint != nil, "Database entry contains valid fingerprint")

    // Second Scan (Cache HIT - unchanged database)
    let cachedEntries = AgentScanner.scanAll(homeDirectory: home.path, previousEntries: initialEntries)
    expectEq(cachedEntries.count, 1, "Cached scan returned 1 database")
    guard let cachedEntry = cachedEntries.first else {
        expect(false, "Expected cachedEntry to exist")
        return
    }
    expectEq(cachedEntry.conversationCount, 1, "Cached scan preserved conversation count")
    expectEq(cachedEntry.conversations.first?.title, "Initial First Session", "Cached conversation title preserved")
    expect(cachedEntry.fingerprint?.matchesPrevious(entry: firstEntry) == true, "Fingerprint matches previous entry")

    // Dynamic Orphan Update on Cache Hit
    // Remove the project directory without modifying the database
    try? FileManager.default.removeItem(at: liveProject)
    let orphanEntries = AgentScanner.scanAll(homeDirectory: home.path, previousEntries: cachedEntries)
    expectEq(orphanEntries.count, 1, "Orphan scan returned 1 database")
    guard let orphanEntry = orphanEntries.first else {
        expect(false, "Expected orphanEntry to exist")
        return
    }
    expectEq(orphanEntry.isOrphaned, true, "Workspace dynamically marked as orphaned")
    expectEq(orphanEntry.conversationCount, 1, "Conversations preserved from cache on orphan state change")

    // Modification Detection (Cache MISS - write new conversation into SQLite)
    if sqlite3_open(dbPath, &db) == SQLITE_OK {
        let jsonVal2 = "{\"name\":\"Second Added Session\",\"unifiedMode\":\"chat\"}"
        sqlite3_exec(db, "INSERT INTO composerHeaders VALUES ('c2', 1780000005000, 1780000005000, '\(jsonVal2)');", nil, nil, nil)
        sqlite3_close(db)
    }
    // Update mtime to ensure filesystem reflects change
    let futureDate = Date().addingTimeInterval(5)
    try? FileManager.default.setAttributes([.modificationDate: futureDate], ofItemAtPath: dbPath)

    let updatedEntries = AgentScanner.scanAll(homeDirectory: home.path, previousEntries: orphanEntries)
    expectEq(updatedEntries.count, 1, "Updated scan returned 1 database")
    guard let updatedEntry = updatedEntries.first else {
        expect(false, "Expected updatedEntry to exist")
        return
    }
    expectEq(updatedEntry.conversationCount, 2, "Detected modified database and read 2 conversations")
    expect(updatedEntry.conversations.contains { $0.title == "Second Added Session" }, "New conversation loaded on cache miss")

    // WAL Companion File Detection
    let walPath = dbPath + "-wal"
    try? "dummy-wal-journal-data".write(toFile: walPath, atomically: true, encoding: .utf8)
    let walEntries = AgentScanner.scanAll(homeDirectory: home.path, previousEntries: updatedEntries)
    guard let walEntry = walEntries.first else {
        expect(false, "Expected walEntry to exist")
        return
    }
    expect(walEntry.fingerprint?.walSizeBytes ?? 0 > 0, "Fingerprint captured WAL file size")
    expect(walEntry.fileSizeBytes > updatedEntry.fileSizeBytes, "Total size includes WAL journal size")

    // Force Full Scan (previousEntries: [])
    let fullEntries = AgentScanner.scanAll(homeDirectory: home.path, previousEntries: [])
    expectEq(fullEntries.count, 1, "Full scan returned 1 database")
    expectEq(fullEntries.first?.conversationCount, 2, "Full scan parsed all conversations without cache")
}

func testAgentStorageTreemap() {
    let summaries = [
        AgentEditorSummary(
            editor: .cursor, totalBytes: 600, databaseCount: 4, conversationCount: 20,
            workspaceBytes: 400, globalBytes: 150, cacheBytes: 50, orphanedCount: 1, lastModified: nil
        ),
        AgentEditorSummary(
            editor: .antigravity, totalBytes: 300, databaseCount: 2, conversationCount: 12,
            workspaceBytes: 200, globalBytes: 100, cacheBytes: 0, orphanedCount: 0, lastModified: nil
        ),
        AgentEditorSummary(
            editor: .trae, totalBytes: 100, databaseCount: 1, conversationCount: 3,
            workspaceBytes: 0, globalBytes: 80, cacheBytes: 20, orphanedCount: 0, lastModified: nil
        ),
        AgentEditorSummary(
            editor: .zed, totalBytes: 0, databaseCount: 1, conversationCount: 0,
            workspaceBytes: 0, globalBytes: 0, cacheBytes: 0, orphanedCount: 0, lastModified: nil
        )
    ]

    let bounds = CGRect(x: 0, y: 0, width: 400, height: 200)
    let tiles = AgentStorageTreemap.tiles(for: summaries, in: bounds)
    expectEq(tiles.count, 3, "zero-byte summaries excluded from treemap tiles")
    expectEq(tiles.map(\.summary.editor), [.cursor, .antigravity, .trae], "tiles ordered descending by bytes")

    let totalArea = tiles.reduce(0.0) { $0 + Double($1.frame.width * $1.frame.height) }
    expect(abs(totalArea - 80_000.0) < 0.01, "tiles cover full bounds area")
    for i in 0..<tiles.count {
        expect(bounds.contains(tiles[i].frame), "tile \(i) stays within bounds")
        for j in (i + 1)..<tiles.count {
            let intersection = tiles[i].frame.intersection(tiles[j].frame)
            expect(intersection.isNull || intersection.width < 0.001 || intersection.height < 0.001, "tiles \(i) and \(j) do not overlap")
        }
    }

    let totals = AgentStorageTreemap.scopeTotals(for: summaries)
    expectEq(totals.workspaceBytes, 600, "scope totals workspace")
    expectEq(totals.globalBytes, 330, "scope totals global")
    expectEq(totals.cacheBytes, 70, "scope totals cache")
    expectEq(totals.totalBytes, 1000, "scope totals sum")

    // Archive tier partitioning (Option C: Spotlights + Attention + Compact)
    let now = Date()
    func makeEntry(_ id: String, bytes: UInt64, orphaned: Bool = false) -> AgentDatabaseEntry {
        AgentDatabaseEntry(
            id: id, editor: .cursor, scope: .workspace,
            filePath: "/tmp/\(id)/state.vscdb", fileName: "state.vscdb",
            storageDirectory: "/tmp/\(id)", fileSizeBytes: bytes,
            lastModified: now, workspacePath: "/tmp/\(id)", workspaceName: id,
            isOrphaned: orphaned, conversationCount: 0, conversations: []
        )
    }
    let dbEntries = [
        makeEntry("giant", bytes: 500_000_000),
        makeEntry("second", bytes: 120_000_000),
        makeEntry("orphan", bytes: 4_000_000, orphaned: true),
        makeEntry("bloated3", bytes: 110_000_000),
        makeEntry("tiny1", bytes: 12_000),
        makeEntry("tiny2", bytes: 8_000)
    ]
    let part = AgentArchiveTiers.partition(dbEntries)
    expectEq(part.spotlights.map(\.id), ["giant", "second"], "top two heavy entries spotlighted")
    expectEq(part.attention.map(\.id), ["orphan", "bloated3"], "orphaned and >=100MB entries routed to attention")
    expectEq(part.compact.map(\.id), ["tiny1", "tiny2"], "small healthy entries routed to compact shelf")

    // Chronological timeline bucketing
    let cal = Calendar(identifier: .gregorian)
    let refNow = cal.date(from: DateComponents(year: 2026, month: 6, day: 20, hour: 15))!
    func makeRef(_ id: String, daysAgo: Int?) -> AgentConversationRef {
        let d = daysAgo.flatMap { cal.date(byAdding: .day, value: -$0, to: refNow) }
        return AgentConversationRef(
            conversation: AgentConversationSummary(id: id, title: id, updatedAt: d),
            entryId: "e1", databaseName: "db", databasePath: "/tmp/db", scope: .workspace
        )
    }
    let timeline = AgentConversationTimeline.group(
        [makeRef("a", daysAgo: 0), makeRef("b", daysAgo: 3), makeRef("c", daysAgo: 15), makeRef("d", daysAgo: 90), makeRef("e", daysAgo: nil)],
        now: refNow,
        calendar: cal
    )
    expectEq(timeline.map(\.bucket), [.today, .pastWeek, .thisMonth, .earlier], "timeline buckets ordered chronologically")
    expectEq(timeline[0].items.map(\.conversation.id), ["a"], "today bucket")
    expectEq(timeline[1].items.map(\.conversation.id), ["b"], "past week bucket")
    expectEq(timeline[2].items.map(\.conversation.id), ["c"], "this month bucket")
    expectEq(timeline[3].items.map(\.conversation.id), ["d", "e"], "earlier + undated bucket")

    // Unified interlocking proportional Bento layout planner
    let fracs = AgentBentoLayout.normalizedFractions(for: [900, 100, 1], minFraction: 0.24)
    expectEq(fracs.count, 3, "three normalized fractions")
    expect(abs(fracs.reduce(0, +) - 1.0) < 0.001, "fractions sum to 1.0")
    expect(fracs[0] > fracs[1] && fracs[1] >= fracs[2], "larger weights receive wider columns")
    expect(fracs[2] >= 0.239, "smallest column respects readability floor")

    let tenEntries = (0..<10).map { idx in
        makeEntry("db-\(idx)", bytes: UInt64(10 - idx) * 10_000_000)
    }
    let bentoRows = AgentBentoLayout.plan(tenEntries, weightOf: \.fileSizeBytes)
    expectEq(bentoRows.count, 3, "10 items pack into 1 interlocking hero + 1 weighted row + 1 compact row")
    if case .interlockingHero(let lead, let tr, let br, let leadFrac) = bentoRows[0] {
        expectEq(lead.id, "db-0", "interlocking hero lead is #1")
        expectEq(tr.id, "db-1", "interlocking top-right is #2")
        expectEq(br.id, "db-2", "interlocking bottom-right is #3")
        expect(leadFrac >= 0.52 && leadFrac <= 0.64, "lead fraction stays in balanced range")
    } else {
        expect(false, "expected interlockingHero as first row")
    }
    if case .weightedRow(let weighted) = bentoRows[1] {
        expectEq(weighted.map(\.id), ["db-3", "db-4", "db-5"], "second row holds items #4..#6")
    } else {
        expect(false, "expected weightedRow as second row")
    }
    if case .compactRow(let compact) = bentoRows[2] {
        expectEq(compact.map(\.id), ["db-6", "db-7", "db-8", "db-9"], "third row holds compact tiles #7..#10")
    } else {
        expect(false, "expected compactRow as third row")
    }

    // Perceptual storage-to-depth mapper (AgentStorageDepth)
    let maxGiant: UInt64 = 7_500_000_000
    let dGiant = AgentStorageDepth.intensity(bytes: maxGiant, maxBytes: maxGiant)
    let d420M = AgentStorageDepth.intensity(bytes: 420_000_000, maxBytes: maxGiant)
    let d20M = AgentStorageDepth.intensity(bytes: 20_000_000, maxBytes: maxGiant)
    let d100K = AgentStorageDepth.intensity(bytes: 100_000, maxBytes: maxGiant)
    let dZero = AgentStorageDepth.intensity(bytes: 0, maxBytes: maxGiant)
    expect(abs(dGiant - 1.0) < 0.001, "largest multi-GB archive reaches full depth 1.0")
    expect(dGiant > d420M && d420M > d20M && d20M > d100K && d100K > dZero, "depth strictly monotonic with size")
    expectEq(dZero, 0.0, "zero-byte database maps to 0.0 depth")
    expect(d420M > 0.65 && d420M < 0.85, "420MB peer stays visibly shaded rather than flattened by 7.5GB giant")

    let dTinyMax = AgentStorageDepth.intensity(bytes: 120_000, maxBytes: 120_000)
    let dTinyHalf = AgentStorageDepth.intensity(bytes: 40_000, maxBytes: 120_000)
    expect(dTinyMax <= 0.40 && dTinyMax >= 0.34, "all-KB set stays gently shaded instead of full obsidian")
    expect(dTinyMax > dTinyHalf && dTinyHalf > 0, "all-KB set still preserves relative depth ordering")
}
