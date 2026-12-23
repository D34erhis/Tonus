import Foundation

/// Übersetzbarer Text. Deutsch ist Ausgangssprache und Schlüssel zugleich; weitere Sprachen
/// kommen als `<sprache>.lproj/Localizable.strings` in die Ressourcen des Pakets.
@inline(__always)
func L(_ german: String) -> String {
    Bundle.module.localizedString(forKey: german, value: german, table: nil)
}
