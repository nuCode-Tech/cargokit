import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:logging/logging.dart';

final _log = Logger('CacheManager');

/// Manages build file caching within Flutter projects
class CacheManager {
  static const String _cacheDir = '.cargokit_cache';
  static const String _externalDepsDir = 'external_deps';
  static const String _generatedProjectsDir = 'generated_projects';
  static const String _rustArtifactsDir = 'rust_artifacts';
  static const String _metadataFile = 'cache_metadata.json';
  
  final String flutterProjectRoot;
  final String _cacheRoot;
  
  CacheManager({required this.flutterProjectRoot})
      : _cacheRoot = path.join(flutterProjectRoot, _cacheDir);
  
  /// Initialize the cache directories
  Future<void> initialize() async {
    final cacheDir = Directory(_cacheRoot);
    if (!cacheDir.existsSync()) {
      await cacheDir.create(recursive: true);
      _log.info('Created Cargokit cache directory at $_cacheRoot');
    }
    
    // Create subdirectories
    final dirs = [
      path.join(_cacheRoot, _externalDepsDir),
      path.join(_cacheRoot, _generatedProjectsDir),
      path.join(_cacheRoot, _rustArtifactsDir),
    ];
    
    for (final dir in dirs) {
      final directory = Directory(dir);
      if (!directory.existsSync()) {
        await directory.create(recursive: true);
      }
    }
  }
  
  /// Get the path for external dependencies cache
  String getExternalDepsPath() {
    return path.join(_cacheRoot, _externalDepsDir);
  }
  
  /// Get the path for generated projects cache
  String getGeneratedProjectsPath() {
    return path.join(_cacheRoot, _generatedProjectsDir);
  }
  
  /// Get the path for Rust artifacts cache
  String getRustArtifactsPath() {
    return path.join(_cacheRoot, _rustArtifactsDir);
  }
  
  /// Generate a cache key for external dependencies configuration
  String generateConfigHash(String configContent) {
    final bytes = utf8.encode(configContent);
    final digest = sha256.convert(bytes);
    return digest.toString().substring(0, 16); // First 16 chars for brevity
  }
  
  /// Check if cached external dependencies are valid
  Future<bool> isCacheValid(String configHash, String configPath) async {
    final metadata = await _loadMetadata();
    
    if (metadata == null || !metadata.containsKey(configHash)) {
      return false;
    }
    
    final configFile = File(configPath);
    
    if (!configFile.existsSync()) {
      return false;
    }
    
    // Check if the current config content matches the hash
    final currentConfigContent = await configFile.readAsString();
    final currentConfigHash = generateConfigHash(currentConfigContent);
    
    if (currentConfigHash != configHash) {
      return false; // Config content has changed
    }
    
    final cacheEntry = metadata[configHash] as Map<String, dynamic>;
    final cachedTimestamp = cacheEntry['timestamp'] as int;
    final configTimestamp = configFile.lastModifiedSync().millisecondsSinceEpoch;
    
    // Cache is valid if config hasn't been modified since caching
    final isValid = configTimestamp <= cachedTimestamp;
    
    if (isValid) {
      _log.info('Using cached dependencies for config hash: $configHash');
    } else {
      _log.info('Cache invalid for config hash $configHash: config modified');
    }
    
    return isValid;
  }
  
  /// Cache external dependencies and generated project
  Future<void> cacheExternalDependencies({
    required String configHash,
    required String configPath,
    required Map<String, String> resolvedPaths,
    required String generatedProjectPath,
  }) async {
    final metadata = await _loadMetadata() ?? <String, dynamic>{};
    
    // Copy external dependencies to cache
    final cachedDepsPath = path.join(getExternalDepsPath(), configHash);
    final cachedDepsDir = Directory(cachedDepsPath);
    if (cachedDepsDir.existsSync()) {
      await cachedDepsDir.delete(recursive: true);
    }
    await cachedDepsDir.create(recursive: true);
    
    final cachedResolvedPaths = <String, String>{};
    for (final entry in resolvedPaths.entries) {
      final sourcePath = entry.value;
      final destPath = path.join(cachedDepsPath, entry.key);
      
      await _copyDirectory(sourcePath, destPath);
      cachedResolvedPaths[entry.key] = destPath;
    }
    
    // Cache generated project
    final cachedProjectPath = path.join(getGeneratedProjectsPath(), configHash);
    final cachedProjectDir = Directory(cachedProjectPath);
    if (cachedProjectDir.existsSync()) {
      await cachedProjectDir.delete(recursive: true);
    }
    
    await _copyDirectory(generatedProjectPath, cachedProjectPath);
    
    // Update metadata
    metadata[configHash] = {
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'config_path': configPath,
      'resolved_paths': cachedResolvedPaths,
      'generated_project_path': cachedProjectPath,
    };
    
    await _saveMetadata(metadata);
    
    _log.info('Cached external dependencies with hash: $configHash');
  }
  
