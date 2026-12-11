#!/usr/bin/env python3
"""Generate clean, deterministic ZalvikVoiceiOS.xcodeproj supporting iOS & iPadOS Simulator/Device builds."""
from __future__ import annotations

import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
IOS_ROOT = ROOT / "platforms" / "ios" / "ZalvikVoiceiOS"
PROJ_DIR = IOS_ROOT / "ZalvikVoiceiOS.xcodeproj"
SRC_DIR = IOS_ROOT / "ZalvikVoiceiOS"
ASSETS_DIR = SRC_DIR / "Assets.xcassets"

# Sync AppIcon.appiconset from master branding tree
icon_src = ROOT / "assets" / "branding" / "ios" / "AppIcon.appiconset"
icon_dst = ASSETS_DIR / "AppIcon.appiconset"
if icon_src.exists():
    if icon_dst.exists():
        shutil.rmtree(icon_dst)
    shutil.copytree(icon_src, icon_dst)

PROJ_DIR.mkdir(parents=True, exist_ok=True)
(PROJ_DIR / "xcshareddata" / "xcschemes").mkdir(parents=True, exist_ok=True)

PBXPROJ = """// !$*UTF8*$!
{
\tarchiveVersion = 1;
\tclasses = {
\t};
\tobjectVersion = 56;
\tobjects = {

/* Begin PBXBuildFile section */
\t\tAA0000010000000000000001 /* ZalvikVoiceiOSApp.swift in Sources */ = {isa = PBXBuildFile; fileRef = BB0000010000000000000001 /* ZalvikVoiceiOSApp.swift */; };
\t\tAA0000020000000000000001 /* MobileEngineService.swift in Sources */ = {isa = PBXBuildFile; fileRef = BB0000020000000000000001 /* MobileEngineService.swift */; };
\t\tAA0000030000000000000001 /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = BB0000030000000000000001 /* Assets.xcassets */; };
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
\t\tBB0000010000000000000001 /* ZalvikVoiceiOSApp.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = ZalvikVoiceiOSApp.swift; sourceTree = "<group>"; };
\t\tBB0000020000000000000001 /* MobileEngineService.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = MobileEngineService.swift; sourceTree = "<group>"; };
\t\tBB0000030000000000000001 /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; };
\t\tBB0000040000000000000001 /* ZalvikVoiceiOS.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ZalvikVoiceiOS.app; sourceTree = BUILT_PRODUCTS_DIR; };
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
\t\tCC0000010000000000000001 /* Frameworks */ = {
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
\t\tDD0000010000000000000001 = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\tDD0000020000000000000001 /* ZalvikVoiceiOS */,
\t\t\t\tDD0000030000000000000001 /* Products */,
\t\t\t);
\t\t\tsourceTree = "<group>";
\t\t};
\t\tDD0000020000000000000001 /* ZalvikVoiceiOS */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\tBB0000010000000000000001 /* ZalvikVoiceiOSApp.swift */,
\t\t\t\tBB0000020000000000000001 /* MobileEngineService.swift */,
\t\t\t\tBB0000030000000000000001 /* Assets.xcassets */,
\t\t\t);
\t\t\tpath = ZalvikVoiceiOS;
\t\t\tsourceTree = "<group>";
\t\t};
\t\tDD0000030000000000000001 /* Products */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\tBB0000040000000000000001 /* ZalvikVoiceiOS.app */,
\t\t\t);
\t\t\tname = Products;
\t\t\tsourceTree = "<group>";
\t\t};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
\t\tEE0000010000000000000001 /* ZalvikVoiceiOS */ = {
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = FF0000010000000000000001 /* Build configuration list for PBXNativeTarget "ZalvikVoiceiOS" */;
\t\t\tbuildPhases = (
\t\t\t\t110000010000000000000001 /* Sources */,
\t\t\t\tCC0000010000000000000001 /* Frameworks */,
\t\t\t\t220000010000000000000001 /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = ZalvikVoiceiOS;
\t\t\tproductName = ZalvikVoiceiOS;
\t\t\tproductReference = BB0000040000000000000001 /* ZalvikVoiceiOS.app */;
\t\t\tproductType = "com.apple.product-type.application";
\t\t};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
\t\t330000010000000000000001 /* Project object */ = {
\t\t\tisa = PBXProject;
\t\t\tattributes = {
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 1600;
\t\t\t\tLastUpgradeCheck = 1600;
\t\t\t};
\t\t\tbuildConfigurationList = FF0000020000000000000001 /* Build configuration list for PBXProject "ZalvikVoiceiOS" */;
\t\t\tcompatibilityVersion = "Xcode 14.0";
\t\t\tdevelopmentRegion = en;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (
\t\t\t\ten,
\t\t\t\tBase,
\t\t\t);
\t\t\tmainGroup = DD0000010000000000000001;
\t\t\tproductRefGroup = DD0000030000000000000001 /* Products */;
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (
\t\t\t\tEE0000010000000000000001 /* ZalvikVoiceiOS */,
\t\t\t);
\t\t};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
\t\t220000010000000000000001 /* Resources */ = {
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\tAA0000030000000000000001 /* Assets.xcassets in Resources */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
\t\t110000010000000000000001 /* Sources */ = {
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\tAA0000010000000000000001 /* ZalvikVoiceiOSApp.swift in Sources */,
\t\t\t\tAA0000020000000000000001 /* MobileEngineService.swift in Sources */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
\t\t440000010000000000000001 /* Debug */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tMTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t};
\t\t\tname = Debug;
\t\t};
\t\t440000020000000000000001 /* Release */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t};
\t\t\tname = Release;
\t\t};
\t\t440000030000000000000001 /* Debug */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tGENERATE_INFOPLIST_FILE = YES;
\t\t\t\tINFOPLIST_KEY_CFBundleDisplayName = "Zalvik Voice";
\t\t\t\tINFOPLIST_KEY_NSMicrophoneUsageDescription = "Zalvik Voice records audio locally for voice references and offline speech.";
\t\t\t\tINFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
\t\t\t\tINFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;
\t\t\t\tINFOPLIST_KEY_UILaunchScreen_Generation = YES;
\t\t\t\tINFOPLIST_KEY_UISupportedInterfaceOrientations = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
\t\t\t\tINFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
\t\t\t\tMARKETING_VERSION = 1.0.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.zalvik.voice.ios;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t};
\t\t\tname = Debug;
\t\t};
\t\t440000040000000000000001 /* Release */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {
\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tGENERATE_INFOPLIST_FILE = YES;
\t\t\t\tINFOPLIST_KEY_CFBundleDisplayName = "Zalvik Voice";
\t\t\t\tINFOPLIST_KEY_NSMicrophoneUsageDescription = "Zalvik Voice records audio locally for voice references and offline speech.";
\t\t\t\tINFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
\t\t\t\tINFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;
\t\t\t\tINFOPLIST_KEY_UILaunchScreen_Generation = YES;
\t\t\t\tINFOPLIST_KEY_UISupportedInterfaceOrientations = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
\t\t\t\tINFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
\t\t\t\tMARKETING_VERSION = 1.0.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.zalvik.voice.ios;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t};
\t\t\tname = Release;
\t\t};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
\t\tFF0000010000000000000001 /* Build configuration list for PBXNativeTarget "ZalvikVoiceiOS" */ = {
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t440000030000000000000001 /* Debug */,
\t\t\t\t440000040000000000000001 /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t};
\t\tFF0000020000000000000001 /* Build configuration list for PBXProject "ZalvikVoiceiOS" */ = {
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t440000010000000000000001 /* Debug */,
\t\t\t\t440000020000000000000001 /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t};
/* End XCConfigurationList section */
\t};
\trootObject = 330000010000000000000001 /* Project object */;
}
"""

XCSCHEME = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="EE0000010000000000000001" BuildableName="ZalvikVoiceiOS.app" BlueprintName="ZalvikVoiceiOS" ReferencedContainer="container:ZalvikVoiceiOS.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="EE0000010000000000000001" BuildableName="ZalvikVoiceiOS.app" BlueprintName="ZalvikVoiceiOS" ReferencedContainer="container:ZalvikVoiceiOS.xcodeproj"/>
      </BuildableProductRunnable>
   </LaunchAction>
</Scheme>
"""

(PROJ_DIR / "project.pbxproj").write_text(PBXPROJ)
(PROJ_DIR / "xcshareddata" / "xcschemes" / "ZalvikVoiceiOS.xcscheme").write_text(XCSCHEME)
print(f"Generated Xcode project at {PROJ_DIR}")
