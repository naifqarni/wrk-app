"""Source edits for the vaultdrive build of Proton's iOS Drive app. Called by patch.sh.

Every edit checks that its anchor exists, so a change upstream fails the build loudly instead of
shipping an app that silently talks to proton.me.
"""
import pathlib
import re
import sys

ios, core, link_domain, app_name = sys.argv[1:5]
IOS = pathlib.Path(ios)
CORE = pathlib.Path(core)


def edit(path, old, new, count=1):
    p = pathlib.Path(path)
    s = p.read_text()
    if new in s and old not in s:
        return  # already patched
    if old not in s:
        sys.exit(f"patch anchor not found in {p}: {old[:80]!r}")
    p.write_text(s.replace(old, new, count))


# 1. Server host. Release builds always took Environment.driveProd; take the host from (in order)
#    the launch argument / defaults key VaultdriveHost, the app group's VaultdriveHost, the
#    Info.plist key VAULTDRIVE_HOST (build setting of the same name), then drive.<link domain>.
constants = IOS / "ProtonDrive-iOS/Constants.swift"
edit(constants, "var environment = Environment.driveProd",
     "var environment = Environment.custom(VaultdriveHost.current)")
s = constants.read_text()
if "enum VaultdriveHost" not in s:
    s += f'''

/// vaultdrive: where the app's API lives (https://<host>/api).
enum VaultdriveHost {{
    static let defaultHost = "drive.{link_domain}"

    static var current: String {{
        if let host = UserDefaults.standard.string(forKey: "VaultdriveHost"), !host.isEmpty {{
            return host
        }}
        if let host = UserDefaults(suiteName: "group.ch.protonmail.protondrive")?.string(forKey: "VaultdriveHost"), !host.isEmpty {{
            return host
        }}
        if let host = Bundle.main.object(forInfoDictionaryKey: "VAULTDRIVE_HOST") as? String,
           !host.isEmpty, !host.hasPrefix("$(") {{
            return host
        }}
        return defaultHost
    }}
}}
'''
    constants.write_text(s)

# 2. Sub-hosts. ProtonCore puts the account, verify and captcha hosts under the API host
#    (account.drive.example.com). vaultdrive serves the API on drive.<domain> and the account app
#    on account.<domain>, so strip a leading "drive." for those.
env = CORE / "libraries/Environment/Sources/Environment.swift"
for scheme, fn in (("https", "buildCustomDoh"), ("http", "buildCustomHttpDoh")):
    edit(env,
         f'''    static func {fn}(customDomain: String) -> CustomServerConfigDoH {{
        return CustomServerConfigDoH.build(
            signupDomain: customDomain,
            captchaHost: "{scheme}://api.\\(customDomain)",
            humanVerificationV3Host: "{scheme}://verify.\\(customDomain)",
            accountHost: "{scheme}://account.\\(customDomain)",''',
         f'''    static func {fn}(customDomain: String) -> CustomServerConfigDoH {{
        let baseDomain = customDomain.hasPrefix("drive.") ? String(customDomain.dropFirst(6)) : customDomain
        return CustomServerConfigDoH.build(
            signupDomain: baseDomain,
            captchaHost: "{scheme}://\\(customDomain)",
            humanVerificationV3Host: "{scheme}://verify.\\(baseDomain)",
            accountHost: "{scheme}://account.\\(baseDomain)",''')

# 2b. Accessibility identifiers (LoginViewController.loginTextField, ...) are assigned only in DEBUG
#     builds; assign them in this build too so UI tests can find fields that have no label text.
acc = CORE / "libraries/Foundations/Sources/iOS/AccessibleView.swift"
s = acc.read_text()
if "#if DEBUG" in s:
    acc.write_text(s.replace("#if DEBUG", "#if true // vaultdrive: identifiers in release builds too"))
elif "#if true // vaultdrive" not in s:
    sys.exit("AccessibleView.swift: DEBUG guard not found")

# 3. Sentry: the DSN is hardcoded to drive-api.proton.me. Send nothing.
sentry = IOS / "PDCore/PDCore/Logging/Sentry/SentryClient.swift"
s = sentry.read_text()
s2 = re.sub(r'"https://[0-9a-f]+@drive-api\.proton\.me/core/v4/reports/sentry/\d+"', '""', s)
if s2 == s and "drive-api.proton.me" in s:
    sys.exit("Sentry DSN not found")
sentry.write_text(s2)
start = "    public func start(localSettings: LocalSettings) {\n"
edit(sentry, start, start + "        if sentryEndpoint.isEmpty { return } // vaultdrive: no crash reports to Proton\n")

