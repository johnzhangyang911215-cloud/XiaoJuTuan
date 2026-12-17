import Foundation

/// One pet and one UI language per process. All user interface updates run on the main thread.
enum PetLanguage: String {
    case zh, en

    static let system: PetLanguage = Locale.preferredLanguages.first?.hasPrefix("zh") == true ? .zh : .en
    static var current: PetLanguage = system
}

func localized(_ chinese: String, _ english: String) -> String {
    PetLanguage.current == .zh ? chinese : english
}
