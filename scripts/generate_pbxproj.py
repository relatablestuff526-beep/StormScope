#!/usr/bin/env python3
"""
Generates a clean, deterministic Xcode project (StormScope.xcodeproj/project.pbxproj
and shared StormScope.xcscheme) matching project.yml so the project can be opened
directly in Xcode without requiring XcodeGen first (and regenerated via `xcodegen generate` in CI).
"""
import hashlib
import os
from pathlib import Path

ROOT = Path("/home/antigravity/StormScope")
PROJ_DIR = ROOT / "StormScope.xcodeproj"
SCHEME_DIR = PROJ_DIR / "xcshareddata" / "xcschemes"
PROJ_DIR.mkdir(parents=True, exist_ok=True)
SCHEME_DIR.mkdir(parents=True, exist_ok=True)

def uid(seed: str) -> str:
    return hashlib.sha1(seed.encode("utf-8")).hexdigest()[:24].upper()

def collect(folders, exts=(".swift",)):
    out = []
    for folder in folders:
        p = ROOT / folder
        if p.is_file():
            out.append(p.relative_to(ROOT).as_posix())
        elif p.is_dir():
            for f in sorted(p.rglob("*")):
                if f.is_file() and f.suffix in exts:
                    out.append(f.relative_to(ROOT).as_posix())
    return out

app_swift = collect(["App", "Core", "Models", "Networking", "DataSources", "Persistence", "Location", "Notifications", "DesignSystem", "Components", "Features"])
app_resources = [
    "Resources/Assets.xcassets",
    "Resources/encyclopedia.json",
    "Resources/radio_reference.json",
    "Resources/PrivacyInfo.xcprivacy",
]
widget_swift = [
    "Widgets/StormScopeWidgets.swift",
    "Models/WidgetModels.swift",
    "Models/AlertModels.swift",
    "Models/WeatherModels.swift",
    "Core/DataFreshness.swift",
    "Core/UnitConverter.swift",
    "Core/DateFormatters.swift",
    "Persistence/WidgetSnapshotStore.swift",
]
widget_resources = ["Resources/PrivacyInfo.xcprivacy"]
test_swift = collect(["Tests"])
test_fixtures = collect(["Tests/Fixtures"], exts=(".json",))
uitest_swift = collect(["UITests"])

all_refs = {}
def file_type(path: str) -> str:
    if path.endswith(".swift"): return "sourcecode.swift"
    if path.endswith(".json"): return "text.json"
    if path.endswith(".xcassets"): return "folder.assetcatalog"
    if path.endswith(".plist"): return "text.plist.xml"
    if path.endswith(".xcprivacy"): return "text.xml"
    return "text"

for p in sorted(set(app_swift + app_resources + widget_swift + widget_resources + test_swift + test_fixtures + uitest_swift + ["Resources/Info.plist", "Resources/WidgetInfo.plist"])):
    all_refs[p] = uid("REF:" + p)

# Build files per target
def make_build_files(paths, target_tag):
    return [(p, uid(f"BF:{target_tag}:{p}")) for p in paths]

bf_app_src = make_build_files(app_swift, "APP_SRC")
bf_app_res = make_build_files(app_resources, "APP_RES")
bf_wid_src = make_build_files(widget_swift, "WID_SRC")
bf_wid_res = make_build_files(widget_resources, "WID_RES")
bf_tst_src = make_build_files(test_swift, "TST_SRC")
bf_tst_res = make_build_files(test_fixtures, "TST_RES")
bf_uit_src = make_build_files(uitest_swift, "UIT_SRC")

# Fixed IDs
ID_PROJECT = uid("OBJ:PROJECT")
ID_MAIN_GROUP = uid("OBJ:MAIN_GROUP")
ID_PRODUCTS_GROUP = uid("OBJ:PRODUCTS_GROUP")
ID_PROD_APP = uid("PROD:APP")
ID_PROD_WID = uid("PROD:WID")
ID_PROD_TST = uid("PROD:TST")
ID_PROD_UIT = uid("PROD:UIT")

ID_TGT_APP = uid("TGT:APP")
ID_TGT_WID = uid("TGT:WID")
ID_TGT_TST = uid("TGT:TST")
ID_TGT_UIT = uid("TGT:UIT")

ID_BF_EMBED_WID = uid("BF:EMBED_WID")
ID_CP_EMBED_WID = uid("CP:EMBED_WID")

