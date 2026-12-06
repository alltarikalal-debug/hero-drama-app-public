/// The version this build reports when the platform cannot tell us.
///
/// The live value comes from package_info_plus, which is the real answer on a
/// device. This is the fallback for a stripped build or a test harness with no
/// package metadata, and it used to be the literal '1.0.4' in the About block,
/// four releases stale. Keep it equal to pubspec.yaml's version line:
/// test/app_version_test.dart fails when they drift, so a version bump has to
/// touch this file too.
const String kAppVersionFallback = '1.1.17+43';
