import CitizenRecordFeature

extension AppDependencies {
    /// A local directory for the Judicial demo. Only Mara has a portrait on file.
    var citizens: [CitizenRecord] {
        let entries: [(String, String, String, Int)] = [
            ("Juno", "Hart", "Comms operator", 18),
            ("Theo", "Vega", "Pump technician", 131),
            ("Ari", "Chen", "Records clerk", 32),
            ("Lena", "Dunn", "Hydroponics lead", 78),
            ("Nico", "Reed", "Porter", 61),
            ("Eden", "Stone", "Lab technician", 24),
            ("Imani", "Hale", "Generator operator", 144),
            ("Dara", "Miles", "Maintenance lead", 93),
            ("Anton", "Bell", "Mechanical fitter", 139),
            ("Kai", "Young", "Water analyst", 125),
            ("Isa", "Quinn", "Power dispatcher", 96),
            ("Cora", "Allen", "Intake operator", 105),
            ("Oren", "Wu", "Porter", 47),
            ("Rae", "Blair", "Nurse", 34),
            ("Alex", "Freeman", "Archive assistant", 12),
            ("Min", "Fischer", "Fabricator", 83),
            ("Zoya", "Lane", "Mechanical engineer", 141)
        ]
        return [record] + entries.enumerated().map { index, item in
            let (first, last, job, level) = item
            return CitizenRecord(givenName: first, familyName: last, number: "42-0\(62 + index)",
                                 occupation: job, level: level, log: [
                                    .init("16 AUG", "Shift closed on level \(level)"),
                                    .init("11 AUG", "Work order \(731 + index) signed"),
                                    .init("05 AUG", "Quarterly health check"),
                                    .init("28 JUL", "Safety briefing completed"),
                                    .init("09 JUL", "Supply request approved"),
                                    .init("20 JUN", "Badge renewed"),
                                    .init("08 MAY", "Transferred to level \(level)"),
                                    .init("02 MAR", "Induction completed")
                                 ])
        }
    }
}
