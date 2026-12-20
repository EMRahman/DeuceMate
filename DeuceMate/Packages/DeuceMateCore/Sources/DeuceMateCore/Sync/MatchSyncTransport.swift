// MatchSyncTransport.swift — shared WCSession transport used by both targets.
//
// Wraps the choice between sendMessage / transferUserInfo / transferFile so the
// per-platform delegates only have to express *intent* (send a record, send
// history, send a control message) rather than re-implement the size/reachability
// branching on each side.
//
// The transport talks to WCSession through the `MatchSyncSessing` seam below
// rather than to `WCSession` directly. That keeps the reachability- and
// size-gated routing logic in pure Foundation so it compiles — and is
// unit-testable with a fake session — on macOS, where WatchConnectivity is
// unavailable. The real `WCSession` conformance lives behind the
// `canImport(WatchConnectivity)` guard at the bottom of this file.
import Foundation
import os

/// Threshold at which we switch from `transferUserInfo` to `transferFile` for
/// large payloads. WCSession's documented limit is higher (~262KB) but the
/// transferUserInfo queue gets backed up by anything close to it; staying
/// well under keeps history sync responsive.
public let matchSyncUserInfoSizeLimit = 64_000

/// Minimal seam over the `WCSession` methods `MatchSyncTransport` relies on.
///
/// Abstracting these few calls (rather than depending on `WCSession` directly)
/// lets the transport's routing logic build and run on macOS package tests with
/// a fake session standing in for the unavailable WatchConnectivity stack.
public protocol MatchSyncSessing: AnyObject {
    /// True once the session has finished activating.
    var isActivated: Bool { get }
    /// True when the peer device is currently reachable for live `sendMessage`.
    var isReachable: Bool { get }
    /// Live message send. Mirrors `WCSession.sendMessage(_:replyHandler:errorHandler:)`.
    func sendMessage(_ message: [String: Any],
                     replyHandler: (([String: Any]) -> Void)?,
                     errorHandler: ((Error) -> Void)?)
    /// Background-queued dictionary delivery (survives the peer being asleep).
    func queueUserInfo(_ userInfo: [String: Any])
    /// Background file transfer for payloads too large for `queueUserInfo`.
    func transferFile(at url: URL, metadata: [String: Any]?)
    /// Coalesced latest-state dictionary delivery (survives unreachable peers).
    func updateApplicationContext(_ context: [String: Any]) throws
    /// Cancel any queued user-info or file transfers carrying one of `transferIDs`.
    func cancelTransfers(withIDs transferIDs: Set<UUID>)
}

public extension MatchSyncSessing {
    func updateApplicationContext(_ context: [String: Any]) throws {}
    func cancelTransfers(withIDs transferIDs: Set<UUID>) {}
}

public final class MatchSyncTransport {
    private let session: MatchSyncSessing
    /// Called on the enqueueing thread, including an asynchronous live-send failure.
    public var onBackgroundTransferQueued: (() -> Void)?
    private let logger: Logger

    /// Designated initialiser. Takes any `MatchSyncSessing` so tests can inject a
    /// fake; production code uses the `WCSession` convenience initialiser below.
    public init(session: MatchSyncSessing,
                logger: Logger = Logger(subsystem: "com.deucemate.sync", category: "Transport")) {
        self.session = session
        self.logger = logger
    }

    // MARK: - State

    public var isActivated: Bool { session.isActivated }
    public var isReachable: Bool { session.isReachable }

    // MARK: - Sending records

