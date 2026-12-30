pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Мова інтерфейсу. У коді тексти українські; Tr.t("…") повертає переклад із wallpapers_QS/i18n/<мова>.json.
// Вибір — Win+I → «Мова» (ui.lang: auto | uk | en | ru; auto — як у системі). Міняється наживо.
Singleton {
    id: tr
    FileView { id: us; path: Quickshell.env("NSHELL_USER") || Quickshell.env("HOME") + "/.config/hypr/user-settings.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload() }
    readonly property string pick: { try { return JSON.parse(us.text())["ui.lang"] || "auto" } catch (e) { return "auto" } }
    readonly property string system: { const l = Qt.locale().name.slice(0, 2); return l === "uk" || l === "ru" ? l : "en" }
    readonly property string lang: pick === "uk" || pick === "en" || pick === "ru" ? pick : system
    readonly property string english: ({ uk: "Ukrainian", en: "English", ru: "Russian" })[lang]
    readonly property var locale: Qt.locale(({ uk: "uk_UA", en: "en_GB", ru: "ru_RU" })[lang])

    FileView { id: df; path: tr.lang === "uk" ? "" : Quickshell.env("HOME") + "/.config/wallpapers_QS/i18n/" + tr.lang + ".json"; blockLoading: true; printErrors: false }
    readonly property var dict: { if (lang === "uk") return null; try { return JSON.parse(df.text()) } catch (e) { return null } }
    function t(s) { const d = dict; return d ? d[s] ?? s : s }
}