# 4. Links that open in a browser: proton.me / protonmail.com -> the vaultdrive domain.
LINKS = [
    ("https://account.proton.me", f"https://account.{link_domain}"),
    ("https://drive.proton.me", f"https://drive.{link_domain}"),
    ("https://status.proton.me", f"https://drive.{link_domain}"),
    ("https://proton.me/", f"https://{link_domain}/"),
    ("https://protonmail.com/", f"https://{link_domain}/"),
    ("https://protonmail.ch", f"https://{link_domain}"),
]
app_dirs = ["ProtonDrive-iOS", "PDCore", "PDLocalization", "PMSettings", "PDUIComponents", "PDFileProvider",
            "PDPhotos", "PDClient", "PMSideMenu", "PDContacts"]
core_dirs = ["LoginUI", "AccountDeletion", "AccountRecovery", "PaymentsUI", "Settings", "PasswordChange",
             "HumanVerification", "TroubleShooting", "ForceUpgrade", "UIFoundations", "AccountSwitcher"]
files = []
for d in app_dirs:
    files += [p for p in (IOS / d).rglob("*.swift") if "Tests" not in str(p)]
for d in core_dirs:
    src = CORE / "libraries" / d / "Sources"
    if src.exists():
        files += list(src.rglob("*.swift"))
changed = 0
for p in files:
    s = p.read_text(errors="surrogateescape")
    t = s
    for a, b in LINKS:
        t = t.replace(a, b)
    if t != s:
        p.write_text(t, errors="surrogateescape")
        changed += 1
print(f"links rewritten in {changed} files")

# 5. Name on the home screen.
for plist in (IOS / "ProtonDrive-iOS").rglob("Info.plist"):
    s = plist.read_text()
    t = s.replace("<string>Proton Drive</string>", f"<string>{app_name}</string>")
    if "<key>VAULTDRIVE_HOST</key>" not in t and "<key>CFBundleDisplayName</key>" in t:
        t = t.replace("<key>CFBundleDisplayName</key>",
                      "<key>VAULTDRIVE_HOST</key>\n\t<string>$(VAULTDRIVE_HOST)</string>\n\t<key>CFBundleDisplayName</key>", 1)
    if t != s:
        plist.write_text(t)

# 6. Entitlements for an ad-hoc simulator build: no provisioning profile, so spell out the team
#    prefix the code expects (PDCore Constants.keychainGroup) and drop push / associated domains.
for ent in (IOS / "ProtonDrive-iOS").rglob("*.entitlements"):
    s = ent.read_text()
    t = s.replace("$(AppIdentifierPrefix)", "2SB5Z68H26.")
    t = re.sub(r"\s*<key>aps-environment</key>\s*<string>[^<]*</string>", "", t)
    t = re.sub(r"\s*<key>com.apple.developer.associated-domains</key>\s*<array>.*?</array>", "", t, flags=re.S)
    if t != s:
        ent.write_text(t)
# 7. No in-app purchases: vaultdrive has no paid plans, and with payments on, sign-up stops on
#    ProtonCore's "Select a plan" screen before the account is created.
edit(IOS / "ProtonDrive-iOS/SharedBuildConfigs/Config-Release-Store.xcconfig",
     "HAS_SIGNUP HAS_PAYMENTS NO_DOH", "HAS_SIGNUP NO_DOH")
# 8. ProtonCore's log lines (request paths, statuses, login steps) only reach the console in its own
#    debug builds. Send them to the unified log so CI can show what the app asked the server.
edit(CORE / "libraries/Log/Sources/PMLog.swift",
     "        #if DEBUG_CORE_INTERNALS\n        print(text)\n        #endif",
     "        NSLog(\"[vaultdrive] %@\", text)")
# 9. Account key generation after sign-up runs at background QoS, which a busy CI simulator starves
#    (10 to 30+ minutes on "Securing your account"). Run it at user-initiated QoS: the user is
#    waiting on it.
edit(CORE / "libraries/Authentication-KeyGeneration/Sources/AuthenticationKeyGeneration.swift",
     "                DispatchQueue.global(qos: .background).async {\n                    let keySetup = AccountKeySetup()",
     "                DispatchQueue.global(qos: .userInitiated).async {\n                    let keySetup = AccountKeySetup()")
# 10. The app's own log (bootstrap steps and their errors) only reaches the unified log in debug
#     builds. Add the console logger to the release logger, at the release levels (no trace), so
#     CI can show why a step failed.
edit(IOS / "ProtonDrive-iOS/ProtonDrive/Setup/LogsConfigurator.swift",
     "            makeFileWritingLogger(),\n            ProductionLogger(),\n",
     "            makeFileWritingLogger(),\n            ProductionLogger(),\n            DebugLogger(), // vaultdrive: CI reads the unified log\n")
print("patch.py done")