    /// Sends a single `MatchRecord` checkpoint. When the peer is reachable we
    /// use `sendMessage` for fast delivery. When unreachable, in-progress
    /// checkpoints are silently dropped (a subsequent checkpoint will supersede
    /// them) but any standalone announcement is queued via `transferUserInfo`
    /// so it survives the peer's screen being locked.
    ///
    /// `completedClearsActive` controls whether the payload also tells the peer
    /// to clear its "active match" pointer (only true for finalised records).
    public func sendRecord(
        _ record: MatchRecord,
        completedClearsActive: Bool,
        announcement: String?
    ) {
        guard isActivated else { return }
        let data: Data
        do {
            data = try MatchSyncMessage.encode(record)
        } catch {
            logger.error("Failed to encode record \(record.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return
        }
        if session.isReachable {
            let msg = MatchSyncPayloadBuilder.checkpointPayload(
                recordData: data,
                recordID: record.id,
                completedClearsActive: completedClearsActive,
                announcement: announcement
            )
            session.sendMessage(msg, replyHandler: nil) { [weak self] error in
                self?.logger.error("sendRecord failed: \(error.localizedDescription, privacy: .public)")
                if completedClearsActive {
                    self?.queueCompletedRecord(data: data, payload: msg, announcement: announcement)
                } else if let ann = announcement {
                    self?.queueAnnouncement(ann)
                }
            }
        } else if completedClearsActive {
            let msg = MatchSyncPayloadBuilder.checkpointPayload(
                recordData: data,
                recordID: record.id,
                completedClearsActive: true,
                announcement: announcement
            )
            queueCompletedRecord(data: data, payload: msg, announcement: announcement)
        } else if let ann = announcement {
            queueAnnouncement(ann)
        }
    }

    private func queueCompletedRecord(data: Data, payload: [String: Any], announcement: String?) {
        if data.count > matchSyncUserInfoSizeLimit {
            transferAsFile(data, key: MatchSyncKey.singleMatch)
            var control: [String: Any] = [MatchSyncKey.clearActiveMatch: true]
            if let announcement { control[MatchSyncKey.liveAnnouncement] = announcement }
            queueUserInfo(control)
        } else {
            queueUserInfo(payload)
        }
    }

    /// Sends a single `MatchRecord` reliably, falling back to `transferUserInfo`
    /// when the peer is unreachable. Used for one-shot pushes (manual entry
    /// recovery) where silent drop is unacceptable.
    public func sendRecordReliable(_ record: MatchRecord, transferID: UUID? = nil,
                                   onQueued: (() -> Void)? = nil, onFailure: (() -> Void)? = nil) {
        guard isActivated, let data = try? MatchSyncMessage.encode(record) else {
            logger.error("Could not prepare reliable record")
            onFailure?()
            return
        }
        let payload = MatchSyncPayloadBuilder.singleRecordPayload(data: data, transferID: transferID)
        let enqueue = { [weak self] in
            guard let self else { return }
            if data.count > matchSyncUserInfoSizeLimit {
                guard self.transferAsFile(data, key: MatchSyncKey.singleMatch, transferID: transferID) else {
                    onFailure?()
                    return
                }
            } else {
                self.queueUserInfo(payload)
            }
            onQueued?()
        }
        if session.isReachable && (transferID == nil || data.count <= matchSyncUserInfoSizeLimit) {
            session.sendMessage(payload, replyHandler: nil) { _ in enqueue() }
        } else {
            enqueue()
        }
    }

    /// Sends the full match history. Switches to `transferFile` when the encoded
    /// payload would exceed the userInfo size limit (large back-catalogues).
    public func sendHistory(_ records: [MatchRecord]) {
        guard isActivated, !records.isEmpty else { return }
        let data: Data
        do {
            data = try MatchSyncMessage.encode(records)
        } catch {
            logger.error("Failed to encode history: \(error.localizedDescription, privacy: .public)")
            return
        }
        if data.count > matchSyncUserInfoSizeLimit {
            transferAsFile(data, key: MatchSyncKey.matchHistory)
        } else {
            queueUserInfo(MatchSyncPayloadBuilder.historyPayload(data: data))
        }
    }

    // MARK: - Control messages

    /// Cancels any still-queued user-info or file transfers matching `transferIDs`
    /// so a deleted or superseded match cannot arrive after a delete command.
    public func cancelTransfers(withIDs transferIDs: Set<UUID>) {
        guard isActivated, !transferIDs.isEmpty else { return }
        session.cancelTransfers(withIDs: transferIDs)
    }

    /// Application reply, with no queue or retry. The caller owns its timeout.
    public func requestLiveState(_ request: LiveMatchRequest,
                                 completion: @escaping (Result<LiveMatchReply, Error>) -> Void) {
        guard isActivated, isReachable else {
            completion(.failure(NSError(domain: "LiveMatch", code: 1,
                                        userInfo: [NSLocalizedDescriptionKey: "Watch is unavailable."])))
            return
        }
        do {
            let payload = try MatchSyncPayloadBuilder.liveRequest(request)
            session.sendMessage(payload, replyHandler: { payload in
                do {
                    guard let data = payload[MatchSyncKey.liveReply] as? Data,
                          data.count <= matchSyncUserInfoSizeLimit else {
                        throw NSError(domain: "LiveMatch", code: 2)
                    }
                    let reply = try JSONDecoder().decode(LiveMatchReply.self, from: data)
                    guard reply.version == 1 else { throw NSError(domain: "LiveMatch", code: 3) }
                    completion(.success(reply))
                } catch { completion(.failure(error)) }
            }, errorHandler: { completion(.failure($0)) })
        } catch { completion(.failure(error)) }
    }

    /// Sends a control payload (e.g. `clearActiveMatch`, `requestFullHistory`).
    /// `queueOnFailure` controls whether unreachable / errored sends fall back
    /// to `transferUserInfo`.
    ///
    /// `onUndelivered` runs when the payload was neither sent nor queued, or when
    /// a live send reported an error and was not queued. It may run on a
    /// background queue. An error is ambiguous, because the peer may still have
    /// received the message, so callers must not treat it as proof of non-delivery
    /// or retry automatically.
    public func sendControl(
        _ payload: [String: Any],
        queueOnFailure: Bool,
        onUndelivered: (() -> Void)? = nil
    ) {
        guard isActivated else {
            onUndelivered?()
            return
        }
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil) { [weak self] error in
                self?.logger.error("sendControl failed: \(error.localizedDescription, privacy: .public)")
                if queueOnFailure {
                    self?.queueUserInfo(payload)
                } else {
                    onUndelivered?()
                }
            }
        } else if queueOnFailure {
            queueUserInfo(payload)
        } else {
            onUndelivered?()
        }
    }

    /// Updates the WatchConnectivity application context with the latest
    /// coalesced state dictionary. Returns true when an activated session
    /// accepted the context.
    @discardableResult
    public func updateApplicationContext(_ context: [String: Any]) -> Bool {
        guard isActivated else { return false }
        do {
            try session.updateApplicationContext(context)
            return true
        } catch {
            logger.error("updateApplicationContext failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// Sends a TTS announcement. `completion(true)` means the peer was
    /// reachable and acknowledged; `completion(false)` means we fell back to
    /// `transferUserInfo` (announcement still queued, but no live reply).
    public func sendAnnouncement(_ text: String, completion: @escaping (Bool) -> Void) {
        guard isActivated else { completion(false); return }
        if session.isReachable {
            session.sendMessage(
                [MatchSyncKey.liveAnnouncement: text],
                replyHandler: { _ in completion(true) },
                errorHandler: { [weak self] error in
                    self?.logger.error("sendAnnouncement failed: \(error.localizedDescription, privacy: .public)")
                    self?.queueAnnouncement(text)
                    completion(false)
                }
            )
        } else {
            queueAnnouncement(text)
            completion(false)
        }
    }

    /// Pings the peer with a reply-handler. `completion(true, nil)` on reply,
    /// `completion(false, message)` otherwise.
    public func ping(completion: @escaping (Bool, String) -> Void) {
        guard isActivated else { completion(false, "Session not activated"); return }
        guard session.isReachable else {
            completion(false, "Peer not reachable")
            return
        }
        session.sendMessage(
            ["ping": true],
            replyHandler: { _ in completion(true, "Peer replied") },
            errorHandler: { error in completion(false, "Error: \(error.localizedDescription)") }
        )
    }

    // MARK: - Private

    private func queueUserInfo(_ payload: [String: Any]) {
        session.queueUserInfo(payload)
        onBackgroundTransferQueued?()
    }

    private func queueAnnouncement(_ text: String) {
        queueUserInfo([MatchSyncKey.liveAnnouncement: text])
    }

    /// Data-at-rest class for the staged copy of a file transfer. The staged file
    /// holds full match records, so it gets the same protection as the canonical
    /// stores; protection stops at first unlock (not `.completeFileProtection`)
    /// because background WatchConnectivity delivery can run while the device is
    /// locked. Unavailable outside iOS/watchOS, where the package builds for the
    /// macOS test host.
    private static var stagedFileWriteOptions: Data.WritingOptions {
        #if os(iOS) || os(watchOS)
        return [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        return [.atomic]
        #endif
    }

    @discardableResult
    private func transferAsFile(_ data: Data, key: String, transferID: UUID? = nil) -> Bool {
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(key)-\(UUID().uuidString).json")
        do {
            try data.write(to: tmpURL, options: Self.stagedFileWriteOptions)
            var metadata = ["key": key]
            metadata[MatchSyncKey.watchTransferID] = transferID?.uuidString
            session.transferFile(at: tmpURL, metadata: metadata)
            onBackgroundTransferQueued?()
            // WCSession copies the file internally; clean up our temp copy.
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) {
                try? FileManager.default.removeItem(at: tmpURL)
            }
            return true
        } catch {
            logger.error("transferAsFile failed: \(error.localizedDescription, privacy: .public)")
            try? FileManager.default.removeItem(at: tmpURL)
            return false
        }
    }
}

// MARK: - WCSession conformance

#if canImport(WatchConnectivity)
import WatchConnectivity

/// Binds the real `WCSession` to the `MatchSyncSessing` seam. The `sendMessage`
/// and `isReachable` requirements are satisfied by WCSession's own members; the
/// rest forward to WCSession, discarding the transfer-handle return values the
/// transport does not use.
extension WCSession: MatchSyncSessing {
    public var isActivated: Bool { activationState == .activated }

    public func queueUserInfo(_ userInfo: [String: Any]) {
        _ = transferUserInfo(userInfo)
    }

    public func transferFile(at url: URL, metadata: [String: Any]?) {
        _ = transferFile(url, metadata: metadata)
    }

    public func cancelTransfers(withIDs transferIDs: Set<UUID>) {
        guard !transferIDs.isEmpty else { return }
        for transfer in outstandingUserInfoTransfers {
            if let id = SyncIncomingPayload.transferID(transfer.userInfo), transferIDs.contains(id) {
                transfer.cancel()
            }
        }
        for transfer in outstandingFileTransfers {
            if let metadata = transfer.file.metadata,
               let id = SyncIncomingPayload.transferID(metadata),
               transferIDs.contains(id) {
                transfer.cancel()
            }
        }
    }
}

public extension MatchSyncTransport {
    /// Convenience initialiser binding the transport to the live `WCSession`.
    convenience init(session: WCSession = .default,
                     logger: Logger = Logger(subsystem: "com.deucemate.sync", category: "Transport")) {
        self.init(session: session as MatchSyncSessing, logger: logger)
    }
}
#endif
