import 'dart:io';

import 'package:build_tool/src/git_manager.dart';
import 'package:build_tool/src/external_config.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('Git cloning integration', () {
    late Directory tempDir;
    
    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('cargokit_test_');
    });
    
    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('should clone git dependency successfully', () async {
      const yaml = '''
dependencies:
  serde:
    git: "https://github.com/serde-rs/serde.git"
    tag: "v1.0.190"
    features: ["derive"]

targets:
  android: true
''';
      
      final yamlNode = loadYamlNode(yaml);
      final config = ExternalConfig.parse(yamlNode);
      
      // Get the dependency
      final dependency = config.dependencies.values.first;
      
      // Use GitManager directly to clone
      final depPath = await GitManager.ensureDependency(
        dependency,
        tempDir.path,
      );
      
      // Verify the dependency was cloned
      expect(depPath, isNotNull);
      
      final serdeDir = Directory(depPath);
      expect(serdeDir.existsSync(), isTrue);
      
      // Check if Cargo.toml exists in cloned repo
      final cargoToml = File(path.join(depPath, 'Cargo.toml'));
      expect(cargoToml.existsSync(), isTrue);
      
      // Check if it's a git repo
      final gitDir = Directory(path.join(depPath, '.git'));
      expect(gitDir.existsSync(), isTrue);
      
      print('Successfully cloned serde to: $depPath');
    }, timeout: const Timeout(Duration(minutes: 5))); // Give it time to clone

    test('should handle multiple git dependencies', () async {
      const yaml = '''
dependencies:
  tokio:
    git: "https://github.com/tokio-rs/tokio.git"
    tag: "tokio-1.0.0"
  serde:
    git: "https://github.com/serde-rs/serde.git" 
    tag: "v1.0.190"

targets:
  android: true
''';
      
      final yamlNode = loadYamlNode(yaml);
      final config = ExternalConfig.parse(yamlNode);
      
      final resolvedPaths = <String, String>{};
      
      // Clone each dependency using GitManager
      for (final dependency in config.dependencies.values) {
        final depPath = await GitManager.ensureDependency(
          dependency,
          tempDir.path,
        );
        resolvedPaths[dependency.name] = depPath;
      }
      
      // Verify both dependencies were cloned
      expect(resolvedPaths, hasLength(2));
      expect(resolvedPaths['tokio'], isNotNull);
      expect(resolvedPaths['serde'], isNotNull);
      
      // Check if both directories exist
      final tokioDir = Directory(resolvedPaths['tokio']!);
      final serdeDir = Directory(resolvedPaths['serde']!);
      expect(tokioDir.existsSync(), isTrue);
      expect(serdeDir.existsSync(), isTrue);
      
      print('Successfully cloned multiple dependencies:');
      print('  - tokio: ${resolvedPaths['tokio']}');
      print('  - serde: ${resolvedPaths['serde']}');
    }, timeout: const Timeout(Duration(minutes: 10))); // Give it more time for multiple clones
  });
}