ID_DEP_WID = uid("DEP:WID")
ID_DEP_APP_TST = uid("DEP:APP_TST")
ID_DEP_APP_UIT = uid("DEP:APP_UIT")
ID_PROXY_WID = uid("PROXY:WID")
ID_PROXY_APP_TST = uid("PROXY:APP_TST")
ID_PROXY_APP_UIT = uid("PROXY:APP_UIT")

ID_PROJ_CFG_LIST = uid("CFGLIST:PROJ")
ID_PROJ_DBG = uid("CFG:PROJ:DBG")
ID_PROJ_REL = uid("CFG:PROJ:REL")

def cfg_ids(name):
    return uid(f"CFGLIST:{name}"), uid(f"CFG:{name}:DBG"), uid(f"CFG:{name}:REL")

cl_app, c_app_d, c_app_r = cfg_ids("APP")
cl_wid, c_wid_d, c_wid_r = cfg_ids("WID")
cl_tst, c_tst_d, c_tst_r = cfg_ids("TST")
cl_uit, c_uit_d, c_uit_r = cfg_ids("UIT")

def phase_ids(name):
    return uid(f"PH:{name}:SRC"), uid(f"PH:{name}:FW"), uid(f"PH:{name}:RES")

ph_app_s, ph_app_f, ph_app_r = phase_ids("APP")
ph_wid_s, ph_wid_f, ph_wid_r = phase_ids("WID")
ph_tst_s, ph_tst_f, ph_tst_r = phase_ids("TST")
ph_uit_s, ph_uit_f, ph_uit_r = phase_ids("UIT")

lines = []
w = lines.append
w("// !$*UTF8*$!")
w("{")
w("\tarchiveVersion = 1;")
w("\tclasses = {")
w("\t};")
w("\tobjectVersion = 56;")
w("\tobjects = {")

# PBXBuildFile
w("\n/* Begin PBXBuildFile section */")
for p, bfid in bf_app_src + bf_wid_src + bf_tst_src + bf_uit_src:
    w(f"\t\t{bfid} /* {os.path.basename(p)} in Sources */ = {{isa = PBXBuildFile; fileRef = {all_refs[p]} /* {os.path.basename(p)} */; }};")
for p, bfid in bf_app_res + bf_wid_res + bf_tst_res:
    w(f"\t\t{bfid} /* {os.path.basename(p)} in Resources */ = {{isa = PBXBuildFile; fileRef = {all_refs[p]} /* {os.path.basename(p)} */; }};")
w(f"\t\t{ID_BF_EMBED_WID} /* StormScopeWidgets.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {ID_PROD_WID} /* StormScopeWidgets.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};")
w("/* End PBXBuildFile section */")

# PBXContainerItemProxy & TargetDependency
w("\n/* Begin PBXContainerItemProxy section */")
for pid, tgt, label in [(ID_PROXY_WID, ID_TGT_WID, "StormScopeWidgets"), (ID_PROXY_APP_TST, ID_TGT_APP, "StormScope"), (ID_PROXY_APP_UIT, ID_TGT_APP, "StormScope")]:
    w(f"\t\t{pid} /* PBXContainerItemProxy */ = {{")
    w("\t\t\tisa = PBXContainerItemProxy;")
    w(f"\t\t\tcontainerPortal = {ID_PROJECT} /* Project object */;")
    w("\t\t\tproxyType = 1;")
    w(f"\t\t\tremoteGlobalIDString = {tgt};")
    w(f"\t\t\tremoteInfo = {label};")
    w("\t\t};")
w("/* End PBXContainerItemProxy section */")

w("\n/* Begin PBXCopyFilesBuildPhase section */")
w(f"\t\t{ID_CP_EMBED_WID} /* Embed Foundation Extensions */ = {{")
w("\t\t\tisa = PBXCopyFilesBuildPhase;")
w("\t\t\tbuildActionMask = 2147483647;")
w("\t\t\tdstPath = \"\";")
w("\t\t\tdstSubfolderSpec = 13;")
w("\t\t\tfiles = (")
w(f"\t\t\t\t{ID_BF_EMBED_WID} /* StormScopeWidgets.appex in Embed Foundation Extensions */,")
w("\t\t\t);")
w("\t\t\tname = \"Embed Foundation Extensions\";")
w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
w("\t\t};")
w("/* End PBXCopyFilesBuildPhase section */")

