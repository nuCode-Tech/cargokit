import 'dart:io';

import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:toml/toml.dart';

import 'external_config.dart';
import 'git_manager.dart';

final _log = Logger('dependency_resolver');

/// Resolves and validates external dependencies
class DependencyResolver {
  /// Resolve all dependencies in the config
  static Future<Map<String, String>> resolveDependencies(
    ExternalConfig config,
    String basePath,
  ) async {
    final resolvedPaths = <String, String>{};
    
    // Check if git is available for git dependencies
    final hasGitDeps = config.dependencies.values.any((dep) => dep.isGitDependency);
    if (hasGitDeps) {
      final gitAvailable = await GitManager.isGitAvailable();
      if (!gitAvailable) {
        throw DependencyValidationException(
          'Git is not available but git dependencies are specified. Please install git.',
        );
      }
    }
    
    for (final dependency in config.dependencies.values) {
      late String depPath;
      
      if (dependency.isGitDependency) {
        depPath = await GitManager.ensureDependency(dependency, basePath);
      } else if (dependency.isVersionDependency) {
        // For now, we don't support fetching from cargo registry
        // This would require implementing cargo registry protocol
        throw DependencyValidationException(
          'Version-based dependencies are not yet supported. '
          'Please use git dependencies for now.',
        );
      } else {
        throw DependencyValidationException(
          'Dependency ${dependency.name} must specify either version or git source',
        );
      }
      
      // Validate the dependency has frb_expose
      await _validateFrbExpose(dependency, depPath);
      
      resolvedPaths[dependency.name] = depPath;
      _log.info('Resolved dependency ${dependency.name} to $depPath');
    }
    
    return resolvedPaths;
  }
  
  /// Validate that a dependency has frb_expose in its dependencies
  static Future<void> _validateFrbExpose(
    ExternalDependency dependency,
    String depPath,
  ) async {
    final manifestPath = path.join(depPath, 'Cargo.toml');
    final manifestFile = File(manifestPath);
    
    if (!manifestFile.existsSync()) {
      throw DependencyValidationException(
        'Dependency ${dependency.name} does not have a Cargo.toml file at $manifestPath',
      );
    }
    
    final manifest = await manifestFile.readAsString();
    late TomlDocument toml;
    
    try {
      toml = TomlDocument.parse(manifest);
    } catch (e) {
      throw DependencyValidationException(
        'Failed to parse Cargo.toml for dependency ${dependency.name}: $e',
      );
    }
    
    final tomlMap = toml.toMap();
    bool hasFrbExpose = false;
    
    // Check regular dependencies
    final dependencies = tomlMap['dependencies'] as Map<String, dynamic>?;
    if (dependencies?.containsKey('frb_expose') == true ||
        dependencies?.containsKey('flutter_rust_bridge') == true) {
      hasFrbExpose = true;
    }
    
    // Check dev dependencies
    final devDependencies = tomlMap['dev-dependencies'] as Map<String, dynamic>?;
    if (devDependencies?.containsKey('frb_expose') == true ||
        devDependencies?.containsKey('flutter_rust_bridge') == true) {
      hasFrbExpose = true;
    }
    
    // Check workspace dependencies
    final workspace = tomlMap['workspace'] as Map<String, dynamic>?;
    final workspaceDeps = workspace?['dependencies'] as Map<String, dynamic>?;
    if (workspaceDeps?.containsKey('frb_expose') == true ||
        workspaceDeps?.containsKey('flutter_rust_bridge') == true) {
      hasFrbExpose = true;
    }
    
    // For workspace crates, also check member crates
    if (workspace != null) {
      final members = workspace['members'] as List<dynamic>?;
      if (members != null && !hasFrbExpose) {
        hasFrbExpose = await _checkWorkspaceMembers(dependency, depPath, members);
      }
    }
    
    if (!hasFrbExpose) {
      throw DependencyValidationException(
        'Dependency ${dependency.name} does not have flutter_rust_bridge or frb_expose '
        'in its dependencies. This dependency is not compatible with Flutter Rust Bridge.',
      );
    }
    
    _log.info('Validated frb_expose for dependency ${dependency.name}');
  }
  
  /// Check workspace members for frb_expose
  static Future<bool> _checkWorkspaceMembers(
    ExternalDependency dependency,
    String depPath,
    List<dynamic> members,
  ) async {
    for (final member in members) {
      if (member is! String) continue;
      
      final memberPath = path.join(depPath, member, 'Cargo.toml');
      final memberFile = File(memberPath);
      
      if (!memberFile.existsSync()) continue;
      
      try {
        final memberManifest = await memberFile.readAsString();
        final memberToml = TomlDocument.parse(memberManifest);
        final memberMap = memberToml.toMap();
        
        final memberDeps = memberMap['dependencies'] as Map<String, dynamic>?;
        final memberDevDeps = memberMap['dev-dependencies'] as Map<String, dynamic>?;
        
        if (memberDeps?.containsKey('frb_expose') == true ||
            memberDeps?.containsKey('flutter_rust_bridge') == true ||
            memberDevDeps?.containsKey('frb_expose') == true ||
            memberDevDeps?.containsKey('flutter_rust_bridge') == true) {
          return true;
        }
      } catch (e) {
        _log.warning('Failed to check member $member: $e');
        continue;
      }
    }
    
    return false;
  }
}