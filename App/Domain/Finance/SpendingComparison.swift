import Foundation

/// Validated, unfurled cumulative series from the explicitly selected spending source.
/// Both the Sure response mapper and the onboarding Wallet preview enforce this shape.
struct SpendingComparison: Equatable, Sendable {
  let month: SpendingMonth
  let asOf: LocalDate
  let currency: CurrencyCode
  let current: [Point]
  let previous: [Point]

  init(
    month: SpendingMonth,
    asOf: LocalDate,
    currency: CurrencyCode,
    current: [Point],
    previous: [Point]
  ) throws {
    guard month.start <= asOf else { throw ValidationError.invalidPeriod }
    let isCalendar = current.first?.date == month.start && previous.first?.date == month.shifted(by: -1).start
    if isCalendar {
      let currentDays = month == SpendingMonth(containing: asOf) ? asOf.day : month.dayCount
      try Self.validate(current, month: month, days: currentDays)
      try Self.validate(previous, month: month.shifted(by: -1), days: month.shifted(by: -1).dayCount)
    } else {
      guard let curFirst = current.first?.date, let curLast = current.last?.date,
            let prevFirst = previous.first?.date, let prevLast = previous.last?.date,
            (1...35).contains(current.count), (1...35).contains(previous.count),
            curFirst <= asOf, curLast <= asOf, prevLast < curFirst else {
        throw ValidationError.invalidPeriod
      }
      try Self.validateContiguous(current, startingAt: curFirst)
      try Self.validateContiguous(previous, startingAt: prevFirst)
    }
    self.month = month
    self.asOf = asOf
    self.currency = currency
    self.current = current
    self.previous = previous
  }

  var isCustomPeriod: Bool { current.first!.date != month.start }
  var plotDayCount: Int {
    guard isCustomPeriod else { return month.dayCount }
    return month == SpendingMonth(containing: asOf) ? max(current.count, previous.count) : current.count
  }
  func plotDate(day: Int) -> LocalDate? {
    try? current.first!.date.addingDays(day - 1)
  }

  var currentTotal: Decimal { current.last!.amount }
  var comparisonDay: Int {
    month == SpendingMonth(containing: asOf) ? min(current.count, previous.count) : previous.count
  }
  var previousTotal: Decimal { previous[comparisonDay - 1].amount }
  var delta: Decimal { currentTotal - previousTotal }
  var isEmpty: Bool { currentTotal == 0 && previous.last!.amount == 0 }

  /// Preserve the full previous total and actual date when its period is longer.
  /// Header comparison always uses the unfurled series above.
  var previousPlot: [Point] {
    let limit = plotDayCount
    guard previous.count > limit else { return previous }
    var result = Array(previous.prefix(limit))
    result[result.count - 1] = previous.last!
    return result
  }

  struct Point: Equatable, Sendable {
    var date: LocalDate
    var amount: Decimal
  }

  enum ValidationError: Error {
    case invalidPeriod
    case incompleteSeries
    case invalidAmount
  }

  private static func validate(_ points: [Point], month: SpendingMonth, days: Int) throws {
    guard points.count == days else { throw ValidationError.incompleteSeries }
    var last = Decimal.zero
    for (index, point) in points.enumerated() {
      guard point.date == (try month.date(day: index + 1)) else {
        throw ValidationError.incompleteSeries
      }
      guard !point.amount.isNaN, point.amount >= last else { throw ValidationError.invalidAmount }
      last = point.amount
    }
  }

  private static func validateContiguous(_ points: [Point], startingAt start: LocalDate) throws {
    var last = Decimal.zero
    for (index, point) in points.enumerated() {
      guard let expected = try? start.addingDays(index), point.date == expected else {
        throw ValidationError.incompleteSeries
      }
      guard !point.amount.isNaN, point.amount >= last else { throw ValidationError.invalidAmount }
      last = point.amount
    }
  }
}
