import Foundation

let appPath = "/tmp/slidepilot-dd/Build/Products/Release/SlidePilot.app"
var failures = 0

// 1. Verify the built app declares Chinese and has the resource bundle.
guard let info = NSDictionary(contentsOfFile: appPath + "/Contents/Info.plist"),
      let langs = info["CFBundleLocalizations"] as? [String] else {
    print("FAIL: cannot read CFBundleLocalizations from built app")
    exit(1)
}
if langs.contains("zh-Hans") {
    print("OK: built app declares zh-Hans in CFBundleLocalizations (\(langs.joined(separator: ", ")))")
} else {
    print("FAIL: built app does not declare zh-Hans")
    failures += 1
}
let zhDir = appPath + "/Contents/Resources/zh-Hans.lproj"
if FileManager.default.fileExists(atPath: zhDir) {
    let files = (try? FileManager.default.contentsOfDirectory(atPath: zhDir)) ?? []
    print("OK: zh-Hans.lproj packed with \(files.count) files: \(files.sorted().joined(separator: ", "))")
} else {
    print("FAIL: zh-Hans.lproj missing from built app")
    failures += 1
}

// 2. Force Chinese as the preferred language and resolve strings through the bundle.
UserDefaults.standard.set(["zh-Hans", "en"], forKey: "AppleLanguages")
UserDefaults.standard.synchronize()
guard let bundle = Bundle(path: appPath) else {
    print("FAIL: cannot load built bundle")
    exit(1)
}
print("Preferred localizations: \(bundle.preferredLocalizations.prefix(3).joined(separator: ", "))")

let checks: [(String, String)] = [
    ("Localizable", "Cancel"),
    ("Localizable", "Presenter Display"),
    ("Localizable", "Next Slide"),
    ("Main", "0Gn-3s-ITh.title"),
]
for (table, key) in checks {
    let value = bundle.localizedString(forKey: key, value: nil, table: table)
    let isChinese = value.unicodeScalars.contains { $0.value >= 0x4E00 && $0.value <= 0x9FFF }
    if isChinese {
        print("OK: [\(table)] \(key) -> \(value)")
    } else {
        print("FAIL: [\(table)] \(key) -> \(value) (not Chinese)")
        failures += 1
    }
}

print(failures == 0 ? "RUNTIME CHECK PASSED" : "RUNTIME CHECK FAILED (\(failures))")
exit(failures == 0 ? 0 : 1)
