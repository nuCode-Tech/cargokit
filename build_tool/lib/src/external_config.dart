import 'package:source_span/source_span.dart';
import 'package:yaml/yaml.dart';

/// Exception thrown when config validation fails
class ConfigException implements Exception {
  final String message;
  final SourceSpan? span;
  
  ConfigException(this.message, [this.span]);
  
  @override
  String toString() {
    if (span != null) {
      return 'ConfigException: ${span!.message(message)}';
    }
    return 'ConfigException: $message';
  }
}

/// Exception thrown when dependency validation fails
class DependencyValidationException implements Exception {
  final String message;
  
  DependencyValidationException(this.message);
  
  @override
  String toString() => 'DependencyValidationException: $message';
}

/// Exception thrown when git operations fail
class GitException implements Exception {
  final String message;
  
  GitException(this.message);
  
  @override
  String toString() => 'GitException: $message';
}

/// Represents an external dependency configuration
class ExternalDependency {
  final String name;
  final String? version;
  final String? git;
  final String? rev;
  final String? branch;
  final String? tag;
  final List<String> features;
  
  ExternalDependency({
    required this.name,
    this.version,
    this.git,
    this.rev,
    this.branch,
    this.tag,
    this.features = const [],
  });
  
  /// Parse dependency from YAML node
  static ExternalDependency parse(String name, YamlNode node) {
    if (node is YamlScalar) {
      // Simple version specification: "dependency: 1.0.0"
      return ExternalDependency(
        name: name,
        version: node.value.toString(),
      );
    }
    
    if (node is! YamlMap) {
      throw ConfigException('Dependency $name must be a string or map', node.span);
    }
    
    final map = node.nodes;
    String? version;
    String? git;
    String? rev;
    String? branch;
    String? tag;
    List<String> features = [];
    
    for (final entry in map.entries) {
      final key = entry.key;
      final value = entry.value;
      
      if (key is! YamlScalar) {
        throw ConfigException('Dependency keys must be strings', key.span);
      }
      
      switch (key.value) {
        case 'version':
          if (value is! YamlScalar) {
            throw ConfigException('Version must be a string', value.span);
          }
          version = value.value.toString();
          break;
        case 'git':
          if (value is! YamlScalar) {
            throw ConfigException('Git URL must be a string', value.span);
          }
          git = value.value.toString();
          break;
        case 'rev':
          if (value is! YamlScalar) {
            throw ConfigException('Rev must be a string', value.span);
          }
          rev = value.value.toString();
          break;
        case 'branch':
          if (value is! YamlScalar) {
            throw ConfigException('Branch must be a string', value.span);
          }
          branch = value.value.toString();
          break;
        case 'tag':
          if (value is! YamlScalar) {
            throw ConfigException('Tag must be a string', value.span);
          }
          tag = value.value.toString();
          break;
        case 'features':
          if (value is YamlList) {
            features = value.nodes.map((node) {
              if (node is! YamlScalar) {
                throw ConfigException('Feature names must be strings', node.span);
              }
              return node.value.toString();
            }).toList();
          } else if (value is YamlScalar) {
            features = [value.value.toString()];
          } else {
            throw ConfigException('Features must be a string or list of strings', value.span);
          }
          break;
        default:
          throw ConfigException('Unknown dependency property: ${key.value}', key.span);
      }
    }
    
    // Validation
    if (version != null && git != null) {
      throw ConfigException('Cannot specify both version and git for dependency $name', node.span);
    }
    
    if (version == null && git == null) {
      throw ConfigException('Must specify either version or git for dependency $name', node.span);
    }
    
    if (git != null) {
      final refCount = [rev, branch, tag].where((r) => r != null).length;
      if (refCount > 1) {
        throw ConfigException('Can only specify one of rev, branch, or tag for dependency $name', node.span);
      }
    }
    
    return ExternalDependency(
      name: name,
      version: version,
      git: git,
      rev: rev,
      branch: branch,
      tag: tag,
      features: features,
    );
  }
  
