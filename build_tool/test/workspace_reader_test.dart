import 'dart:io';
import 'package:build_tool/src/workspace_reader.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  group('WorkspaceReader', () {
    late Directory tempDir;
    
    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('workspace_test_');
    });
    
    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('should read features from workspace package', () async {
      // Create a mock workspace structure
      final packageDir = Directory(path.join(tempDir.path, 'my-package'));
      packageDir.createSync(recursive: true);
      
      // Create a Cargo.toml with features
      final cargoToml = File(path.join(packageDir.path, 'Cargo.toml'));
      await cargoToml.writeAsString('''
[package]
name = "my-package"
version = "0.1.0"

[features]
default = ["std"]
std = []
serde_support = ["serde"]
async_support = ["tokio"]

[dependencies]
serde = { version = "1.0", optional = true }
tokio = { version = "1.0", optional = true }
''');

      // Create workspace Cargo.toml
      final workspaceCargoToml = File(path.join(tempDir.path, 'Cargo.toml'));
      await workspaceCargoToml.writeAsString('''
[workspace]
members = ["my-package"]
''');

      // Read features
      final features = await WorkspaceReader.getPackageFeatures(
        tempDir.path,
        'my-package',
      );

      expect(features, containsAll(['default', 'std', 'serde_support', 'async_support']));
      expect(features, hasLength(4));
    });

    test('should handle package not found', () async {
      // Create empty workspace
      final workspaceCargoToml = File(path.join(tempDir.path, 'Cargo.toml'));
      await workspaceCargoToml.writeAsString('''
[workspace]
members = []
''');

      expect(
        () => WorkspaceReader.getPackageFeatures(tempDir.path, 'nonexistent'),
        throwsA(isA<Exception>()),
      );
    });

    test('should handle package without features section', () async {
      // Create a package without features
      final packageDir = Directory(path.join(tempDir.path, 'simple-package'));
      packageDir.createSync(recursive: true);
      
      final cargoToml = File(path.join(packageDir.path, 'Cargo.toml'));
      await cargoToml.writeAsString('''
[package]
name = "simple-package"
version = "0.1.0"

[dependencies]
serde = "1.0"
''');

      final workspaceCargoToml = File(path.join(tempDir.path, 'Cargo.toml'));
      await workspaceCargoToml.writeAsString('''
[workspace]
members = ["simple-package"]
''');

      final features = await WorkspaceReader.getPackageFeatures(
        tempDir.path,
        'simple-package',
      );

      expect(features, isEmpty);
    });
  });
}