import 'dart:io';

import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;

import 'external_config.dart';

final _log = Logger('git_manager');

/// Manages git operations for external dependencies
class GitManager {
  /// Clone or update a git dependency
  static Future<String> ensureDependency(
    ExternalDependency dependency,
    String basePath,
  ) async {
    final depPath = path.join(basePath, 'external_deps', dependency.name);
    final depDir = Directory(depPath);
    
    if (depDir.existsSync()) {
      _log.info('Updating existing dependency: ${dependency.name}');
      await _updateDependency(dependency, depPath);
    } else {
      _log.info('Cloning new dependency: ${dependency.name}');
      await _cloneDependency(dependency, depPath);
    }
    
    return depPath;
  }
  
  /// Clone a fresh dependency
  static Future<void> _cloneDependency(
    ExternalDependency dependency,
    String targetPath,
  ) async {
    // Ensure parent directory exists
    final parentDir = Directory(path.dirname(targetPath));
    if (!parentDir.existsSync()) {
      await parentDir.create(recursive: true);
    }
    
    final args = ['clone', dependency.git!, targetPath];
    
    _log.fine('Running: git ${args.join(' ')}');
    final result = await Process.run('git', args);
    
    if (result.exitCode != 0) {
      throw GitException(
        'Failed to clone ${dependency.git}: ${result.stderr}',
      );
    }
    
    // Checkout specific ref if provided
    if (dependency.gitRef != null) {
      await _checkoutRef(dependency, targetPath);
    }
  }
  
  /// Update an existing dependency
  static Future<void> _updateDependency(
    ExternalDependency dependency,
    String repoPath,
  ) async {
    // Fetch latest changes
    var result = await Process.run(
      'git',
      ['fetch', '--all'],
      workingDirectory: repoPath,
    );
    
    if (result.exitCode != 0) {
      _log.warning('Failed to fetch updates for ${dependency.name}: ${result.stderr}');
      // Continue anyway, maybe we already have the right version
    }
    
    // Checkout the desired ref
    if (dependency.gitRef != null) {
      await _checkoutRef(dependency, repoPath);
    } else {
      // No specific ref, pull the default branch
      result = await Process.run(
        'git',
        ['pull'],
        workingDirectory: repoPath,
      );
      
      if (result.exitCode != 0) {
        _log.warning('Failed to pull updates for ${dependency.name}: ${result.stderr}');
      }
    }
  }
  
  /// Checkout a specific git reference
  static Future<void> _checkoutRef(
    ExternalDependency dependency,
    String repoPath,
  ) async {
    final ref = dependency.gitRef!;
    
    _log.fine('Checking out ${dependency.name} to $ref');
    final result = await Process.run(
      'git',
      ['checkout', ref],
      workingDirectory: repoPath,
    );
    
    if (result.exitCode != 0) {
      throw GitException(
        'Failed to checkout $ref for ${dependency.name}: ${result.stderr}',
      );
    }
  }
  
  /// Get the current commit hash of a repository
  static Future<String> getCurrentCommit(String repoPath) async {
    final result = await Process.run(
      'git',
      ['rev-parse', 'HEAD'],
      workingDirectory: repoPath,
    );
    
    if (result.exitCode != 0) {
      throw GitException('Failed to get current commit: ${result.stderr}');
    }
    
    return result.stdout.toString().trim();
  }
  
  /// Check if git is available
  static Future<bool> isGitAvailable() async {
    try {
      final result = await Process.run('git', ['--version']);
      return result.exitCode == 0;
    } catch (e) {
      return false;
    }
  }
}