  /// Get the reference to checkout (rev, branch, or tag)
  String? get gitRef => rev ?? branch ?? tag;
  
  /// Check if this is a git dependency
  bool get isGitDependency => git != null;
  
  /// Check if this is a version dependency
  bool get isVersionDependency => version != null;
}

/// Flutter Rust Bridge project specification
/// These are projects that expose Dart bindings via flutter_rust_bridge
class FrbProject {
  final String name;
  final String? crate;  // Package name within the workspace
  final List<String> features;
  
  FrbProject({
    required this.name,
    this.crate,
    this.features = const [],
  });
  
  /// Parse FRB project from YAML node
  static FrbProject parse(String name, YamlNode node) {
    if (node is YamlScalar) {
      // Simple crate specification: "project: package-name"
      return FrbProject(
        name: name,
        crate: node.value.toString(),
      );
    }
    
    if (node is! YamlMap) {
      throw ConfigException('FRB project $name must be a string or map', node.span);
    }
    
    final map = node.nodes;
    String? crate;
    List<String> features = [];
    
    for (final entry in map.entries) {
      final key = entry.key;
      final value = entry.value;
      
      if (key is! YamlScalar) {
        throw ConfigException('FRB project keys must be strings', key.span);
      }
      
      switch (key.value) {
        case 'crate':
          if (value is! YamlScalar) {
            throw ConfigException('Crate name must be a string', value.span);
          }
          crate = value.value.toString();
          break;
        case 'features':
          if (value is YamlList) {
            features = value.nodes.map((node) {
              if (node is! YamlScalar) {
                throw ConfigException('Feature names must be strings', node.span);
              }
              return node.value.toString();
            }).toList();
          } else if (value is YamlScalar) {
            features = [value.value.toString()];
          } else {
            throw ConfigException('Features must be a string or list of strings', value.span);
          }
          break;
        default:
          throw ConfigException('Unknown FRB project property: ${key.value}', key.span);
      }
    }
    
    // Validation
    if (crate == null) {
      throw ConfigException('Must specify crate for FRB project $name', node.span);
    }
    
    return FrbProject(
      name: name,
      crate: crate,
      features: features,
    );
  }
}

/// Target platform configuration
class TargetConfig {
  final bool enabled;
  final List<String> architectures;
  
  TargetConfig({
    required this.enabled,
    this.architectures = const [],
  });
  
  static TargetConfig parse(YamlNode node) {
    if (node is YamlScalar) {
      // Simple boolean: "android: true"
      return TargetConfig(enabled: node.value == true);
    }
    
    if (node is! YamlMap) {
      throw ConfigException('Target config must be a boolean or map', node.span);
    }
    
    bool enabled = true;
    List<String> architectures = [];
    
    for (final entry in node.nodes.entries) {
      final key = entry.key;
      final value = entry.value;
      
      if (key is! YamlScalar) {
        throw ConfigException('Target config keys must be strings', key.span);
      }
      
      switch (key.value) {
        case 'enabled':
          if (value is! YamlScalar || value.value is! bool) {
            throw ConfigException('enabled must be a boolean', value.span);
          }
          enabled = value.value as bool;
          break;
        case 'architectures':
          if (value is YamlList) {
            architectures = value.nodes.map((node) {
              if (node is! YamlScalar) {
                throw ConfigException('Architecture names must be strings', node.span);
              }
              return node.value.toString();
            }).toList();
          } else {
            throw ConfigException('architectures must be a list', value.span);
          }
          break;
        default:
          throw ConfigException('Unknown target config property: ${key.value}', key.span);
      }
    }
    
    return TargetConfig(
      enabled: enabled,
      architectures: architectures,
    );
  }
}

/// Global build configuration
class BuildConfig {
  final String? toolchain;
  final List<String> extraFlags;
  
  BuildConfig({
    this.toolchain,
    this.extraFlags = const [],
  });
  
