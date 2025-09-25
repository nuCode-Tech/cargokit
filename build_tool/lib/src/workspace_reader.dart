import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:toml/toml.dart';

/// Utility to read workspace package information
class WorkspaceReader {
  /// Read available features from a package in the workspace
  static Future<List<String>> getPackageFeatures(String workspaceRoot, String packageName) async {
    // Try to find the package in the workspace
    final packagePath = await _findPackagePath(workspaceRoot, packageName);
    if (packagePath == null) {
      throw Exception('Package $packageName not found in workspace');
    }
    
    final cargoTomlPath = path.join(packagePath, 'Cargo.toml');
    final cargoTomlFile = File(cargoTomlPath);
    
    if (!cargoTomlFile.existsSync()) {
      throw Exception('Cargo.toml not found for package $packageName at $cargoTomlPath');
    }
    
    final content = await cargoTomlFile.readAsString();
    late TomlDocument toml;
    
    try {
      toml = TomlDocument.parse(content);
    } catch (e) {
      throw Exception('Failed to parse Cargo.toml for package $packageName: $e');
    }
    
    // Extract features from [features] section
    final features = <String>[];
    final featuresTable = toml.toMap()['features'];
    if (featuresTable is Map) {
      features.addAll(featuresTable.keys.map((key) => key.toString()));
    }
    
    return features;
  }
  
  /// Find the path to a package in the workspace
  static Future<String?> _findPackagePath(String workspaceRoot, String packageName) async {
    // First, try to read the workspace Cargo.toml to get member directories
    final workspaceCargoToml = File(path.join(workspaceRoot, 'Cargo.toml'));
    if (workspaceCargoToml.existsSync()) {
      final content = await workspaceCargoToml.readAsString();
      try {
        final toml = TomlDocument.parse(content);
        final workspace = toml.toMap()['workspace'];
        if (workspace is Map) {
          final members = workspace['members'];
          if (members is List) {
            // Check each member directory
            for (final member in members) {
              final memberPath = path.join(workspaceRoot, member.toString());
              final memberCargoToml = File(path.join(memberPath, 'Cargo.toml'));
              if (memberCargoToml.existsSync()) {
                final memberContent = await memberCargoToml.readAsString();
                final memberToml = TomlDocument.parse(memberContent);
                final package = memberToml.toMap()['package'];
                if (package is Map && package['name'] == packageName) {
                  return memberPath;
                }
              }
            }
          }
        }
      } catch (e) {
        // Failed to parse workspace Cargo.toml, fall back to directory search
      }
    }
    
    // Fallback: search for the package by scanning directories
    return await _searchForPackage(workspaceRoot, packageName);
  }
  
  /// Recursively search for a package in the workspace
  static Future<String?> _searchForPackage(String rootPath, String packageName) async {
    final dir = Directory(rootPath);
    
    await for (final entity in dir.list()) {
      if (entity is Directory) {
        // Check if this directory contains a Cargo.toml with the target package
        final cargoToml = File(path.join(entity.path, 'Cargo.toml'));
        if (cargoToml.existsSync()) {
          try {
            final content = await cargoToml.readAsString();
            final toml = TomlDocument.parse(content);
            final package = toml.toMap()['package'];
            if (package is Map && package['name'] == packageName) {
              return entity.path;
            }
          } catch (e) {
            // Skip invalid Cargo.toml files
            continue;
          }
        }
        
        // Recursively search subdirectories (but avoid target and .git directories)
        final dirName = path.basename(entity.path);
        if (dirName != 'target' && dirName != '.git' && !dirName.startsWith('.')) {
          final result = await _searchForPackage(entity.path, packageName);
          if (result != null) {
            return result;
          }
        }
      }
    }
    
    return null;
  }
}