  /// Retrieve cached external dependencies
  Future<Map<String, String>?> getCachedDependencies(String configHash) async {
    final metadata = await _loadMetadata();
    
    if (metadata == null || !metadata.containsKey(configHash)) {
      return null;
    }
    
    final cacheEntry = metadata[configHash] as Map<String, dynamic>;
    final cachedPaths = Map<String, String>.from(
      cacheEntry['resolved_paths'] as Map<String, dynamic>
    );
    
    // Verify all cached paths exist
    for (final cachedPath in cachedPaths.values) {
      if (!Directory(cachedPath).existsSync()) {
        _log.warning('Cached dependency path does not exist: $cachedPath');
        return null;
      }
    }
    
    return cachedPaths;
  }
  
  /// Get cached generated project path
  String? getCachedGeneratedProjectPath(String configHash) {
    // This will be loaded async, but for now return the expected path
    final cachedPath = path.join(getGeneratedProjectsPath(), configHash);
    if (Directory(cachedPath).existsSync()) {
      return cachedPath;
    }
    return null;
  }
  
  /// Cache Rust build artifacts
  Future<void> cacheRustArtifacts({
    required String target,
    required String configuration,
    required String artifactsSourcePath,
  }) async {
    final cacheKey = '${target}_$configuration';
    final cachedArtifactsPath = path.join(getRustArtifactsPath(), cacheKey);
    final cachedDir = Directory(cachedArtifactsPath);
    
    if (cachedDir.existsSync()) {
      await cachedDir.delete(recursive: true);
    }
    
    await _copyDirectory(artifactsSourcePath, cachedArtifactsPath);
    
    _log.info('Cached Rust artifacts for $target ($configuration)');
  }
  
  /// Get cached Rust artifacts path
  String? getCachedRustArtifactsPath(String target, String configuration) {
    final cacheKey = '${target}_$configuration';
    final cachedPath = path.join(getRustArtifactsPath(), cacheKey);
    
    if (Directory(cachedPath).existsSync()) {
      return cachedPath;
    }
    
    return null;
  }
  
  /// Clean up old cache entries
  Future<void> cleanupOldCache({Duration maxAge = const Duration(days: 7)}) async {
    final metadata = await _loadMetadata();
    if (metadata == null) return;
    
    final cutoffTime = DateTime.now().subtract(maxAge).millisecondsSinceEpoch;
    final toRemove = <String>[];
    
    for (final entry in metadata.entries) {
      final cacheData = entry.value as Map<String, dynamic>;
      final timestamp = cacheData['timestamp'] as int;
      
      if (timestamp < cutoffTime) {
        toRemove.add(entry.key);
        
        // Remove cached directories
        final depsPath = path.join(getExternalDepsPath(), entry.key);
        final projectPath = path.join(getGeneratedProjectsPath(), entry.key);
        
        final depsDir = Directory(depsPath);
        final projectDir = Directory(projectPath);
        
        if (depsDir.existsSync()) {
          await depsDir.delete(recursive: true);
        }
        if (projectDir.existsSync()) {
          await projectDir.delete(recursive: true);
        }
      }
    }
    
    // Update metadata
    for (final key in toRemove) {
      metadata.remove(key);
    }
    
    if (toRemove.isNotEmpty) {
      await _saveMetadata(metadata);
      _log.info('Cleaned up ${toRemove.length} old cache entries');
    }
  }
  
  /// Load cache metadata
  Future<Map<String, dynamic>?> _loadMetadata() async {
    final metadataFile = File(path.join(_cacheRoot, _metadataFile));
    
    if (!metadataFile.existsSync()) {
      return null;
    }
    
    try {
      final content = await metadataFile.readAsString();
      return jsonDecode(content) as Map<String, dynamic>;
    } catch (e) {
      _log.warning('Failed to load cache metadata: $e');
      return null;
    }
  }
  
  /// Save cache metadata
  Future<void> _saveMetadata(Map<String, dynamic> metadata) async {
    final metadataFile = File(path.join(_cacheRoot, _metadataFile));
    
    try {
      final content = const JsonEncoder.withIndent('  ').convert(metadata);
      await metadataFile.writeAsString(content);
    } catch (e) {
      _log.warning('Failed to save cache metadata: $e');
    }
  }
  
  /// Copy directory recursively
  Future<void> _copyDirectory(String sourcePath, String destPath) async {
    final sourceDir = Directory(sourcePath);
    final destDir = Directory(destPath);
    
    if (!sourceDir.existsSync()) {
      throw Exception('Source directory does not exist: $sourcePath');
    }
    
    await destDir.create(recursive: true);
    
    await for (final entity in sourceDir.list(recursive: true)) {
      final relativePath = path.relative(entity.path, from: sourcePath);
      final destEntityPath = path.join(destPath, relativePath);
      
      if (entity is Directory) {
        await Directory(destEntityPath).create(recursive: true);
      } else if (entity is File) {
        await entity.copy(destEntityPath);
      } else if (entity is Link) {
        final target = await entity.target();
        final link = Link(destEntityPath);
        await link.create(target);
      }
    }
  }
}