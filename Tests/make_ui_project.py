import json, subprocess, pathlib

# Never modify the shipping project. ui.sh creates an isolated test copy.
if not pathlib.Path("GridUITests.swift").is_file() or pathlib.Path(".git").exists():
    raise SystemExit("Run Tests/ui.sh to generate a disposable UI project")
f = "TesseraGrid.xcodeproj/project.pbxproj"
p = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", f]))
o = p["objects"]


def k(i):
    return "C%023d" % i


def obj(i, isa, **kw):
    o[k(i)] = dict(isa=isa, **kw)


proj = o[p["rootObject"]]
app = proj["targets"][0]
proj["targets"].append(k(1))
name = "GridUITests"
obj(
    1,
    "PBXNativeTarget",
    name=name,
    productName=name,
    productType="com.apple.product-type.bundle.ui-testing",
    productReference=k(2),
    buildConfigurationList=k(3),
    buildPhases=[k(4)],
    dependencies=[k(5)],
    buildRules=[],
)
obj(
    2,
    "PBXFileReference",
    path=name + ".xctest",
    explicitFileType="wrapper.cfbundle",
    sourceTree="BUILT_PRODUCTS_DIR",
)
obj(
    3,
    "XCConfigurationList",
    buildConfigurations=[k(6), k(7)],
    defaultConfigurationName="Release",
    defaultConfigurationIsVisible="0",
)
obj(
    4,
    "PBXSourcesBuildPhase",
    files=[k(8)],
    buildActionMask="2147483647",
    runOnlyForDeploymentPostprocessing="0",
)
obj(5, "PBXTargetDependency", target=app)
for i, c in enumerate(["Debug", "Release"], 6):
    obj(
        i,
        "XCBuildConfiguration",
        name=c,
        buildSettings=dict(
            PRODUCT_NAME=name,
            PRODUCT_BUNDLE_IDENTIFIER="com.jamestemple.GridUITests",
            SWIFT_VERSION="5.0",
            GENERATE_INFOPLIST_FILE="YES",
            TEST_TARGET_NAME="TesseraGrid",
            IPHONEOS_DEPLOYMENT_TARGET="17.0",
            SDKROOT="iphoneos",
            TARGETED_DEVICE_FAMILY="1,2",
        ),
    )
obj(8, "PBXBuildFile", fileRef=k(9))
obj(
    9,
    "PBXFileReference",
    path=name + ".swift",
    lastKnownFileType="sourcecode.swift",
    sourceTree="<group>",
)
o[proj["mainGroup"]]["children"].append(k(9))
o[proj["productRefGroup"]]["children"].append(k(2))
proj["attributes"].setdefault("TargetAttributes", {})[k(1)] = {"TestTargetID": app}
open(f, "w").write(json.dumps(p))
