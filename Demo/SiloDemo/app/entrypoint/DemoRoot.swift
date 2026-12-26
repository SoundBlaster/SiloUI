import SwiftUI

struct DemoRoot: View {
    private enum Scenario { case record, mail, pilot, judicial }
    @State private var selection: Scenario = {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--judicial") { return .judicial }
        return arguments.contains("--pilot") ? .pilot : .record
    }()
    @State private var effects = SiloEffects()
    let dependencies: AppDependencies

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SiloMark().frame(width: 26, height: 26)
                Text("SiloUI")
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .tracking(-0.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Picker("Scenario", selection: $selection) {
                    Text("Record").tag(Scenario.record)
                    Text("Mail").tag(Scenario.mail)
                    Text("Pilot").tag(Scenario.pilot)
                    Text("Judicial").tag(Scenario.judicial)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 312)
                .accessibilityIdentifier("scenario")
            }
            .frame(maxWidth: 1000)
            .padding(.horizontal, 19)
            .padding(.vertical, 8)

            TabView(selection: $selection) {
                RecordPage(record: dependencies.record)
                    .background(LabStyle.base.ignoresSafeArea())
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Scenario.record)
                ComparisonPage(message: dependencies.message)
                    .background(LabStyle.base.ignoresSafeArea())
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Scenario.mail)
                MetalPilotPage(effects: $effects)
                    .background(LabStyle.base.ignoresSafeArea())
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Scenario.pilot)
                JudicialPage(citizens: dependencies.citizens)
                    .background(LabStyle.base.ignoresSafeArea())
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Scenario.judicial)
            }
        }
        .background(LabStyle.base.ignoresSafeArea())
        .environment(\.siloEffects, effects)
        .tint(LabStyle.accent)
    }
}
