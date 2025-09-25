import 'dart:io';

import 'package:collection/collection.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;

import 'android_environment.dart';
import 'cargo.dart';
import 'environment.dart';
import 'options.dart';
import 'rustup.dart';
import 'target.dart';
import 'util.dart';
import 'workspace.dart';

final _log = Logger('builder');

enum BuildConfiguration {
  debug,
  release,
  profile,
}

extension on BuildConfiguration {
  bool get isDebug => this == BuildConfiguration.debug;
  String get rustName => switch (this) {
        BuildConfiguration.debug => 'debug',
        BuildConfiguration.release => 'release',
        BuildConfiguration.profile => 'release',
      };
}

class BuildException implements Exception {
  final String message;

  BuildException(this.message);

  @override
  String toString() {
    return 'BuildException: $message';
  }
}

class BuildEnvironment {
  final BuildConfiguration configuration;
  final CargokitCrateOptions crateOptions;
  final String targetTempDir;
  final String manifestDir;
  final CrateInfo crateInfo;

  final bool isAndroid;
  final String? androidSdkPath;
  final String? androidNdkVersion;
  final int? androidMinSdkVersion;
  final String? javaHome;

  final String? glibcVersion;

  BuildEnvironment({
    required this.configuration,
    required this.crateOptions,
    required this.targetTempDir,
    required this.manifestDir,
    required this.crateInfo,
    required this.isAndroid,
    this.androidSdkPath,
    this.androidNdkVersion,
    this.androidMinSdkVersion,
    this.javaHome,
    this.glibcVersion,
  });

  static BuildConfiguration parseBuildConfiguration(String value) {
    // XCode configuration adds the flavor to configuration name.
    final firstSegment = value.split('-').first;
    final buildConfiguration = BuildConfiguration.values.firstWhereOrNull(
      (e) => e.name == firstSegment,
    );
    if (buildConfiguration == null) {
      _log.warning('Unknown build configuraiton $value, will assume release');
      return BuildConfiguration.release;
    }
    return buildConfiguration;
  }

  static BuildEnvironment fromEnvironment({
    required bool isAndroid,
  }) {
    final buildConfiguration =
        parseBuildConfiguration(Environment.configuration);
    final manifestDir = Environment.manifestDir;
    
    // Check if this is a workspace selective build
    final projectConfig = ProjectWorkspaceConfig.load();
    String actualManifestDir = manifestDir;
    
    if (projectConfig != null) {
      actualManifestDir = _setupSelectiveWorkspace(projectConfig, manifestDir);
    }
    
    final crateOptions = CargokitCrateOptions.load(
      manifestDir: actualManifestDir,
    );
    final crateInfo = CrateInfo.load(actualManifestDir);
    return BuildEnvironment(
      configuration: buildConfiguration,
      crateOptions: crateOptions,
      targetTempDir: Environment.targetTempDir,
      manifestDir: actualManifestDir,
      crateInfo: crateInfo,
      isAndroid: isAndroid,
      androidSdkPath: isAndroid ? Environment.sdkPath : null,
      androidNdkVersion: isAndroid ? Environment.ndkVersion : null,
      androidMinSdkVersion:
          isAndroid ? int.parse(Environment.minSdkVersion) : null,
      javaHome: isAndroid ? Environment.javaHome : null,
    );
  }

  /// Sets up a filtered workspace based on selective options
  /// Returns the path to the filtered workspace manifest directory
  static String _setupSelectiveWorkspace(
    ProjectWorkspaceConfig projectConfig,
    String manifestDir,
  ) {
    try {
      final workspace = Workspace.load(projectConfig.workspacePath);
      final includedCrates = workspace.resolveIncludedCrates(projectConfig);
      
      _log.info('Building selective workspace with crates: ${includedCrates.join(', ')}');
      
      // Create filtered workspace in temp directory
      final tempWorkspaceDir = Directory(path.join(
        Environment.targetTempDir,
        'selective_workspace',
      ));
      tempWorkspaceDir.createSync(recursive: true);
      
      // Generate filtered Cargo.toml
      final filteredManifest = workspace.generateFilteredManifest(includedCrates);
      final manifestFile = File(path.join(tempWorkspaceDir.path, 'Cargo.toml'));
      manifestFile.writeAsStringSync(filteredManifest);
      
      // Copy cargokit.yaml from the original location if it exists
      final originalCargokitConfig = File(path.join(manifestDir, 'cargokit.yaml'));
      if (originalCargokitConfig.existsSync()) {
        final newCargokitConfig = File(path.join(tempWorkspaceDir.path, 'cargokit.yaml'));
        originalCargokitConfig.copySync(newCargokitConfig.path);
      }
      
      return tempWorkspaceDir.path;
    } catch (e) {
      _log.warning('Failed to setup selective workspace: $e');
      _log.info('Falling back to regular build');
      return manifestDir;
    }
  }
}

