import Foundation
import Testing
@testable import Sure

@Suite("App deep link routing")
struct AppDeepLinkTests {
  @Test("Parses sureapp://insights without an insight identifier")
  func parsesInsightsRoot() {
    #expect(AppDeepLink.parse(URL(string: "sureapp://insights")!) == .insights(id: nil))
    #expect(AppDeepLink.parse(URL(string: "sureapp://insights/")!) == .insights(id: nil))
  }

  @Test("Parses sureapp://insights/<uuid> regardless of UUID casing")
  func parsesInsightsWithUUID() throws {
    let lowercase = "123e4567-e89b-12d3-a456-426614174000"
    let expected = try #require(UUID(uuidString: lowercase))

    #expect(AppDeepLink.parse(URL(string: "sureapp://insights/\(lowercase)")!) == .insights(id: expected))
    #expect(AppDeepLink.parse(URL(string: "sureapp://insights/\(expected.uuidString)/")!) == .insights(id: expected))
  }

  @Test("Rejects malformed or non-insights URLs")
  func rejectsInvalidURLs() {
    let rejected = [
      "sureapp://insights/not-a-uuid",
      "sureapp://insights/123e4567-e89b-12d3-a456-426614174000/extra",
      "sureapp://oauth/callback?code=abc",
      "https://sure.example/insights",
    ]
    for raw in rejected {
      #expect(AppDeepLink.parse(URL(string: raw)!) == nil)
    }
  }
}
