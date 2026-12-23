#!/usr/bin/env python3
"""Erzeugt Tonus.xcodeproj. Neue Swift-Dateien brauchen keinen neuen Lauf: Xcode liest die Ordner
(synchronisierte Gruppen, ab Xcode 16) selbst ein. Nur für Änderungen an Zielen und Einstellungen nötig.

Aufruf: python3 tools/build_xcodeproj.py
"""
import hashlib
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROJECT = ROOT / "Tonus.xcodeproj"


def uid(name):
    return hashlib.sha256(("tonus/" + name).encode()).hexdigest()[:24].upper()


def ref(name, comment=None):
    return f"{uid(name)} /* {comment or name} */"


COMMON = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
    "CLANG_ANALYZER_NONNULL": "YES",
    "CLANG_ENABLE_MODULES": "YES",
    "CLANG_ENABLE_OBJC_ARC": "YES",
    "CLANG_ENABLE_OBJC_WEAK": "YES",
    "COPY_PHASE_STRIP": "NO",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "GCC_NO_COMMON_BLOCKS": "YES",
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
    "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
    "SDKROOT": "iphoneos",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "SWIFT_STRICT_CONCURRENCY": "minimal",
    "SWIFT_VERSION": "5.0",
    "TARGETED_DEVICE_FAMILY": "1",
}
DEBUG = {
    "DEBUG_INFORMATION_FORMAT": "dwarf",
    "ENABLE_TESTABILITY": "YES",
    "GCC_OPTIMIZATION_LEVEL": "0",
    "ONLY_ACTIVE_ARCH": "YES",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": '"DEBUG $(inherited)"',
    "SWIFT_OPTIMIZATION_LEVEL": '"-Onone"',
}
RELEASE = {
    "DEBUG_INFORMATION_FORMAT": '"dwarf-with-dsym"',
    "ENABLE_NS_ASSERTIONS": "NO",
    "SWIFT_COMPILATION_MODE": "wholemodule",
    "VALIDATE_PRODUCT": "YES",
}
PLATFORM = {
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "MARKETING_VERSION": "1.0",
    "SUPPORTED_PLATFORMS": '"iphoneos iphonesimulator"',
    "SUPPORTS_MACCATALYST": "NO",
    "SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD": "NO",
    "SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD": "NO",
}
APP = PLATFORM | {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_ENTITLEMENTS": "Support/Tonus.entitlements",
    # Der App-Code bleibt in der App selbst, damit sich die Unit-Tests direkt an sie binden können.
    "ENABLE_DEBUG_DYLIB": "NO",
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": "Support/Info.plist",
    "INFOPLIST_KEY_CFBundleDisplayName": "Tonus",
    "INFOPLIST_KEY_LSApplicationCategoryType": '"public.app-category.healthcare-fitness"',
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
    "LD_RUNPATH_SEARCH_PATHS": '"$(inherited) @executable_path/Frameworks"',
    "PRODUCT_BUNDLE_IDENTIFIER": "de.tonus.app",
    "PRODUCT_NAME": '"$(TARGET_NAME)"',
}
WIDGETS = PLATFORM | {
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": '"Support/Widgets-Info.plist"',
    "INFOPLIST_KEY_CFBundleDisplayName": "Tonus",
    "LD_RUNPATH_SEARCH_PATHS": '"$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks"',
    "PRODUCT_BUNDLE_IDENTIFIER": "de.tonus.app.widgets",
    "PRODUCT_NAME": '"$(TARGET_NAME)"',
    "SKIP_INSTALL": "YES",
}
TESTS = PLATFORM | {
    "BUNDLE_LOADER": '"$(TEST_HOST)"',
    "GENERATE_INFOPLIST_FILE": "YES",
    "PRODUCT_BUNDLE_IDENTIFIER": "de.tonus.app.tests",
    "PRODUCT_NAME": '"$(TARGET_NAME)"',
    "TEST_HOST": '"$(BUILT_PRODUCTS_DIR)/Tonus.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Tonus"',
}
UITESTS = PLATFORM | {
    "GENERATE_INFOPLIST_FILE": "YES",
    "PRODUCT_BUNDLE_IDENTIFIER": "de.tonus.app.uitests",
    "PRODUCT_NAME": '"$(TARGET_NAME)"',
    "TEST_TARGET_NAME": "Tonus",
}


def config(owner, name, settings):
    lines = "\n".join(f"\t\t\t\t{key} = {value};" for key, value in sorted(settings.items()))
    return f"\t\t{ref(f'{owner}.{name}', name)} = {{\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = {{\n{lines}\n\t\t\t}};\n\t\t\tname = {name};\n\t\t}};\n"


