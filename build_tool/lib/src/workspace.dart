import 'dart:io';

import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:toml/toml.dart';
import 'package:yaml/yaml.dart';

import 'environment.dart';
import 'options.dart';

final _log = Logger('workspace');

enum DependencyResolutionStrategy {
  auto,
  explicit,
}

/// Configuration specified by Flutter projects
class ProjectWorkspaceConfig {
  ProjectWorkspaceConfig({
    required this.workspacePath,
    required this.include,
    required this.exclude,
    required this.dependencyResolution,
    required this.includeDevDependencies,
  });

  final String workspacePath;
  final List<String> include;
  final List<String> exclude;
  final DependencyResolutionStrategy dependencyResolution;
  final bool includeDevDependencies;

  static ProjectWorkspaceConfig? load() {
    final fileName = "cargokit_workspace.yaml";
    final userProjectDir = Directory(Environment.rootProjectDir);
    final configFile = File(path.join(userProjectDir.path, fileName));
    
    if (!configFile.existsSync()) {
      return null; // No workspace configuration, use default behavior
    }

    try {
      final contents = loadYamlNode(
        configFile.readAsStringSync(),
        sourceUrl: configFile.uri,
      );
      return parse(contents);
    } catch (e) {
      _log.warning('Failed to parse project workspace configuration at ${configFile.path}: $e');
      return null;
    }
  }

  static ProjectWorkspaceConfig parse(YamlNode node) {
    if (node is! YamlMap) {
      throw SourceSpanException('Workspace configuration must be a map', node.span);
    }

    final workspaceNode = node['workspace'];
    if (workspaceNode is! YamlMap) {
      throw SourceSpanException('Missing or invalid "workspace" section', node.span);
    }

    final workspacePathNode = workspaceNode['path'];
    if (workspacePathNode is! YamlScalar) {
      throw SourceSpanException('Workspace "path" must be a string', workspaceNode.span);
    }
    final workspacePath = workspacePathNode.value as String;

    final include = _parseStringList(workspaceNode['include'], 'include') ?? [];
    final exclude = _parseStringList(workspaceNode['exclude'], 'exclude') ?? [];

    var dependencyResolution = DependencyResolutionStrategy.auto;
    var includeDevDependencies = false;

    final depResNode = workspaceNode['dependency_resolution'];
    if (depResNode is YamlMap) {
      final strategyNode = depResNode['strategy'];
      if (strategyNode is YamlScalar) {
        final strategyName = strategyNode.value as String;
        switch (strategyName) {
          case 'auto':
            dependencyResolution = DependencyResolutionStrategy.auto;
            break;
          case 'explicit':
            dependencyResolution = DependencyResolutionStrategy.explicit;
            break;
          default:
            throw SourceSpanException(
              'Unknown dependency resolution strategy: $strategyName. Must be "auto" or "explicit".',
              strategyNode.span,
            );
        }
      }

      final includeDevNode = depResNode['include_dev_dependencies'];
      if (includeDevNode is YamlScalar && includeDevNode.value is bool) {
        includeDevDependencies = includeDevNode.value as bool;
      }
    }

    return ProjectWorkspaceConfig(
      workspacePath: workspacePath,
      include: include,
      exclude: exclude,
      dependencyResolution: dependencyResolution,
      includeDevDependencies: includeDevDependencies,
    );
  }

  static List<String>? _parseStringList(YamlNode? node, String fieldName) {
    if (node == null) return null;
    
    if (node is! YamlList) {
      throw SourceSpanException('$fieldName must be a list', node.span);
    }

    final result = <String>[];
    for (final item in node) {
      if (item is! YamlScalar || item.value is! String) {
        throw SourceSpanException('All items in $fieldName must be strings', item.span);
      }
      result.add(item.value as String);
    }
    return result;
  }
}

/// Configuration specified in the Rust workspace itself
class WorkspaceConfig {
  WorkspaceConfig({
    required this.autoInclude,
  });

  final List<String> autoInclude;

  static WorkspaceConfig load(String workspacePath) {
    final configFile = File(path.join(workspacePath, 'cargokit_workspace.yaml'));
    if (!configFile.existsSync()) {
      return WorkspaceConfig(autoInclude: []); // No workspace config
    }

    try {
      final contents = loadYamlNode(
        configFile.readAsStringSync(),
        sourceUrl: configFile.uri,
      );
      return parse(contents);
    } catch (e) {
      _log.warning('Failed to parse workspace configuration: $e');
      return WorkspaceConfig(autoInclude: []);
    }
  }

  static WorkspaceConfig parse(YamlNode node) {
    if (node is! YamlMap) {
      throw SourceSpanException('Workspace configuration must be a map', node.span);
    }

    final autoInclude = _parseStringList(node['auto_include'], 'auto_include') ?? [];
    
    return WorkspaceConfig(autoInclude: autoInclude);
  }

  static List<String>? _parseStringList(YamlNode? node, String fieldName) {
    if (node == null) return null;
    
    if (node is! YamlList) {
      throw SourceSpanException('$fieldName must be a list', node.span);
    }

    final result = <String>[];
    for (final item in node) {
      if (item is! YamlScalar || item.value is! String) {
        throw SourceSpanException('All items in $fieldName must be strings', item.span);
      }
      result.add(item.value as String);
    }
    return result;
  }
}

class WorkspaceCrate {
  WorkspaceCrate({
    required this.name,
    required this.path,
    required this.dependencies,
    required this.devDependencies,
  });

  final String name;
  final String path;
  final List<String> dependencies;
  final List<String> devDependencies;
}

class Workspace {
  Workspace({
    required this.rootPath,
    required this.crates,
    required this.config,
  });

