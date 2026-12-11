"""Idempotently add the Nex30 WidgetKit extension to the generated Xcode project."""
from pathlib import Path

project = Path(__file__).resolve().parents[1] / "ios/Runner.xcodeproj/project.pbxproj"
text = project.read_text(encoding="utf-8")
if "Nex30 Kural Widget target" in text:
    print("Widget target already wired")
    raise SystemExit(0)


def add_before(marker: str, value: str) -> None:
    global text
    assert text.count(marker) == 1, marker
    text = text.replace(marker, value + marker, 1)


def add_after(marker: str, value: str) -> None:
    global text
    assert text.count(marker) == 1, marker
    text = text.replace(marker, marker + value, 1)


add_before("/* End PBXBuildFile section */", '''\t\tC0DE00000000000000000001 /* KuralWidget.swift in Sources */ = {isa = PBXBuildFile; fileRef = C0DE00000000000000000002 /* KuralWidget.swift */; };
\t\tC0DE00000000000000000003 /* KuralWidget.appex in Embed App Extensions */ = {isa = PBXBuildFile; fileRef = C0DE00000000000000000004 /* KuralWidget.appex */; settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; };
''')
add_before("/* End PBXContainerItemProxy section */", '''\t\tC0DE00000000000000000005 /* PBXContainerItemProxy */ = {isa = PBXContainerItemProxy; containerPortal = 97C146E61CF9000F007C117D /* Project object */; proxyType = 1; remoteGlobalIDString = C0DE00000000000000000006; remoteInfo = KuralWidget; };
''')
add_before("/* End PBXCopyFilesBuildPhase section */", '''\t\tC0DE00000000000000000007 /* Embed App Extensions */ = {isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = ""; dstSubfolderSpec = 13; files = (C0DE00000000000000000003 /* KuralWidget.appex in Embed App Extensions */, ); name = "Embed App Extensions"; runOnlyForDeploymentPostprocessing = 0; };
''')
add_before("/* End PBXFileReference section */", '''\t\tC0DE00000000000000000002 /* KuralWidget.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = KuralWidget.swift; sourceTree = "<group>"; };
\t\tC0DE00000000000000000004 /* KuralWidget.appex */ = {isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = KuralWidget.appex; sourceTree = BUILT_PRODUCTS_DIR; };
\t\tC0DE00000000000000000008 /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };
\t\tC0DE00000000000000000009 /* KuralWidget.entitlements */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = KuralWidget.entitlements; sourceTree = "<group>"; };
''')
add_before("/* End PBXGroup section */", '''\t\tC0DE0000000000000000000A /* KuralWidget */ = {isa = PBXGroup; children = (C0DE00000000000000000002 /* KuralWidget.swift */, C0DE00000000000000000008 /* Info.plist */, C0DE00000000000000000009 /* KuralWidget.entitlements */, ); path = KuralWidget; sourceTree = "<group>"; };
''')
add_after("\t\t\t\t97C146F01CF9000F007C117D /* Runner */,\n", "\t\t\t\tC0DE0000000000000000000A /* KuralWidget */,\n")
add_after("\t\t\t\t97C146EE1CF9000F007C117D /* Runner.app */,\n", "\t\t\t\tC0DE00000000000000000004 /* KuralWidget.appex */,\n")
add_before("/* End PBXNativeTarget section */", '''\t\tC0DE00000000000000000006 /* KuralWidget */ = {isa = PBXNativeTarget; buildConfigurationList = C0DE0000000000000000000B /* Build configuration list for PBXNativeTarget "KuralWidget" */; buildPhases = (C0DE0000000000000000000C /* Sources */, C0DE0000000000000000000D /* Frameworks */, C0DE0000000000000000000E /* Resources */, ); buildRules = (); dependencies = (); name = KuralWidget; productName = KuralWidget; productReference = C0DE00000000000000000004 /* KuralWidget.appex */; productType = "com.apple.product-type.app-extension"; };
''')
add_before("/* End PBXFrameworksBuildPhase section */", '''\t\tC0DE0000000000000000000D /* Frameworks */ = {isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };
''')
add_before("/* End PBXResourcesBuildPhase section */", '''\t\tC0DE0000000000000000000E /* Resources */ = {isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };
''')
add_before("/* End PBXSourcesBuildPhase section */", '''\t\tC0DE0000000000000000000C /* Sources */ = {isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (C0DE00000000000000000001 /* KuralWidget.swift in Sources */, ); runOnlyForDeploymentPostprocessing = 0; };
''')
add_before("/* End PBXTargetDependency section */", '''\t\tC0DE0000000000000000000F /* PBXTargetDependency */ = {isa = PBXTargetDependency; target = C0DE00000000000000000006 /* KuralWidget */; targetProxy = C0DE00000000000000000005 /* PBXContainerItemProxy */; };
''')
add_after("\t\t\t\t9705A1C41CF9048500538489 /* Embed Frameworks */,\n", "\t\t\t\tC0DE00000000000000000007 /* Embed App Extensions */,\n")
runner = '''\t\t\tdependencies = (
\t\t\t);
\t\t\tname = Runner;'''
assert text.count(runner) == 1
text = text.replace(runner, '''\t\t\tdependencies = (
\t\t\t\tC0DE0000000000000000000F /* PBXTargetDependency */,
\t\t\t);
\t\t\tname = Runner;''')
targets = '''\t\t\ttargets = (
\t\t\t\t97C146ED1CF9000F007C117D /* Runner */,
\t\t\t\t331C8080294A63A400263BE5 /* RunnerTests */,
\t\t\t);'''
assert text.count(targets) == 1
text = text.replace(targets, '''\t\t\ttargets = (
\t\t\t\t97C146ED1CF9000F007C117D /* Runner */,
\t\t\t\t331C8080294A63A400263BE5 /* RunnerTests */,
\t\t\t\tC0DE00000000000000000006 /* KuralWidget */,
\t\t\t);''')
add_before("\t\t\t\t331C8080294A63A400263BE5 = {", "\t\t\t\tC0DE00000000000000000006 = {CreatedOnToolsVersion = 16.0; };\n")
add_before("/* End XCBuildConfiguration section */", '''\t\tC0DE00000000000000000010 /* Debug */ = {isa = XCBuildConfiguration; baseConfigurationReference = 9740EEB21CF90195004384FC /* Debug.xcconfig */; buildSettings = {CODE_SIGN_ENTITLEMENTS = KuralWidget/KuralWidget.entitlements; CODE_SIGN_STYLE = Automatic; CURRENT_PROJECT_VERSION = "$(FLUTTER_BUILD_NUMBER)"; INFOPLIST_FILE = KuralWidget/Info.plist; IPHONEOS_DEPLOYMENT_TARGET = 17.0; MARKETING_VERSION = "$(FLUTTER_BUILD_NAME)"; PRODUCT_BUNDLE_IDENTIFIER = com.fynux.nex30.KuralWidget; PRODUCT_NAME = "$(TARGET_NAME)"; SDKROOT = iphoneos; SKIP_INSTALL = YES; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = "1,2"; }; name = Debug; };
\t\tC0DE00000000000000000011 /* Release */ = {isa = XCBuildConfiguration; baseConfigurationReference = 7AFA3C8E1D35360C0083082E /* Release.xcconfig */; buildSettings = {CODE_SIGN_ENTITLEMENTS = KuralWidget/KuralWidget.entitlements; CODE_SIGN_STYLE = Automatic; CURRENT_PROJECT_VERSION = "$(FLUTTER_BUILD_NUMBER)"; INFOPLIST_FILE = KuralWidget/Info.plist; IPHONEOS_DEPLOYMENT_TARGET = 17.0; MARKETING_VERSION = "$(FLUTTER_BUILD_NAME)"; PRODUCT_BUNDLE_IDENTIFIER = com.fynux.nex30.KuralWidget; PRODUCT_NAME = "$(TARGET_NAME)"; SDKROOT = iphoneos; SKIP_INSTALL = YES; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = "1,2"; }; name = Release; };
\t\tC0DE00000000000000000012 /* Profile */ = {isa = XCBuildConfiguration; baseConfigurationReference = 7AFA3C8E1D35360C0083082E /* Release.xcconfig */; buildSettings = {CODE_SIGN_ENTITLEMENTS = KuralWidget/KuralWidget.entitlements; CODE_SIGN_STYLE = Automatic; CURRENT_PROJECT_VERSION = "$(FLUTTER_BUILD_NUMBER)"; INFOPLIST_FILE = KuralWidget/Info.plist; IPHONEOS_DEPLOYMENT_TARGET = 17.0; MARKETING_VERSION = "$(FLUTTER_BUILD_NAME)"; PRODUCT_BUNDLE_IDENTIFIER = com.fynux.nex30.KuralWidget; PRODUCT_NAME = "$(TARGET_NAME)"; SDKROOT = iphoneos; SKIP_INSTALL = YES; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = "1,2"; }; name = Profile; };
''')
add_before("/* End XCConfigurationList section */", '''\t\tC0DE0000000000000000000B /* Build configuration list for PBXNativeTarget "KuralWidget" */ = {isa = XCConfigurationList; buildConfigurations = (C0DE00000000000000000010 /* Debug */, C0DE00000000000000000011 /* Release */, C0DE00000000000000000012 /* Profile */, ); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; };
''')
text = text.replace("PRODUCT_BUNDLE_IDENTIFIER = com.fynux.nex30;", "CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;\n\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.fynux.nex30;")
text = "// Nex30 Kural Widget target\n" + text
project.write_text(text, encoding="utf-8")
print("Wired KuralWidget extension")
