// Xcode export.
//
// This is the constraint the whole project is organised around: what the user
// edits is exactly what ships, and the zip must open and build in real Xcode
// with no modification. So:
//
//   - the .pbxproj is a STATIC template with three substitutions, never
//     generated per export. It uses Xcode 16 file-system-synchronized folder
//     groups, so the project references the MyApp/ directory and picks up any
//     .swift inside it automatically. File count stops mattering.
//   - the Swift source is copied verbatim. Not reformatted, not stripped.
//     `import SwiftUI` resolves to Apple's SwiftUI on iOS and to our shim on
//     wasm; that is the entire premise, and rewriting the source here would
//     quietly break it.
//
// No DOM APIs in this file: Tools/verify-export.mjs runs it under Node and
// actually builds the result with xcodebuild.

export interface ExportOptions {
  /** Xcode product and scheme name. Also the folder name inside the zip. */
  productName: string;
  bundleIdentifier: string;
  deploymentTarget: string;
  /** The user's ContentView.swift, verbatim. */
  source: string;
}

const PBXPROJ = `// !$*UTF8*$!
{
	archiveVersion = 1;
	classes = {
	};
	objectVersion = 77;
	objects = {

/* Begin PBXFileSystemSynchronizedRootGroup section */
		AA0000000000000000000001 /* __PRODUCT__ */ = {
			isa = PBXFileSystemSynchronizedRootGroup;
			path = __PRODUCT__;
			sourceTree = "<group>";
		};
/* End PBXFileSystemSynchronizedRootGroup section */

/* Begin PBXFrameworksBuildPhase section */
		AA0000000000000000000010 /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		AA0000000000000000000020 = {
			isa = PBXGroup;
			children = (
				AA0000000000000000000001 /* __PRODUCT__ */,
				AA0000000000000000000021 /* Products */,
			);
			sourceTree = "<group>";
		};
		AA0000000000000000000021 /* Products */ = {
			isa = PBXGroup;
			children = (
				AA0000000000000000000030 /* __PRODUCT__.app */,
			);
			name = Products;
			sourceTree = "<group>";
		};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		AA0000000000000000000040 /* __PRODUCT__ */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = AA0000000000000000000050 /* Build configuration list for PBXNativeTarget "__PRODUCT__" */;
			buildPhases = (
				AA0000000000000000000011 /* Sources */,
				AA0000000000000000000010 /* Frameworks */,
				AA0000000000000000000012 /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				AA0000000000000000000001 /* __PRODUCT__ */,
			);
			name = __PRODUCT__;
			productName = __PRODUCT__;
			productReference = AA0000000000000000000030 /* __PRODUCT__.app */;
			productType = "com.apple.product-type.application";
		};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		AA0000000000000000000060 /* Project object */ = {
			isa = PBXProject;
			attributes = {
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
				TargetAttributes = {
					AA0000000000000000000040 = {
						CreatedOnToolsVersion = 16.0;
					};
				};
			};
			buildConfigurationList = AA0000000000000000000061 /* Build configuration list for PBXProject "__PRODUCT__" */;
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = AA0000000000000000000020;
			minimizedProjectReferenceProxies = 1;
			preferredProjectObjectVersion = 77;
			productRefGroup = AA0000000000000000000021 /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				AA0000000000000000000040 /* __PRODUCT__ */,
			);
		};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		AA0000000000000000000012 /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		AA0000000000000000000011 /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		AA0000000000000000000070 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				GCC_NO_COMMON_BLOCKS = YES;
				IPHONEOS_DEPLOYMENT_TARGET = __DEPLOYMENT_TARGET__;
				SDKROOT = iphoneos;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_VERSION = 6.0;
			};
			name = Debug;
		};
		AA0000000000000000000071 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				GCC_NO_COMMON_BLOCKS = YES;
				IPHONEOS_DEPLOYMENT_TARGET = __DEPLOYMENT_TARGET__;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_VERSION = 6.0;
				VALIDATE_PRODUCT = YES;
			};
			name = Release;
		};
		AA0000000000000000000080 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "__BUNDLE_ID__";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = "1,2";
			};
			name = Debug;
		};
		AA0000000000000000000081 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "__BUNDLE_ID__";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = "1,2";
			};
			name = Release;
		};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		AA0000000000000000000061 /* Build configuration list for PBXProject "__PRODUCT__" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				AA0000000000000000000070 /* Debug */,
				AA0000000000000000000071 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		AA0000000000000000000050 /* Build configuration list for PBXNativeTarget "__PRODUCT__" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				AA0000000000000000000080 /* Debug */,
				AA0000000000000000000081 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
/* End XCConfigurationList section */
	};
	rootObject = AA0000000000000000000060 /* Project object */;
}
`;