  static BuildConfig parse(YamlNode node) {
    if (node is! YamlMap) {
      throw ConfigException('Build config must be a map', node.span);
    }
    
    String? toolchain;
    List<String> extraFlags = [];
    
    for (final entry in node.nodes.entries) {
      final key = entry.key;
      final value = entry.value;
      
      if (key is! YamlScalar) {
        throw ConfigException('Build config keys must be strings', key.span);
      }
      
      switch (key.value) {
        case 'toolchain':
          if (value is! YamlScalar) {
            throw ConfigException('toolchain must be a string', value.span);
          }
          toolchain = value.value.toString();
          break;
        case 'extra_flags':
          if (value is YamlList) {
            extraFlags = value.nodes.map((node) {
              if (node is! YamlScalar) {
                throw ConfigException('Extra flags must be strings', node.span);
              }
              return node.value.toString();
            }).toList();
          } else {
            throw ConfigException('extra_flags must be a list', value.span);
          }
          break;
        default:
          throw ConfigException('Unknown build config property: ${key.value}', key.span);
      }
    }
    
    return BuildConfig(
      toolchain: toolchain,
      extraFlags: extraFlags,
    );
  }
}

/// Main external configuration
class ExternalConfig {
  final Map<String, ExternalDependency> dependencies;
  final Map<String, FrbProject> frbProjects;
  final Map<String, TargetConfig> targets;
  final BuildConfig? build;
  
  ExternalConfig({
    required this.dependencies,
    required this.frbProjects,
    required this.targets,
    this.build,
  });
  
  /// Parse external config from YAML
  static ExternalConfig parse(YamlNode node) {
    if (node is! YamlMap) {
      throw ConfigException('Config must be a map', node.span);
    }
    
    final dependencies = <String, ExternalDependency>{};
    final frbProjects = <String, FrbProject>{};
    final targets = <String, TargetConfig>{};
    BuildConfig? build;
    
    for (final entry in node.nodes.entries) {
      final key = entry.key;
      final value = entry.value;
      
      if (key is! YamlScalar) {
        throw ConfigException('Top-level keys must be strings', key.span);
      }
      
      switch (key.value) {
        case 'dependencies':
          if (value is! YamlMap) {
            throw ConfigException('dependencies must be a map', value.span);
          }
          for (final depEntry in value.nodes.entries) {
            final depKey = depEntry.key;
            final depValue = depEntry.value;
            
            if (depKey is! YamlScalar) {
              throw ConfigException('Dependency names must be strings', depKey.span);
            }
            
            final depName = depKey.value.toString();
            dependencies[depName] = ExternalDependency.parse(depName, depValue);
          }
          break;
        case 'frb_projects':
          if (value is! YamlMap) {
            throw ConfigException('frb_projects must be a map', value.span);
          }
          for (final projEntry in value.nodes.entries) {
            final projKey = projEntry.key;
            final projValue = projEntry.value;
            
            if (projKey is! YamlScalar) {
              throw ConfigException('FRB project names must be strings', projKey.span);
            }
            
            final projName = projKey.value.toString();
            frbProjects[projName] = FrbProject.parse(projName, projValue);
          }
          break;
        case 'targets':
          if (value is! YamlMap) {
            throw ConfigException('targets must be a map', value.span);
          }
          for (final targetEntry in value.nodes.entries) {
            final targetKey = targetEntry.key;
            final targetValue = targetEntry.value;
            
            if (targetKey is! YamlScalar) {
              throw ConfigException('Target names must be strings', targetKey.span);
            }
            
            final targetName = targetKey.value.toString();
            targets[targetName] = TargetConfig.parse(targetValue);
          }
          break;
        case 'build':
          build = BuildConfig.parse(value);
          break;
        default:
          throw ConfigException('Unknown top-level property: ${key.value}', key.span);
      }
    }
    
    if (dependencies.isEmpty && frbProjects.isEmpty) {
      throw ConfigException('At least one dependency or FRB project must be specified', node.span);
    }
    
    return ExternalConfig(
      dependencies: dependencies,
      frbProjects: frbProjects,
      targets: targets,
      build: build,
    );
  }
}