  final String rootPath;
  final Map<String, WorkspaceCrate> crates;
  final WorkspaceConfig config;

  static Workspace load(String workspacePath) {
    final absoluteWorkspacePath = path.isAbsolute(workspacePath)
        ? workspacePath
        : path.join(Environment.rootProjectDir, workspacePath);
    
    final manifestFile = File(path.join(absoluteWorkspacePath, 'Cargo.toml'));
    if (!manifestFile.existsSync()) {
      throw Exception('Workspace Cargo.toml not found at ${manifestFile.path}');
    }

    final tomlContent = manifestFile.readAsStringSync();
    final toml = TomlDocument.parse(tomlContent);
    final tomlMap = toml.toMap();

    final workspace = tomlMap['workspace'];
    if (workspace == null) {
      throw Exception('Not a workspace: missing [workspace] section in ${manifestFile.path}');
    }

    final members = workspace['members'];
    if (members is! List) {
      throw Exception('Invalid workspace: members must be a list');
    }

    final crates = <String, WorkspaceCrate>{};
    
    for (final member in members) {
      if (member is! String) {
        throw Exception('Invalid workspace member: must be a string path');
      }
      
      final cratePath = path.join(absoluteWorkspacePath, member);
      final crateManifest = File(path.join(cratePath, 'Cargo.toml'));
      
      if (!crateManifest.existsSync()) {
        _log.warning('Crate manifest not found: ${crateManifest.path}');
        continue;
      }

      try {
        final crateToml = TomlDocument.parse(crateManifest.readAsStringSync());
        final crateTomlMap = crateToml.toMap();
        
        final package = crateTomlMap['package'];
        if (package == null) {
          _log.warning('No [package] section in ${crateManifest.path}');
          continue;
        }
        
        final crateName = package['name'];
        if (crateName is! String) {
          _log.warning('Invalid package name in ${crateManifest.path}');
          continue;
        }

        final dependencies = _extractDependencies(crateTomlMap['dependencies']);
        final devDependencies = _extractDependencies(crateTomlMap['dev-dependencies']);

        crates[crateName] = WorkspaceCrate(
          name: crateName,
          path: cratePath,
          dependencies: dependencies,
          devDependencies: devDependencies,
        );
      } catch (e) {
        _log.warning('Failed to parse crate manifest ${crateManifest.path}: $e');
      }
    }

    // Load workspace-level configuration
    final config = WorkspaceConfig.load(absoluteWorkspacePath);

    return Workspace(
      rootPath: absoluteWorkspacePath,
      crates: crates,
      config: config,
    );
  }

  static List<String> _extractDependencies(dynamic deps) {
    final result = <String>[];
    if (deps is Map) {
      for (final key in deps.keys) {
        if (key is String) {
          result.add(key);
        }
      }
    }
    return result;
  }

  /// Resolves which crates should be included based on project configuration
  Set<String> resolveIncludedCrates(ProjectWorkspaceConfig projectConfig) {
    final included = <String>{};
    
    // Always include workspace-level auto_include crates (e.g., shared)
    for (final crateName in config.autoInclude) {
      if (crates.containsKey(crateName)) {
        included.add(crateName);
        _log.info('Auto-including workspace crate: $crateName');
      } else {
        _log.warning('Workspace auto-include crate "$crateName" not found in workspace');
      }
    }

    // Add explicitly included crates from project
    for (final crateName in projectConfig.include) {
      if (crates.containsKey(crateName)) {
        included.add(crateName);
        _log.info('Including project-specified crate: $crateName');
      } else {
        _log.warning('Project-included crate "$crateName" not found in workspace');
      }
    }

    // Resolve dependencies if strategy is auto
    if (projectConfig.dependencyResolution == DependencyResolutionStrategy.auto) {
      final toResolve = Set<String>.from(included);
      final resolved = <String>{};

      while (toResolve.isNotEmpty) {
        final current = toResolve.first;
        toResolve.remove(current);
        resolved.add(current);

        final crate = crates[current];
        if (crate == null) continue;

        for (final dep in crate.dependencies) {
          if (crates.containsKey(dep) && !resolved.contains(dep)) {
            toResolve.add(dep);
            included.add(dep);
            _log.info('Auto-resolved workspace dependency: $dep (from $current)');
          }
        }

        if (projectConfig.includeDevDependencies) {
          for (final dep in crate.devDependencies) {
            if (crates.containsKey(dep) && !resolved.contains(dep)) {
              toResolve.add(dep);
              included.add(dep);
              _log.info('Auto-resolved workspace dev-dependency: $dep (from $current)');
            }
          }
        }
      }
    }

    // Remove explicitly excluded crates
    for (final crateName in projectConfig.exclude) {
      if (included.remove(crateName)) {
        _log.info('Excluding crate: $crateName');
      }
    }

    // Re-add workspace auto-include crates even if they were excluded
    for (final crateName in config.autoInclude) {
      if (crates.containsKey(crateName)) {
        included.add(crateName);
      }
    }

    return included;
  }

  /// Creates a filtered workspace manifest with only the included crates
  String generateFilteredManifest(Set<String> includedCrates) {
    final members = includedCrates
        .map((crateName) {
          final crate = crates[crateName]!;
          return path.relative(crate.path, from: rootPath);
        })
        .toList()
        ..sort();

    final buffer = StringBuffer();
    buffer.writeln('[workspace]');
    buffer.writeln('members = [');
    for (final member in members) {
      buffer.writeln('  "$member",');
    }
    buffer.writeln(']');
    buffer.writeln('resolver = "2"');
    
    return buffer.toString();
  }
}