const SCHEME = `<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "AA0000000000000000000040"
               BuildableName = "__PRODUCT__.app"
               BlueprintName = "__PRODUCT__"
               ReferencedContainer = "container:__PRODUCT__.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "AA0000000000000000000040"
            BuildableName = "__PRODUCT__.app"
            BlueprintName = "__PRODUCT__"
            ReferencedContainer = "container:__PRODUCT__.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
</Scheme>
`;

const APP_ENTRY = (product: string) => `import SwiftUI

@main
struct ${product}App: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
`;

const README = (o: ExportOptions) => `# ${o.productName}

Exported from the SwiftUI/wasm playground.

    open ${o.productName}.xcodeproj

The Swift in \`${o.productName}/\` is byte-identical to what you saw in the
preview. Nothing was rewritten on the way out: \`import SwiftUI\` resolves to
Apple's SwiftUI here and to the wasm shim in the browser, which is why the same
file works in both places.

The project uses Xcode 16 file-system-synchronized folder groups, so it picks up
any \`.swift\` you drop into \`${o.productName}/\` without a project-file edit.

Deployment target: iOS ${o.deploymentTarget}. Bundle identifier:
\`${o.bundleIdentifier}\` -- change it in the target's Signing & Capabilities
before you run on a device.

## What the preview could not show you

The browser preview implements a subset of SwiftUI, and anything outside it is a
compile error rather than a silent no-op. But some things only exist on device:
third-party SDKs (Firebase, RevenueCat and friends are ObjC/C++ or binary
xcframeworks and never compile to wasm), so paywalls, auth and analytics are
exactly the flows the preview cannot exercise. Test those here.
`;

const CONTENTS_JSON = `{
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
`;

const APPICON_JSON = `{
  "images" : [
    {
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
`;

const ACCENT_JSON = `{
  "colors" : [
    {
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
`;

export interface ZipEntry { path: string; data: Uint8Array }

/** The exact file tree that goes into the zip. Exposed so it can be asserted. */
export function projectFiles(opts: ExportOptions): ZipEntry[] {
  const { productName: p } = opts;
  const subst = (s: string) =>
    s.replaceAll('__PRODUCT__', p)
     .replaceAll('__BUNDLE_ID__', opts.bundleIdentifier)
     .replaceAll('__DEPLOYMENT_TARGET__', opts.deploymentTarget);
  const enc = new TextEncoder();
  const f = (path: string, text: string): ZipEntry => ({ path, data: enc.encode(text) });

  return [
    f(`${p}/${p}.xcodeproj/project.pbxproj`, subst(PBXPROJ)),
    f(`${p}/${p}.xcodeproj/xcshareddata/xcschemes/${p}.xcscheme`, subst(SCHEME)),
    f(`${p}/${p}/${p}App.swift`, APP_ENTRY(p)),
    f(`${p}/${p}/ContentView.swift`, opts.source),
    f(`${p}/${p}/Assets.xcassets/Contents.json`, CONTENTS_JSON),
    f(`${p}/${p}/Assets.xcassets/AppIcon.appiconset/Contents.json`, APPICON_JSON),
    f(`${p}/${p}/Assets.xcassets/AccentColor.colorset/Contents.json`, ACCENT_JSON),
    f(`${p}/README.md`, README(opts)),
  ];
}

