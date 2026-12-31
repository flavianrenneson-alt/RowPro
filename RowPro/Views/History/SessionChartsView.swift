import SwiftUI
import Charts

struct SessionChartsView: View {
    let session: WorkoutSession

    var body: some View {
        VStack(spacing: 16) {
            if !session.speedSamples.isEmpty {
                chartCard(title: "Vitesse", unit: "km/h") {
                    Chart(session.speedSamples) { sample in
                        LineMark(
                            x: .value("Temps", sample.elapsed),
                            y: .value("Vitesse", sample.value)
                        )
                        .foregroundStyle(Color.blue.gradient)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartXAxis {
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel {
                                if let seconds = value.as(Double.self) {
                                    Text(FormatUtils.shortDuration(seconds))
                                }
                            }
                            AxisGridLine()
                        }
                    }
                }
            }

            if !session.heartRateSamples.isEmpty {
                chartCard(title: "Fréquence cardiaque", unit: "bpm") {
                    Chart(session.heartRateSamples) { sample in
                        AreaMark(
                            x: .value("Temps", sample.elapsed),
                            y: .value("FC", sample.value)
                        )
                        .foregroundStyle(Color.red.opacity(0.2).gradient)

                        LineMark(
                            x: .value("Temps", sample.elapsed),
                            y: .value("FC", sample.value)
                        )
                        .foregroundStyle(Color.red.gradient)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartXAxis {
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel {
                                if let seconds = value.as(Double.self) {
                                    Text(FormatUtils.shortDuration(seconds))
                                }
                            }
                            AxisGridLine()
                        }
                    }
                }
            }

            if !session.strokeRateSamples.isEmpty {
                chartCard(title: "Cadence", unit: "c/min") {
                    Chart(session.strokeRateSamples) { sample in
                        LineMark(
                            x: .value("Temps", sample.elapsed),
                            y: .value("Cadence", sample.value)
                        )
                        .foregroundStyle(Color.green.gradient)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartXAxis {
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel {
                                if let seconds = value.as(Double.self) {
                                    Text(FormatUtils.shortDuration(seconds))
                                }
                            }
                            AxisGridLine()
                        }
                    }
                }
            }

            if !session.paceSamples.isEmpty {
                chartCard(title: "Allure /500m", unit: "min:sec") {
                    Chart(session.paceSamples) { sample in
                        LineMark(
                            x: .value("Temps", sample.elapsed),
                            y: .value("Allure", sample.value)
                        )
                        .foregroundStyle(Color.purple.gradient)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .chartYAxis {
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel {
                                if let seconds = value.as(Double.self) {
                                    Text(FormatUtils.paceString(seconds))
                                }
                            }
                            AxisGridLine()
                        }
                    }
                    .chartXAxis {
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel {
                                if let seconds = value.as(Double.self) {
                                    Text(FormatUtils.shortDuration(seconds))
                                }
                            }
                            AxisGridLine()
                        }
                    }
                }
            }

            if !session.altitudeSamples.isEmpty {
                chartCard(title: "Altitude", unit: "m") {
                    Chart(session.altitudeSamples) { sample in
                        AreaMark(
                            x: .value("Temps", sample.elapsed),
                            yStart: .value("Base", session.altitudeSamples.map(\.value).min() ?? 0),
                            yEnd: .value("Altitude", sample.value)
                        )
                        .foregroundStyle(Color.brown.opacity(0.3).gradient)

                        LineMark(
                            x: .value("Temps", sample.elapsed),
                            y: .value("Altitude", sample.value)
                        )
                        .foregroundStyle(Color.brown.gradient)
                        .interpolationMethod(.catmullRom)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .chartXAxis {
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel {
                                if let seconds = value.as(Double.self) {
                                    Text(FormatUtils.shortDuration(seconds))
                                }
                            }
                            AxisGridLine()
                        }
                    }
                }
            }
        }
    }

    private func chartCard<Content: View>(title: String, unit: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.headline)
                Spacer()
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            content()
                .frame(height: 180)
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
