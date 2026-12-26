import CitizenRecordFeature
import MessagePreviewFeature

struct AppDependencies {
    let message: PreviewMessage
    let record: CitizenRecord

    static func bootstrap() -> AppDependencies {
        AppDependencies(
            message: PreviewMessage(
                sender: "Operations",
                subject: "Lift 04 is back online",
                time: "09:41"
            ),
            record: CitizenRecord(
                givenName: "Mara", familyName: "Ellis", number: "42-061",
                occupation: "Mechanical engineer", level: 142,
                log: [
                    .init("18 AUG", "Lift 04 returned to service"),
                    .init("17 AUG", "Brake assembly inspected"),
                    .init("15 AUG", "West shaft access approved"),
                    .init("12 AUG", "Night shift rotation started"),
                    .init("09 AUG", "Replaced intake bearings"),
                    .init("07 AUG", "Pump 02 pressure test passed"),
                    .init("04 AUG", "Turbine readings verified"),
                    .init("01 AUG", "Filter bank 03 cleaned"),
                    .init("28 JUL", "Reported a coolant leak"),
                    .init("26 JUL", "South gate seal replaced"),
                    .init("21 JUL", "Generator belts aligned"),
                    .init("19 JUL", "Lift inspection completed"),
                    .init("16 JUL", "Auxiliary power restored"),
                    .init("14 JUL", "Apprentice review filed"),
                    .init("11 JUL", "Cleared for confined spaces"),
                    .init("06 JUL", "Air ducts checked on 140"),
                    .init("02 JUL", "Monthly tool audit signed"),
                    .init("28 JUN", "Main valve recalibrated"),
                    .init("19 JUN", "First aid training renewed"),
                    .init("12 JUN", "Assigned to level 142")
                ]
            )
        )
    }
}