def config_list(owner, kind):
    return (f"\t\t{ref(owner + '.configs', f'Build configuration list for {kind}')} = {{\n\t\t\tisa = XCConfigurationList;\n\t\t\tbuildConfigurations = (\n"
            f"\t\t\t\t{ref(owner + '.Debug', 'Debug')},\n\t\t\t\t{ref(owner + '.Release', 'Release')},\n\t\t\t);\n\t\t\tdefaultConfigurationIsVisible = 0;\n\t\t\tdefaultConfigurationName = Release;\n\t\t}};\n")


def phase(owner, kind, files=()):
    body = "".join(f"\t\t\t\t{f},\n" for f in files)
    return f"\t\t{ref(f'{owner}.{kind}', kind)} = {{\n\t\t\tisa = PBX{kind}BuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n{body}\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t}};\n"


def target(name, product, product_type, groups, extra_phases=(), dependencies=(), packages=()):
    phases = [ref(f"{name}.Sources", "Sources"), ref(f"{name}.Frameworks", "Frameworks"), ref(f"{name}.Resources", "Resources"), *extra_phases]
    lines = lambda items: "".join(f"\t\t\t\t{i},\n" for i in items)
    return (f"\t\t{ref(name + '.target', name)} = {{\n\t\t\tisa = PBXNativeTarget;\n\t\t\tbuildConfigurationList = {ref(name + '.configs', f'Build configuration list for {name}')};\n"
            f"\t\t\tbuildPhases = (\n{lines(phases)}\t\t\t);\n\t\t\tbuildRules = (\n\t\t\t);\n\t\t\tdependencies = (\n{lines(dependencies)}\t\t\t);\n"
            f"\t\t\tfileSystemSynchronizedGroups = (\n{lines(ref(g + '.group', g) for g in groups)}\t\t\t);\n\t\t\tname = {name};\n"
            f"\t\t\tpackageProductDependencies = (\n{lines(packages)}\t\t\t);\n\t\t\tproductName = {name};\n\t\t\tproductReference = {ref(name + '.product', product)};\n"
            f"\t\t\tproductType = \"{product_type}\";\n\t\t}};\n")


def dependency(owner, on):
    return (f"\t\t{ref(f'{owner}.{on}.proxy', 'PBXContainerItemProxy')} = {{\n\t\t\tisa = PBXContainerItemProxy;\n\t\t\tcontainerPortal = {ref('project', 'Project object')};\n"
            f"\t\t\tproxyType = 1;\n\t\t\tremoteGlobalIDString = {uid(on + '.target')};\n\t\t\tremoteInfo = {on};\n\t\t}};\n",
            f"\t\t{ref(f'{owner}.{on}.dependency', 'PBXTargetDependency')} = {{\n\t\t\tisa = PBXTargetDependency;\n\t\t\ttarget = {ref(on + '.target', on)};\n\t\t\ttargetProxy = {ref(f'{owner}.{on}.proxy', 'PBXContainerItemProxy')};\n\t\t}};\n")


def section(name, body):
    return f"/* Begin {name} section */\n{body}/* End {name} section */\n\n"


