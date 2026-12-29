import Foundation

/// Deep links into the app from `sureapp://` URLs outside OAuth callbacks.
enum AppDeepLink: Equatable, Sendable {
  case insights(id: UUID?)

  static func parse(_ url: URL) -> Self? {
    guard url.scheme?.lowercased() == "sureapp",
          url.host?.lowercased() == "insights" else {
      return nil
    }
    let segments = url.pathComponents.filter { $0 != "/" }
    switch segments.count {
    case 0:
      return .insights(id: nil)
    case 1:
      return UUID(uuidString: segments[0]).map { .insights(id: $0) }
    default:
      return nil
    }
  }
}

struct AppDeepLinkRequest: Equatable, Sendable {
  var id: UUID
  var link: AppDeepLink

  init(id: UUID = UUID(), link: AppDeepLink) {
    self.id = id
    self.link = link
  }
}
