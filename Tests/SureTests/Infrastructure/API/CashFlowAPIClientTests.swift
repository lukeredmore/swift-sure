import Foundation
import Testing
@testable import Sure

@Suite("Cash flow contract")
@MainActor
struct CashFlowAPIClientTests {
  @Test("Reads the bounded documented endpoint and preserves FX precision")
  func mapping() async throws {
    let stub = HTTPDataTransportStub([try .http(fixture: "cash-flow-success")])
    let expected = try summaryFixture()
    let actual = try await client(stub).fetchSummary(for: expected.month)
    #expect(actual == expected)
    #expect(actual.savingsRate == Decimal(string: "0.967655"))
    #expect(actual.comparison.previous.count == 31)
    #expect(actual.comparison.previousTotal == 10)
    let request = try #require(await stub.requests().first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.path == "/api/v1/cash_flow")
    #expect(request.url?.query == "month=2024-02-01&include=sankey&period_mode=budget")
    #expect(actual.sankey?.nodes.count == 4)
  }

  @Test("Zero income keeps savings rate unavailable")
  func empty() async throws {
    let stub = HTTPDataTransportStub([try .http(fixture: "cash-flow-empty")])
    let result = try await client(stub).fetchSummary(for: summaryFixture().month)
    #expect(result.savingsRate == nil)
    #expect(result.comparison.isEmpty)
  }

  @Test("Rejects an incomplete daily series")
  func malformed() async throws {
    let stub = HTTPDataTransportStub([try .http(fixture: "cash-flow-malformed")])
    await #expect(throws: SureAPIError.decoding) { _ = try await client(stub).fetchSummary(for: summaryFixture().month) }
  }

  @Test("Rejects a response for a different month")
  func mismatchedMonth() async throws {
    let stub = HTTPDataTransportStub([try .http(fixture: "cash-flow-success")])
    await #expect(throws: SureAPIError.decoding) {
      _ = try await client(stub).fetchSummary(for: summaryFixture().month.shifted(by: -1))
    }
  }

  @Test("Decodes and round-trips custom budget-period cash flow")
  func customBudgetPeriodRoundTrip() async throws {
    let curStart = try LocalDate(year: 2026, month: 11, day: 30)
    let prevStart = try LocalDate(year: 2026, month: 10, day: 30)
    let current = try (0..<29).map { offset -> [String: String] in
      ["date": try curStart.addingDays(offset).iso8601String, "amount": "\(offset + 1).0"]
    }
    let previous = try (0..<31).map { offset -> [String: String] in
      ["date": try prevStart.addingDays(offset).iso8601String, "amount": "\(offset + 2).0"]
    }
    let payload: [String: Any] = [
      "month": "2026-12-01",
      "as_of": "2026-12-28",
      "time_zone": "America/New_York",
      "currency": "USD",
      "period": ["start_date": "2026-11-30", "end_date": "2026-12-28"],
      "income": "100.0",
      "spending": "29.0",
      "net_savings": "71.0",
      "savings_rate": "71.0",
      "spending_comparison": [
        "previous_period": ["start_date": "2026-10-30", "end_date": "2026-11-29"],
        "current_total": "29.0",
        "comparison_total": "30.0",
        "comparison_end_date": "2026-11-27",
        "delta": "-1.0",
        "current": current,
        "previous": previous
      ]
    ]
    let data = try JSONSerialization.data(withJSONObject: payload)
    let decoded = try JSONDecoder().decode(CashFlowDTO.self, from: data).record()
    #expect(decoded.comparison.isCustomPeriod)
    #expect(decoded.comparison.current.first?.date == curStart)
    #expect(decoded.comparison.previous.first?.date == prevStart)
    let roundTripped = try JSONDecoder().decode(CashFlowDTO.self, from: JSONEncoder().encode(CashFlowDTO(decoded))).record()
    #expect(roundTripped == decoded)
  }

  @Test("Preserves authentication, scope, and validation errors", arguments: [401, 403, 422])
  func documentedErrors(status: Int) async throws {
    let stub = HTTPDataTransportStub([try .http(fixture: "error-validation", status: status)])
    let expected: SureAPIError = status == 401 ? .unauthorized : status == 403 ? .forbidden : .validation
    await #expect(throws: expected) { _ = try await client(stub).fetchSummary(for: summaryFixture().month) }
  }

  private func client(_ stub: HTTPDataTransportStub) -> CashFlowAPIClient {
    CashFlowAPIClient(transport: SureAPITransport(baseURL: URL(string: "https://sure.example")!,
      dataTransport: stub, authorizer: UnauthenticatedRequestAuthorizer()))
  }
}
