import Foundation
import Network

public struct NearbyPokePeer: Identifiable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let endpointDescription: String
    let endpoint: NWEndpoint

    public static func == (lhs: NearbyPokePeer, rhs: NearbyPokePeer) -> Bool {
        lhs.id == rhs.id && lhs.displayName == rhs.displayName
    }
}

/// Opt-in Apple Bonjour (`_meowsprite._tcp`) local Wi-Fi Poke transport.
/// Remains completely inactive until user enables Local Wi-Fi Poke in Settings, and cleans up all sockets on `stop()`.
@MainActor
public final class LocalPokeTransport: ObservableObject {
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var discoveredPeers: [NearbyPokePeer] = []
    @Published public private(set) var statusMessage: String = ""

    public var onReceivePoke: ((PokePayload) -> Void)?

    private var listener: NWListener?
    private var browser: NWBrowser?
    private var activeConnections: [NWConnection] = []
    private let queue = DispatchQueue(label: "com.heripurwanto.meowsprite.localpoke", qos: .utility)
    private let serviceType = "_meowsprite._tcp"
    private var localServiceName: String = ""

    public init() {}

    deinit {
        listener?.cancel()
        browser?.cancel()
        for conn in activeConnections {
            conn.cancel()
        }
    }

    public func start(serviceName: String) {
        stop()
        localServiceName = serviceName.isEmpty ? Host.current().localizedName ?? "MeowMac" : serviceName

        do {
            let params = NWParameters.tcp
            let newListener = try NWListener(using: params)
            newListener.service = NWListener.Service(name: localServiceName, type: serviceType)
            newListener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor [weak self] in
                    self?.handleIncoming(connection: connection)
                }
            }
            newListener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    switch state {
                    case .ready:
                        self?.isRunning = true
                        self?.statusMessage = "Listening on Wi-Fi"
                    case .failed(let err):
                        self?.isRunning = false
                        self?.statusMessage = err.localizedDescription
                    case .cancelled:
                        self?.isRunning = false
                    default:
                        break
                    }
                }
            }
            newListener.start(queue: queue)
            listener = newListener

            let descriptor = NWBrowser.Descriptor.bonjour(type: serviceType, domain: nil)
            let newBrowser = NWBrowser(for: descriptor, using: .tcp)
            newBrowser.browseResultsChangedHandler = { [weak self] results, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    var peers: [NearbyPokePeer] = []
                    for result in results {
                        if case .service(let name, _, _, _) = result.endpoint, name != self.localServiceName {
                            peers.append(NearbyPokePeer(
                                id: name,
                                displayName: name,
                                endpointDescription: result.endpoint.debugDescription,
                                endpoint: result.endpoint
                            ))
                        }
                    }
                    self.discoveredPeers = peers
                }
            }
            newBrowser.start(queue: queue)
            browser = newBrowser
        } catch {
            statusMessage = error.localizedDescription
            isRunning = false
        }
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        browser?.cancel()
        browser = nil
        for conn in activeConnections {
            conn.cancel()
        }
        activeConnections.removeAll()
        discoveredPeers.removeAll()
        isRunning = false
        statusMessage = ""
    }

    public func sendPoke(_ payload: PokePayload, to peer: NearbyPokePeer) {
        guard let code = try? MeowCodeCodec.encode(payload),
              let data = code.data(using: .utf8) else { return }
        let connection = NWConnection(to: peer.endpoint, using: .tcp)
        activeConnections.append(connection)
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                connection.send(content: data, completion: .contentProcessed { _ in
                    connection.cancel()
                    Task { @MainActor [weak self] in
                        self?.activeConnections.removeAll { $0 === connection }
                    }
                })
            case .failed, .cancelled:
                Task { @MainActor [weak self] in
                    self?.activeConnections.removeAll { $0 === connection }
                }
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    private func handleIncoming(connection: NWConnection) {
        activeConnections.append(connection)
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, _, _ in
            defer {
                connection.cancel()
                Task { @MainActor [weak self] in
                    self?.activeConnections.removeAll { $0 === connection }
                }
            }
            guard let data,
                  let text = String(data: data, encoding: .utf8),
                  let payload = try? MeowCodeCodec.decode(text) else {
                return
            }
            Task { @MainActor [weak self] in
                self?.onReceivePoke?(payload)
            }
        }
    }
}
