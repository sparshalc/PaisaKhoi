import Charts
import ExpenseCore
import SwiftUI

struct DashboardView: View {
    let model: AppModel
    @AppStorage("dashboardPeriod") private var period = SpendingPeriod.week

    var body: some View {
        let report = SpendingReport(expenses: model.store.expenses, today: model.today)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(SpendingPeriod.allCases) { tile($0, total: report.total($0)) }
                    }
                    Text(comparison(report))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                HistoryChart(
                    model: model,
                    period: period,
                    buckets: report.history(period, count: period == .day ? 7 : 6)
                )
                breakdown(report)
            }
            .padding(16)
        }
    }

    private func tile(_ tilePeriod: SpendingPeriod, total: Decimal) -> some View {
        let isSelected = tilePeriod == period
        return Button { period = tilePeriod } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(tilePeriod.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                // With a long currency prefix, drop that before dropping digits.
                // The first always fits while amounts are hidden.
                ViewThatFits(in: .horizontal) {
                    Text(model.money(total))
                    if !model.amountsHidden {
                        Text(Money.formatPlain(total, model.currencyCode))
                        Text(Money.formatPlain(total, model.currencyCode, wholeOnly: true))
                        Text(Money.formatCompact(total.doubleValue))
                    }
                }
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .background(
                isSelected ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(.quaternary.opacity(0.6)),
                in: .rect(cornerRadius: 10)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(tilePeriod.title), \(model.money(total))")
        .help(model.money(total))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func comparison(_ report: SpendingReport) -> String {
        let current = report.total(period)
        let previous = report.previousTotalToDate(period)
        let difference = current - previous
        if current == 0, previous == 0 { return "Nothing spent \(period.title.lowercased()) so far" }
        if difference == 0 { return "Same as \(period.previousPoint)" }
        let amount = model.money(abs(difference))
        return "\(amount) \(difference > 0 ? "more" : "less") than \(period.previousPoint)"
    }

    @ViewBuilder private func breakdown(_ report: SpendingReport) -> some View {
        let totals = report.breakdown(period)
        if let largest = totals.first?.total {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(period.title) by category").font(.subheadline.weight(.medium))
                ForEach(totals) { item in
                    let category = model.store.category(item.categoryID)
                    HStack(spacing: 10) {
                        CategoryIcon(category: category)
                        VStack(spacing: 4) {
                            HStack {
                                Text(category.name).lineLimit(1)
                                Spacer()
                                Text(model.money(item.total)).monospacedDigit()
                            }
                            .font(.callout)
                            GeometryReader { proxy in
                                UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3)
                                    .fill(category.tint)
                                    .frame(width: max(2, proxy.size.width * (item.total / largest).doubleValue))
                            }
                            .frame(height: 6)
                            .accessibilityHidden(true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Spending over the last few periods, with the current one emphasized.
private struct HistoryChart: View {
    let model: AppModel
    let period: SpendingPeriod
    let buckets: [SpendingReport.Bucket]
    @State private var hoveredID: Int?

    var body: some View {
        let hovered = buckets.first { $0.id == hoveredID }
        let peak = buckets.map(\.total.doubleValue).max() ?? 0
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(hovered.map { period.describe($0.days) } ?? period.chartTitle)
                    .font(.subheadline.weight(.medium))
                Spacer()
                if let hovered {
                    Text(model.money(hovered.total))
                        .font(.subheadline)
                        .monospacedDigit()
                }
            }
            Chart(buckets) { bucket in
                BarMark(
                    x: .value("Period", String(bucket.id)),
                    y: .value("Spent", bucket.total.doubleValue),
                    width: .fixed(22)
                )
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                .foregroundStyle(
                    bucket.id == (hoveredID ?? buckets.last?.id) ? Color.accentColor : CategoryPalette.mutedBar
                )
                .accessibilityLabel(period.describe(bucket.days))
                .accessibilityValue(model.money(bucket.total))
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let id = value.as(String.self), let bucket = buckets.first(where: { String($0.id) == id }) {
                            Text(period.axisLabel(bucket.days))
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if !model.amountsHidden, let amount = value.as(Double.self) {
                            Text(Money.formatCompact(amount))
                        }
                    }
                }
            }
            // With nothing spent there is no range to infer, so give the axis one.
            .chartYScale(domain: 0...(peak > 0 ? peak * 1.05 : 10))
            .chartOverlay { chart in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(.rect)
                        .onContinuousHover { phase in
                            guard case .active(let location) = phase, let plot = chart.plotFrame else {
                                hoveredID = nil
                                return
                            }
                            let id = chart.value(atX: location.x - geometry[plot].minX, as: String.self)
                            hoveredID = id.flatMap(Int.init)
                        }
                }
            }
            .frame(height: 120)
        }
    }
}

private extension SpendingPeriod {
    var title: String {
        switch self {
        case .day: "Today"
        case .week: "This week"
        case .month: "This month"
        }
    }

    var chartTitle: String {
        switch self {
        case .day: "Last 7 days"
        case .week: "Last 6 weeks"
        case .month: "Last 6 months"
        }
    }

    var previousPoint: String {
        switch self {
        case .day: "yesterday"
        case .week: "at this point last week"
        case .month: "at this point last month"
        }
    }

    func axisLabel(_ days: ClosedRange<Day>) -> String {
        let start = days.lowerBound.date()
        return switch self {
        case .day: start.formatted(.dateTime.weekday(.abbreviated))
        case .week: start.formatted(.dateTime.month(.abbreviated).day())
        case .month: start.formatted(.dateTime.month(.abbreviated))
        }
    }

    func describe(_ days: ClosedRange<Day>) -> String {
        let start = days.lowerBound.date()
        return switch self {
        case .day: start.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        case .week: (start..<days.upperBound.date()).formatted(.interval.month(.abbreviated).day())
        case .month: start.formatted(.dateTime.month(.wide).year())
        }
    }
}

private extension Decimal {
    var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }
}
