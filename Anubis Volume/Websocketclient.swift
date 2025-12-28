import Foundation

class WebSocketClient {
    private var webSocketTask: URLSessionWebSocketTask?
    private let url = URL(string: "ws://192.168.0.1/cometd/handshake")!
    private var isConnected = false
    private var clientId: String?
    
    var onConnectionChange: ((Bool) -> Void)?
    
    func connect() {
        let session = URLSession(configuration: .default)
        webSocketTask = session.webSocketTask(with: url)
        webSocketTask?.resume()
        
        // Start receiving messages
        receiveMessage()
        
        print("WebSocket connecting to \(url)")
    }
    
    func disconnect() {
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        isConnected = false
        clientId = nil
        onConnectionChange?(false)
    }
    
    func sendValue(_ value: Int) {
        guard let clientId = clientId else {
            print("No clientId yet, skipping send")
            return
        }
        
        // Create the volume message matching your node.js format
        let messageData: [String: Any] = [
            "channel": "/service/ravenna/settings",
            "data": [
                "path": "$._oem_ui_process_engine.monitoring.speaker_set",
                "value": [
                    "volume": value
                ]
            ],
            "id": "10998",
            "clientId": clientId
        ]
        
        // Wrap in an array like your Node.js code
        let messageArray: [[String: Any]] = [messageData]
        
        guard let jsonData = try? JSONSerialization.data(withJSONObject: messageArray),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            print("Failed to create JSON message")
            return
        }
        
        print("Sending: \(jsonString)")
        
        let wsMessage = URLSessionWebSocketTask.Message.string(jsonString)
        
        webSocketTask?.send(wsMessage) { error in
            if let error = error {
                print("WebSocket send error: \(error)")
                self.isConnected = false
                self.clientId = nil
                self.onConnectionChange?(false)
                
                // Try to reconnect after a delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    self.connect()
                }
            }
        }
    }
    
    private func receiveMessage() {
        webSocketTask?.receive { [weak self] result in
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    print("Received: \(text)")
                    self?.handleMessage(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        print("Received data as text: \(text)")
                        self?.handleMessage(text)
                    } else {
                        print("Received binary data: \(data)")
                    }
                @unknown default:
                    break
                }
                
                // Continue listening
                self?.receiveMessage()
                
            case .failure(let error):
                print("WebSocket receive error: \(error)")
                self?.isConnected = false
                self?.clientId = nil
                self?.onConnectionChange?(false)
                
                // Try to reconnect after a delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    self?.connect()
                }
            }
        }
    }
    
    private func handleMessage(_ text: String) {
        // Try to parse as JSON
        guard let jsonData = text.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: jsonData) else {
            print("Failed to parse message as JSON")
            return
        }
        
        // Handle both array and object responses
        var messages: [[String: Any]] = []
        
        if let jsonArray = jsonObject as? [[String: Any]] {
            // Server sent an array of messages
            messages = jsonArray
        } else if let jsonDict = jsonObject as? [String: Any] {
            // Server sent a single message object
            messages = [jsonDict]
        } else {
            print("Unexpected JSON format")
            return
        }
        
        // Process each message
        for json in messages {
            // Extract clientId from the message
            if let clientId = json["clientId"] as? String {
                self.clientId = clientId
                self.isConnected = true
                self.onConnectionChange?(true)
                print("Received clientId: \(clientId)")
            }
            
            // Handle channel information
            if let channel = json["channel"] as? String {
                print("Channel: \(channel)")
            }
            
            // Handle other message types if needed
            if let dline = json["dline"] as? String {
                print("Received dline message: \(dline)")
            }
        }
    }
}