# PBXFileReference
w("\n/* Begin PBXFileReference section */")
for p, rid in sorted(all_refs.items()):
    ft = file_type(p)
    w(f"\t\t{rid} /* {p} */ = {{isa = PBXFileReference; lastKnownFileType = {ft}; name = \"{os.path.basename(p)}\"; path = \"{p}\"; sourceTree = \"<group>\"; }};")
w(f"\t\t{ID_PROD_APP} /* StormScope.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = StormScope.app; sourceTree = BUILT_PRODUCTS_DIR; }};")
w(f"\t\t{ID_PROD_WID} /* StormScopeWidgets.appex */ = {{isa = PBXFileReference; explicitFileType = \"wrapper.app-extension\"; includeInIndex = 0; path = StormScopeWidgets.appex; sourceTree = BUILT_PRODUCTS_DIR; }};")
w(f"\t\t{ID_PROD_TST} /* StormScopeTests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = StormScopeTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};")
w(f"\t\t{ID_PROD_UIT} /* StormScopeUITests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = StormScopeUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};")
w("/* End PBXFileReference section */")

# PBXFrameworksBuildPhase
w("\n/* Begin PBXFrameworksBuildPhase section */")
for fid in [ph_app_f, ph_wid_f, ph_tst_f, ph_uit_f]:
    w(f"\t\t{fid} /* Frameworks */ = {{ isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = ( ); runOnlyForDeploymentPostprocessing = 0; }};")
w("/* End PBXFrameworksBuildPhase section */")

# PBXGroup (flat root group referencing project-relative paths cleanly + Products)
w("\n/* Begin PBXGroup section */")
w(f"\t\t{ID_MAIN_GROUP} = {{")
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
for p, rid in sorted(all_refs.items()):
    w(f"\t\t\t\t{rid} /* {p} */,")
w(f"\t\t\t\t{ID_PRODUCTS_GROUP} /* Products */,")
w("\t\t\t);")
w("\t\t\tsourceTree = \"<group>\";")
w("\t\t};")
w(f"\t\t{ID_PRODUCTS_GROUP} /* Products */ = {{")
w("\t\t\tisa = PBXGroup;")
w("\t\t\tchildren = (")
w(f"\t\t\t\t{ID_PROD_APP} /* StormScope.app */,")
w(f"\t\t\t\t{ID_PROD_WID} /* StormScopeWidgets.appex */,")
w(f"\t\t\t\t{ID_PROD_TST} /* StormScopeTests.xctest */,")
w(f"\t\t\t\t{ID_PROD_UIT} /* StormScopeUITests.xctest */,")
w("\t\t\t);")
w("\t\t\tname = Products;")
w("\t\t\tsourceTree = \"<group>\";")
w("\t\t};")
w("/* End PBXGroup section */")

# PBXNativeTarget
w("\n/* Begin PBXNativeTarget section */")
def emit_target(tid, name, ptype, prod_ref, clid, phases, deps):
    w(f"\t\t{tid} /* {name} */ = {{")
    w("\t\t\tisa = PBXNativeTarget;")
    w(f"\t\t\tbuildConfigurationList = {clid};")
    w("\t\t\tbuildPhases = (")
    for ph in phases:
        w(f"\t\t\t\t{ph},")
    w("\t\t\t);")
    w("\t\t\tbuildRules = ( );")
    w("\t\t\tdependencies = (")
    for d in deps:
        w(f"\t\t\t\t{d},")
    w("\t\t\t);")
    w(f"\t\t\tname = {name};")
    w(f"\t\t\tproductName = {name};")
    w(f"\t\t\tproductReference = {prod_ref};")
    w(f"\t\t\tproductType = \"{ptype}\";")
    w("\t\t};")

emit_target(ID_TGT_APP, "StormScope", "com.apple.product-type.application", ID_PROD_APP, cl_app, [ph_app_s, ph_app_f, ph_app_r, ID_CP_EMBED_WID], [ID_DEP_WID])
emit_target(ID_TGT_WID, "StormScopeWidgets", "com.apple.product-type.app-extension", ID_PROD_WID, cl_wid, [ph_wid_s, ph_wid_f, ph_wid_r], [])
emit_target(ID_TGT_TST, "StormScopeTests", "com.apple.product-type.bundle.unit-test", ID_PROD_TST, cl_tst, [ph_tst_s, ph_tst_f, ph_tst_r], [ID_DEP_APP_TST])
emit_target(ID_TGT_UIT, "StormScopeUITests", "com.apple.product-type.bundle.ui-testing", ID_PROD_UIT, cl_uit, [ph_uit_s, ph_uit_f, ph_uit_r], [ID_DEP_APP_UIT])
w("/* End PBXNativeTarget section */")

