import SwiftUI

/// Gently bobbing weather symbol.
struct BobbingIcon: View {
    let symbol: String
    var size: CGFloat = 40
    @State private var up = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size))
            .foregroundStyle(Theme.accent)
            .offset(y: up ? -3 : 3)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                    up = true
                }
            }
    }
}

struct WeatherForecastView: View {
    let report: WeatherReport?
    @Environment(\.dismiss) private var dismiss
    @State private var appeared = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let report {
                    VStack(spacing: 20) {
                        currentCard(report.current)
                        VStack(spacing: 0) {
                            ForEach(Array(report.days.enumerated()), id: \.offset) { index, day in
                                dayRow(day)
                                    .opacity(appeared ? 1 : 0)
                                    .offset(y: appeared ? 0 : 12)
                                    .animation(
                                        .spring(response: 0.35, dampingFraction: 0.85)
                                            .delay(Double(index) * 0.04),
                                        value: appeared)
                                if index < report.days.count - 1 {
                                    Divider()
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .glassCard(radius: 24)
                    }
                    .padding()
                } else {
                    ProgressView()
                        .padding(.top, 80)
                }
            }
            .navigationTitle("Forecast")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { appeared = true }
        }
    }

    private func currentCard(_ current: WeatherInfo) -> some View {
        VStack(spacing: 8) {
            BobbingIcon(symbol: current.symbol, size: 64)
            Text("\(Int(current.temperature.rounded()))°")
                .font(.system(size: 64, weight: .light))
            Text("Right now")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .glassCard(radius: 24)
    }

    private func dayRow(_ day: DailyForecast) -> some View {
        HStack {
            Text(day.date.formatted(.dateTime.weekday(.wide)))
                .frame(width: 110, alignment: .leading)
            BobbingIcon(symbol: day.symbol, size: 22)
            Spacer()
            Text("\(Int(day.minTemp.rounded()))°")
                .foregroundStyle(.secondary)
                .frame(width: 44, alignment: .trailing)
            Text("\(Int(day.maxTemp.rounded()))°")
                .bold()
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.vertical, 12)
    }
}
