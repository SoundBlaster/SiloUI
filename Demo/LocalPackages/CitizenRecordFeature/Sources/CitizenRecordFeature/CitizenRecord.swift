public struct CitizenRecord: Sendable, Equatable {
    public let givenName: String
    public let familyName: String
    public let number: String
    public let occupation: String
    public let level: Int
    public let log: [Entry]

    public struct Entry: Sendable, Equatable {
        public let date: String
        public let note: String

        public init(_ date: String, _ note: String) {
            self.date = date
            self.note = note
        }
    }

    public init(givenName: String, familyName: String, number: String,
                occupation: String, level: Int, log: [Entry]) {
        self.givenName = givenName
        self.familyName = familyName
        self.number = number
        self.occupation = occupation
        self.level = level
        self.log = log
    }
}
