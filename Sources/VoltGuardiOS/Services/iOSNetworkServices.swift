import Foundation
import VoltGuardDomain

public final class NoRedirectSessionDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    public override init() {
        super.init()
    }

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

public struct SupportTicketSubmissionResult: Sendable {
    public let ticketId: String?
    public let statusCode: Int
    public let errorMessage: String?

    public var isSuccess: Bool { ticketId != nil }
}

extension VoltGuardiOSStore {
    public nonisolated static func makeEphemeralNoRedirectSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.urlCache = nil
        return URLSession(configuration: config, delegate: NoRedirectSessionDelegate(), delegateQueue: nil)
    }

    nonisolated static func fetchLatestGitHubRelease() async -> iOSUpdateCheckResult {
        guard let url = URL(string: iOSReleaseInfo.feedURL) else {
            return iOSUpdateCheckResult(
                currentVersion: iOSReleaseInfo.currentVersion,
                latestVersion: iOSReleaseInfo.currentVersion,
                isUpdateAvailable: false
            )
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("VoltGuard-iOS/\(iOSReleaseInfo.currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let session = makeEphemeralNoRedirectSession()
            defer { session.finishTasksAndInvalidate() }
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let version = json["version"] as? String else {
                return iOSUpdateCheckResult(
                    currentVersion: iOSReleaseInfo.currentVersion,
                    latestVersion: iOSReleaseInfo.currentVersion,
                    isUpdateAvailable: false
                )
            }
            let latest = version.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
            let build = (json["build"] as? String) ?? iOSReleaseInfo.buildNumber
            let publishedAt = (json["publishedAt"] as? String) ?? iOSReleaseInfo.latestPublishedDate
            return iOSUpdateCheckResult(
                currentVersion: iOSReleaseInfo.currentVersion,
                latestVersion: latest,
                latestBuild: build,
                publishedAt: publishedAt,
                isUpdateAvailable: iOSReleaseInfo.isNewerVersion(latest, than: iOSReleaseInfo.currentVersion),
                updatePageURL: iOSReleaseInfo.websiteURL,
                latestChangesEN: (json["changesEN"] as? [String]) ?? iOSReleaseInfo.latestChangesEN,
                latestFixesEN: (json["fixesEN"] as? [String]) ?? iOSReleaseInfo.latestFixesEN,
                latestChangesID: (json["changesID"] as? [String]) ?? iOSReleaseInfo.latestChangesID,
                latestFixesID: (json["fixesID"] as? [String]) ?? iOSReleaseInfo.latestFixesID
            )
        } catch {
            return iOSUpdateCheckResult(
                currentVersion: iOSReleaseInfo.currentVersion,
                latestVersion: iOSReleaseInfo.currentVersion,
                isUpdateAvailable: false
            )
        }
    }

    public func submitSupportTicket(
        category: String,
        title: String,
        contactEmail: String,
        description: String,
        includeDiagnostics: Bool,
        attachments: [(name: String, mime: String, data: Data)]
    ) async -> SupportTicketSubmissionResult {
        guard let url = URL(string: "https://voltguard-mocha.vercel.app/api/support") else {
            return SupportTicketSubmissionResult(ticketId: nil, statusCode: 0, errorMessage: "Invalid support URL")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let profile = effectiveCompatibility.hardwareProfile
        let diag = includeDiagnostics
            ? "iOS \(profile.iOSVersionString) | \(profile.modelIdentifier) | Battery \(telemetry.percentageLabel) | Thermal \(telemetry.thermalLevel.rawValue)"
            : ""
        let atts: [[String: String]] = attachments.map {
            ["name": $0.name, "mimeType": $0.mime, "dataBase64": $0.data.base64EncodedString()]
        }
        let body: [String: Any] = [
            "platform": "iOS",
            "category": category,
            "appVersion": "v\(iOSReleaseInfo.currentVersion) (\(iOSReleaseInfo.buildNumber))",
            "deviceModel": profile.modelIdentifier,
            "contactEmail": contactEmail,
            "title": title,
            "description": description,
            "diagnostics": diag,
            "attachments": atts
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let session = Self.makeEphemeralNoRedirectSession()
            defer { session.finishTasksAndInvalidate() }
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if (200..<300).contains(code),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tid = obj["ticketId"] as? String {
                return SupportTicketSubmissionResult(ticketId: tid, statusCode: code, errorMessage: nil)
            }
            return SupportTicketSubmissionResult(ticketId: nil, statusCode: code, errorMessage: nil)
        } catch {
            return SupportTicketSubmissionResult(ticketId: nil, statusCode: 0, errorMessage: error.localizedDescription)
        }
    }
}
