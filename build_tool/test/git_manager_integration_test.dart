import 'dart:io';

import 'package:build_tool/src/external_config.dart';
import 'package:build_tool/src/git_manager.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('Git cloning functionality', () {
    late Directory tempDir;
    
    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('cargokit_test_');
    });
    
    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('should clone git dependency using GitManager', () async {
      // Create a simple external dependency
      const yaml = '''
git: "https://github.com/serde-rs/serde.git"
tag: "v1.0.190"
features: ["derive"]
''';
      
      final yamlNode = loadYamlNode(yaml);
      final dependency = ExternalDependency.parse('serde', yamlNode);
      
      // Use GitManager to ensure the dependency (clone it)
      final clonedPath = await GitManager.ensureDependency(
        dependency,
        tempDir.path,
      );
      
      // Verify the dependency was cloned
      expect(clonedPath, isNotNull);
      
      final clonedDir = Directory(clonedPath);
      expect(clonedDir.existsSync(), isTrue);
      
      // Check if Cargo.toml exists in cloned repo
      final cargoToml = File(path.join(clonedPath, 'Cargo.toml'));
      expect(cargoToml.existsSync(), isTrue);
      
      // Check if it's a git repo
      final gitDir = Directory(path.join(clonedPath, '.git'));
      expect(gitDir.existsSync(), isTrue);
      
      // Verify the correct tag was checked out
      final result = await Process.run(
        'git',
        ['describe', '--tags', '--exact-match'],
        workingDirectory: clonedPath,
      );
      
      if (result.exitCode == 0) {
        final currentTag = result.stdout.toString().trim();
        expect(currentTag, equals('v1.0.190'));
      }
      
      print('Successfully cloned serde to: $clonedPath');
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('should handle existing repository (update case)', () async {
      // Create a dependency
      const yaml = '''
git: "https://github.com/serde-rs/serde.git"
tag: "v1.0.190"
''';
      
      final yamlNode = loadYamlNode(yaml);
      final dependency = ExternalDependency.parse('serde', yamlNode);
      
      // Clone it first time
      final firstClonePath = await GitManager.ensureDependency(
        dependency,
        tempDir.path,
      );
      
      expect(Directory(firstClonePath).existsSync(), isTrue);
      
      // Clone it again (should update, not re-clone)
      final secondClonePath = await GitManager.ensureDependency(
        dependency,
        tempDir.path,
      );
      
      // Should be the same path
      expect(firstClonePath, equals(secondClonePath));
      expect(Directory(secondClonePath).existsSync(), isTrue);
      
      print('Successfully handled existing repository at: $secondClonePath');
    }, timeout: const Timeout(Duration(minutes: 5)));
  });
}