def main():
    widget_proxy, widget_dependency = dependency("Tonus", "TonusWidgets")
    test_proxy, test_dependency = dependency("TonusTests", "Tonus")
    ui_proxy, ui_dependency = dependency("TonusUITests", "Tonus")
    products = [("Tonus", "Tonus.app", "wrapper.application"), ("TonusWidgets", "TonusWidgets.appex", '"wrapper.app-extension"'), ("TonusTests", "TonusTests.xctest", "wrapper.cfbundle"), ("TonusUITests", "TonusUITests.xctest", "wrapper.cfbundle")]
    support = [("Info.plist", "text.plist.xml"), ("Widgets-Info.plist", "text.plist.xml"), ("Tonus.entitlements", "text.plist.entitlements")]
    data = ["foods.sqlite", "products.sqlite"]
    folders = ["Tonus", "Shared", "TonusWidgets", "TonusTests", "TonusUITests"]

    files = "".join(f"\t\t{ref(n + '.product', p)} = {{isa = PBXFileReference; explicitFileType = {t}; includeInIndex = 0; path = {p}; sourceTree = BUILT_PRODUCTS_DIR; }};\n" for n, p, t in products)
    files += "".join(f"\t\t{ref(f, f)} = {{isa = PBXFileReference; lastKnownFileType = {t}; path = \"{f}\"; sourceTree = \"<group>\"; }};\n" for f, t in support)
    files += "".join(f"\t\t{ref(f, f)} = {{isa = PBXFileReference; lastKnownFileType = file; path = {f}; sourceTree = \"<group>\"; }};\n" for f in data)

    builds = f"\t\t{ref('core.build', 'TonusCore in Frameworks')} = {{isa = PBXBuildFile; productRef = {ref('core.product', 'TonusCore')}; }};\n"
    builds += f"\t\t{ref('widgets.embed', 'TonusWidgets.appex in Embed Foundation Extensions')} = {{isa = PBXBuildFile; fileRef = {ref('TonusWidgets.product', 'TonusWidgets.appex')}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};\n"
    builds += "".join(f"\t\t{ref(f + '.build', f + ' in Resources')} = {{isa = PBXBuildFile; fileRef = {ref(f, f)}; }};\n" for f in data)

    def group(name, children, path=None, label=None):
        inner = "".join(f"\t\t\t\t{c},\n" for c in children)
        where = f"\t\t\tpath = {path};\n" if path else (f"\t\t\tname = {label};\n" if label else "")
        comment = f" /* {label or path} */" if (label or path) else ""
        return f"\t\t{uid(name)}{comment} = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n{inner}\t\t\t);\n{where}\t\t\tsourceTree = \"<group>\";\n\t\t}};\n"

    groups = group("main", [ref(f + ".group", f) for f in folders] + [ref("dataGroup", "Data"), ref("supportGroup", "Support"), ref("productsGroup", "Products")])
    groups += group("dataGroup", [ref(f, f) for f in data], path="Data")
    groups += group("supportGroup", [ref(f, f) for f, _ in support], path="Support")
    groups += group("productsGroup", [ref(n + ".product", p) for n, p, _ in products], label="Products")

    synchronized = "".join(f"\t\t{ref(f + '.group', f)} = {{\n\t\t\tisa = PBXFileSystemSynchronizedRootGroup;\n\t\t\tpath = {f};\n\t\t\tsourceTree = \"<group>\";\n\t\t}};\n" for f in folders)

    embed = (f"\t\t{ref('Tonus.embed', 'Embed Foundation Extensions')} = {{\n\t\t\tisa = PBXCopyFilesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tdstPath = \"\";\n\t\t\tdstSubfolderSpec = 13;\n"
             f"\t\t\tfiles = (\n\t\t\t\t{ref('widgets.embed', 'TonusWidgets.appex in Embed Foundation Extensions')},\n\t\t\t);\n\t\t\tname = \"Embed Foundation Extensions\";\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t}};\n")

    targets = target("Tonus", "Tonus.app", "com.apple.product-type.application", ["Tonus", "Shared"], [ref("Tonus.embed", "Embed Foundation Extensions")],
                     [ref("Tonus.TonusWidgets.dependency", "PBXTargetDependency")], [ref("core.product", "TonusCore")])
    targets += target("TonusWidgets", "TonusWidgets.appex", "com.apple.product-type.app-extension", ["TonusWidgets", "Shared"])
    # Nur Modul und Reihenfolge, nicht gelinkt: Die Tests benutzen den Kern aus der App.
    targets += target("TonusTests", "TonusTests.xctest", "com.apple.product-type.bundle.unit-test", ["TonusTests"], dependencies=[ref("TonusTests.Tonus.dependency", "PBXTargetDependency")], packages=[ref("core.product.tests", "TonusCore")])
    targets += target("TonusUITests", "TonusUITests.xctest", "com.apple.product-type.bundle.ui-testing", ["TonusUITests"], dependencies=[ref("TonusUITests.Tonus.dependency", "PBXTargetDependency")])

    names = ["Tonus", "TonusWidgets", "TonusTests", "TonusUITests"]
    attributes = "".join(f"\t\t\t\t\t{uid(n + '.target')} = {{\n\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;\n" + (f"\t\t\t\t\t\tTestTargetID = {uid('Tonus.target')};\n" if n.endswith("Tests") else "") + "\t\t\t\t\t};\n" for n in names)
    project = (f"\t\t{ref('project', 'Project object')} = {{\n\t\t\tisa = PBXProject;\n\t\t\tattributes = {{\n\t\t\t\tBuildIndependentTargetsInParallel = 1;\n\t\t\t\tLastSwiftUpdateCheck = 1600;\n\t\t\t\tLastUpgradeCheck = 1600;\n"
               f"\t\t\t\tTargetAttributes = {{\n{attributes}\t\t\t\t}};\n\t\t\t}};\n\t\t\tbuildConfigurationList = {ref('project.configs', 'Build configuration list for PBXProject \"Tonus\"')};\n\t\t\tdevelopmentRegion = de;\n\t\t\thasScannedForEncodings = 0;\n"
               f"\t\t\tknownRegions = (\n\t\t\t\tde,\n\t\t\t\tBase,\n\t\t\t);\n\t\t\tmainGroup = {uid('main')};\n\t\t\tminimizedProjectReferenceProxies = 1;\n"
               f"\t\t\tpackageReferences = (\n\t\t\t\t{ref('core.package', 'XCLocalSwiftPackageReference \"Packages/TonusCore\"')},\n\t\t\t);\n\t\t\tpreferredProjectObjectVersion = 77;\n\t\t\tproductRefGroup = {ref('productsGroup', 'Products')};\n"
               f"\t\t\tprojectDirPath = \"\";\n\t\t\tprojectRoot = \"\";\n\t\t\ttargets = (\n" + "".join(f"\t\t\t\t{ref(n + '.target', n)},\n" for n in names) + "\t\t\t);\n\t\t};\n")

    resources = phase("Tonus", "Resources", [ref(f + ".build", f + " in Resources") for f in data]) + "".join(phase(n, "Resources") for n in names[1:])
    frameworks = phase("Tonus", "Frameworks", [ref("core.build", "TonusCore in Frameworks")]) + "".join(phase(n, "Frameworks") for n in names[1:])
    configs = config("project", "Debug", COMMON | DEBUG) + config("project", "Release", COMMON | RELEASE)
    for name, settings in (("Tonus", APP), ("TonusWidgets", WIDGETS), ("TonusTests", TESTS), ("TonusUITests", UITESTS)):
        configs += config(name, "Debug", settings) + config(name, "Release", settings)
    lists = config_list("project", 'PBXProject "Tonus"') + "".join(config_list(n, n) for n in names)

    text = "// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 77;\n\tobjects = {\n\n"
    text += section("PBXBuildFile", builds) + section("PBXContainerItemProxy", widget_proxy + test_proxy + ui_proxy) + section("PBXCopyFilesBuildPhase", embed)
    text += section("PBXFileReference", files) + section("PBXFileSystemSynchronizedRootGroup", synchronized) + section("PBXFrameworksBuildPhase", frameworks)
    text += section("PBXGroup", groups) + section("PBXNativeTarget", targets) + section("PBXProject", project) + section("PBXResourcesBuildPhase", resources)
    text += section("PBXSourcesBuildPhase", "".join(phase(n, "Sources") for n in names)) + section("PBXTargetDependency", widget_dependency + test_dependency + ui_dependency)
    text += section("XCBuildConfiguration", configs) + section("XCConfigurationList", lists)
    text += section("XCLocalSwiftPackageReference", f"\t\t{ref('core.package', 'XCLocalSwiftPackageReference \"Packages/TonusCore\"')} = {{\n\t\t\tisa = XCLocalSwiftPackageReference;\n\t\t\trelativePath = Packages/TonusCore;\n\t\t}};\n")
    text += section("XCSwiftPackageProductDependency", "".join(f"\t\t{ref(n, 'TonusCore')} = {{\n\t\t\tisa = XCSwiftPackageProductDependency;\n\t\t\tproductName = TonusCore;\n\t\t}};\n" for n in ("core.product", "core.product.tests")))
    text += f"\t}};\n\trootObject = {ref('project', 'Project object')};\n}}\n"
    PROJECT.mkdir(exist_ok=True)
    (PROJECT / "project.pbxproj").write_text(text)

    def buildable(name, product, container="container:Tonus.xcodeproj", identifier=None):
        return (f'<BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{identifier or uid(name + ".target")}" BuildableName = "{product}" '
                f'BlueprintName = "{name}" ReferencedContainer = "{container}"></BuildableReference>')

    app = buildable("Tonus", "Tonus.app")
    scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            {app}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference skipped = "NO">
            {buildable("TonusTests", "TonusTests.xctest")}
         </TestableReference>
         <TestableReference skipped = "NO">
            {buildable("TonusUITests", "TonusUITests.xctest")}
         </TestableReference>
         <TestableReference skipped = "NO">
            {buildable("TonusCoreTests", "TonusCoreTests", "container:Packages/TonusCore", "TonusCoreTests")}
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         {app}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         {app}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug"></AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES"></ArchiveAction>
</Scheme>
"""
    schemes = PROJECT / "xcshareddata/xcschemes"
    schemes.mkdir(parents=True, exist_ok=True)
    (schemes / "Tonus.xcscheme").write_text(scheme)


if __name__ == "__main__":
    main()