# PBXProject
w("\n/* Begin PBXProject section */")
w(f"\t\t{ID_PROJECT} /* Project object */ = {{")
w("\t\t\tisa = PBXProject;")
w("\t\t\tattributes = { BuildIndependentTargetsInParallel = 1; LastSwiftUpdateCheck = 1600; LastUpgradeCheck = 1600; };")
w(f"\t\t\tbuildConfigurationList = {ID_PROJ_CFG_LIST};")
w("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
w("\t\t\tdevelopmentRegion = en;")
w("\t\t\thasScannedForEncodings = 0;")
w("\t\t\tknownRegions = ( en, Base, );")
w(f"\t\t\tmainGroup = {ID_MAIN_GROUP};")
w(f"\t\t\tproductRefGroup = {ID_PRODUCTS_GROUP};")
w("\t\t\tprojectDirPath = \"\";")
w("\t\t\tprojectRoot = \"\";")
w(f"\t\t\ttargets = ( {ID_TGT_APP}, {ID_TGT_WID}, {ID_TGT_TST}, {ID_TGT_UIT}, );")
w("\t\t};")
w("/* End PBXProject section */")

# Resources & Sources phases
w("\n/* Begin PBXResourcesBuildPhase section */")
for rid, items in [(ph_app_r, bf_app_res), (ph_wid_r, bf_wid_res), (ph_tst_r, bf_tst_res), (ph_uit_r, [])]:
    w(f"\t\t{rid} /* Resources */ = {{ isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (")
    for p, bfid in items:
        w(f"\t\t\t{bfid} /* {os.path.basename(p)} */,")
    w("\t\t); runOnlyForDeploymentPostprocessing = 0; };")
w("/* End PBXResourcesBuildPhase section */")

w("\n/* Begin PBXSourcesBuildPhase section */")
for sid, items in [(ph_app_s, bf_app_src), (ph_wid_s, bf_wid_src), (ph_tst_s, bf_tst_src), (ph_uit_s, bf_uit_src)]:
    w(f"\t\t{sid} /* Sources */ = {{ isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (")
    for p, bfid in items:
        w(f"\t\t\t{bfid} /* {os.path.basename(p)} */,")
    w("\t\t); runOnlyForDeploymentPostprocessing = 0; };")
w("/* End PBXSourcesBuildPhase section */")

# PBXTargetDependency
w("\n/* Begin PBXTargetDependency section */")
for did, tgt, proxy in [(ID_DEP_WID, ID_TGT_WID, ID_PROXY_WID), (ID_DEP_APP_TST, ID_TGT_APP, ID_PROXY_APP_TST), (ID_DEP_APP_UIT, ID_TGT_APP, ID_PROXY_APP_UIT)]:
    w(f"\t\t{did} = {{ isa = PBXTargetDependency; target = {tgt}; targetProxy = {proxy}; }};")
w("/* End PBXTargetDependency section */")

# XCBuildConfiguration
w("\n/* Begin XCBuildConfiguration section */")
def emit_cfg(cid, name, settings):
    w(f"\t\t{cid} /* {name} */ = {{ isa = XCBuildConfiguration; buildSettings = {{")
    for k, v in settings.items():
        w(f"\t\t\t{k} = {v};")
    w(f"\t\t}}; name = {name}; }};")

base_common = {
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
    "SWIFT_VERSION": "5.10",
    "TARGETED_DEVICE_FAMILY": "\"1,2\"",
    "MARKETING_VERSION": "1.0.0",
    "CURRENT_PROJECT_VERSION": "1",
    "CODE_SIGN_STYLE": "Automatic",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "SDKROOT": "iphoneos",
}
emit_cfg(ID_PROJ_DBG, "Debug", {**base_common, "SWIFT_OPTIMIZATION_LEVEL": "\"-Onone\"", "ENABLE_TESTABILITY": "YES", "DEBUG_INFORMATION_FORMAT": "dwarf"})
emit_cfg(ID_PROJ_REL, "Release", {**base_common, "SWIFT_OPTIMIZATION_LEVEL": "\"-O\"", "SWIFT_COMPILATION_MODE": "wholemodule"})

app_s = {
    "PRODUCT_BUNDLE_IDENTIFIER": "com.stormscope.app",
    "PRODUCT_NAME": "\"$(TARGET_NAME)\"",
    "INFOPLIST_FILE": "Resources/Info.plist",
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "LD_RUNPATH_SEARCH_PATHS": "\"$(inherited) @executable_path/Frameworks\"",
}
emit_cfg(c_app_d, "Debug", app_s)
emit_cfg(c_app_r, "Release", app_s)

wid_s = {
    "PRODUCT_BUNDLE_IDENTIFIER": "com.stormscope.app.widgets",
    "PRODUCT_NAME": "\"$(TARGET_NAME)\"",
    "INFOPLIST_FILE": "Resources/WidgetInfo.plist",
    "SKIP_INSTALL": "YES",
    "LD_RUNPATH_SEARCH_PATHS": "\"$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks\"",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "\"$(inherited) STORMSCOPE_WIDGET_EXTENSION\"",
}
emit_cfg(c_wid_d, "Debug", wid_s)
emit_cfg(c_wid_r, "Release", wid_s)

tst_s = {
    "PRODUCT_BUNDLE_IDENTIFIER": "com.stormscope.app.tests",
    "PRODUCT_NAME": "\"$(TARGET_NAME)\"",
    "GENERATE_INFOPLIST_FILE": "YES",
    "BUNDLE_LOADER": "\"$(TEST_HOST)\"",
    "TEST_HOST": "\"$(BUILT_PRODUCTS_DIR)/StormScope.app/$(BUNDLE_EXECUTABLE_NAME)\"",
}
emit_cfg(c_tst_d, "Debug", tst_s)
emit_cfg(c_tst_r, "Release", tst_s)

uit_s = {
    "PRODUCT_BUNDLE_IDENTIFIER": "com.stormscope.app.uitests",
    "PRODUCT_NAME": "\"$(TARGET_NAME)\"",
    "GENERATE_INFOPLIST_FILE": "YES",
    "TEST_TARGET_NAME": "StormScope",
}
emit_cfg(c_uit_d, "Debug", uit_s)
emit_cfg(c_uit_r, "Release", uit_s)
w("/* End XCBuildConfiguration section */")

# XCConfigurationList
w("\n/* Begin XCConfigurationList section */")
for clid, d, r in [(ID_PROJ_CFG_LIST, ID_PROJ_DBG, ID_PROJ_REL), (cl_app, c_app_d, c_app_r), (cl_wid, c_wid_d, c_wid_r), (cl_tst, c_tst_d, c_tst_r), (cl_uit, c_uit_d, c_uit_r)]:
    w(f"\t\t{clid} = {{ isa = XCConfigurationList; buildConfigurations = ( {d}, {r}, ); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }};")
w("/* End XCConfigurationList section */")

w("\t};")
w(f"\trootObject = {ID_PROJECT} /* Project object */;")
w("}")

(PROJ_DIR / "project.pbxproj").write_text("\n".join(lines) + "\n", encoding="utf-8")

# Shared Scheme
scheme_xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ID_TGT_APP}" BuildableName="StormScope.app" BlueprintName="StormScope" ReferencedContainer="container:StormScope.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES" codeCoverageEnabled="YES">
      <Testables>
         <TestableReference skipped="NO">
            <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ID_TGT_TST}" BuildableName="StormScopeTests.xctest" BlueprintName="StormScopeTests" ReferencedContainer="container:StormScope.xcodeproj"/>
         </TestableReference>
         <TestableReference skipped="NO">
            <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ID_TGT_UIT}" BuildableName="StormScopeUITests.xctest" BlueprintName="StormScopeUITests" ReferencedContainer="container:StormScope.xcodeproj"/>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ID_TGT_APP}" BuildableName="StormScope.app" BlueprintName="StormScope" ReferencedContainer="container:StormScope.xcodeproj"/>
      </BuildableProductRunnable>
   </LaunchAction>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
"""
(SCHEME_DIR / "StormScope.xcscheme").write_text(scheme_xml, encoding="utf-8")
print(f"Generated project.pbxproj ({len(app_swift)} app Swift files, {len(widget_swift)} widget Swift files, {len(test_swift)} test files, {len(uitest_swift)} UI test files)")