// MARK: - Zip writer
//
// Store-only (no compression). The payload is a few KB of text, so deflate
// would buy nothing and CompressionStream is async and not universal. Written
// by hand to avoid a dependency in the browser bundle.

const CRC_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[i] = c >>> 0;
  }
  return t;
})();

function crc32(bytes: Uint8Array): number {
  let c = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) c = CRC_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

export function zip(entries: ZipEntry[]): Uint8Array {
  const enc = new TextEncoder();
  const locals: Uint8Array[] = [];
  const centrals: Uint8Array[] = [];
  let offset = 0;

  for (const e of entries) {
    const name = enc.encode(e.path);
    const crc = crc32(e.data);
    const size = e.data.length;

    const local = new Uint8Array(30 + name.length);
    const lv = new DataView(local.buffer);
    lv.setUint32(0, 0x04034b50, true);   // local file header signature
    lv.setUint16(4, 20, true);           // version needed
    lv.setUint16(6, 0x0800, true);       // UTF-8 filename flag
    lv.setUint16(8, 0, true);            // method: store
    lv.setUint16(10, 0, true);           // mod time
    lv.setUint16(12, 0x21, true);        // mod date: 1996-01-01, fixed for reproducibility
    lv.setUint32(14, crc, true);
    lv.setUint32(18, size, true);
    lv.setUint32(22, size, true);
    lv.setUint16(26, name.length, true);
    lv.setUint16(28, 0, true);
    local.set(name, 30);

    const central = new Uint8Array(46 + name.length);
    const cv = new DataView(central.buffer);
    cv.setUint32(0, 0x02014b50, true);   // central directory header signature
    cv.setUint16(4, 20, true);           // version made by
    cv.setUint16(6, 20, true);           // version needed
    cv.setUint16(8, 0x0800, true);
    cv.setUint16(10, 0, true);
    cv.setUint16(12, 0, true);
    cv.setUint16(14, 0x21, true);
    cv.setUint32(16, crc, true);
    cv.setUint32(20, size, true);
    cv.setUint32(24, size, true);
    cv.setUint16(28, name.length, true);
    cv.setUint32(38, 0o100644 << 16, true); // external attrs: regular file, 0644
    cv.setUint32(42, offset, true);
    central.set(name, 46);

    locals.push(local, e.data);
    centrals.push(central);
    offset += local.length + size;
  }

  const centralSize = centrals.reduce((a, b) => a + b.length, 0);
  const end = new Uint8Array(22);
  const ev = new DataView(end.buffer);
  ev.setUint32(0, 0x06054b50, true);     // end of central directory signature
  ev.setUint16(8, entries.length, true);
  ev.setUint16(10, entries.length, true);
  ev.setUint32(12, centralSize, true);
  ev.setUint32(16, offset, true);

  const parts = [...locals, ...centrals, end];
  const total = parts.reduce((a, p) => a + p.length, 0);
  const out = new Uint8Array(total);
  let at = 0;
  for (const p of parts) { out.set(p, at); at += p.length; }
  return out;
}

/** Turn a template or user-chosen name into a valid Xcode product name. */
export function sanitizeProductName(raw: string): string {
  const cleaned = raw.replace(/[^A-Za-z0-9]/g, '');
  const named = cleaned.length ? cleaned : 'MyApp';
  return /^[0-9]/.test(named) ? `App${named}` : named;
}

export function exportProject(opts: Partial<ExportOptions> & { source: string; productName: string }): Uint8Array {
  const productName = sanitizeProductName(opts.productName);
  const full: ExportOptions = {
    productName,
    bundleIdentifier: opts.bundleIdentifier ?? `com.example.${productName.toLowerCase()}`,
    deploymentTarget: opts.deploymentTarget ?? '17.0',
    source: opts.source,
  };
  return zip(projectFiles(full));
}