class RustBuilder {
  final Target target;
  final BuildEnvironment environment;

  RustBuilder({
    required this.target,
    required this.environment,
  });

  void prepare(
    Rustup rustup,
  ) {
    final toolchain = _toolchain;
    if (rustup.installedTargets(toolchain) == null) {
      rustup.installToolchain(toolchain);
    }
    if (toolchain == 'nightly') {
      rustup.installRustSrcForNightly();
    }
    if (!rustup.installedTargets(toolchain)!.contains(target.rust)) {
      rustup.installTarget(target.rust, toolchain: toolchain);
    }
    if (environment.glibcVersion != null) {
      rustup.installZigBuild(toolchain);
    }
  }

  CargoBuildOptions? get _buildOptions =>
      environment.crateOptions.cargo[environment.configuration];

  String get _toolchain => _buildOptions?.toolchain.name ?? 'stable';

  /// Returns the path of directory containing build artifacts.
  Future<String> build() async {
    final extraArgs = _buildOptions?.flags ?? [];
    final manifestPath = path.join(environment.manifestDir, 'Cargo.toml');
    
    // Check if this is a workspace build by looking for workspace config
    final isWorkspaceBuild = _isWorkspaceBuild();
    
    final buildArgs = [
      'run',
      _toolchain,
      'cargo',
      (target.android == null && environment.glibcVersion != null)
          ? 'zigbuild'
          : 'build',
      ...extraArgs,
      '--manifest-path',
      manifestPath,
    ];
    
    // For non-workspace builds, specify the package name
    if (!isWorkspaceBuild) {
      buildArgs.addAll(['-p', environment.crateInfo.packageName]);
    }
    
    buildArgs.addAll([
      if (!environment.configuration.isDebug) '--release',
      '--target',
      target.rust +
          ((target.android == null && environment.glibcVersion != null)
              ? '.${environment.glibcVersion!}'
              : ""),
      '--target-dir',
      environment.targetTempDir,
    ]);
    
    runCommand(
      'rustup',
      buildArgs,
      environment: await _buildEnvironment(),
    );
    return path.join(
      environment.targetTempDir,
      target.rust,
      environment.configuration.rustName,
    );
  }

  /// Checks if this is a workspace build by examining the manifest
  bool _isWorkspaceBuild() {
    try {
      final manifestFile = File(path.join(environment.manifestDir, 'Cargo.toml'));
      if (!manifestFile.existsSync()) {
        return false;
      }
      
      final content = manifestFile.readAsStringSync();
      return content.contains('[workspace]');
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, String>> _buildEnvironment() async {
    if (target.android == null) {
      return {};
    } else {
      final sdkPath = environment.androidSdkPath;
      final ndkVersion = environment.androidNdkVersion;
      final minSdkVersion = environment.androidMinSdkVersion;
      if (sdkPath == null) {
        throw BuildException('androidSdkPath is not set');
      }
      if (ndkVersion == null) {
        throw BuildException('androidNdkVersion is not set');
      }
      if (minSdkVersion == null) {
        throw BuildException('androidMinSdkVersion is not set');
      }
      final env = AndroidEnvironment(
        sdkPath: sdkPath,
        ndkVersion: ndkVersion,
        minSdkVersion: minSdkVersion,
        targetTempDir: environment.targetTempDir,
        target: target,
      );
      if (!env.ndkIsInstalled() && environment.javaHome != null) {
        env.installNdk(javaHome: environment.javaHome!);
      }
      return env.buildEnvironment();
    }
  }
}
