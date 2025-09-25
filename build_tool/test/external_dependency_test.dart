import 'package:build_tool/src/external_config.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('ExternalDependency parsing', () {
    test('should parse simple version dependency', () {
      const yaml = '"1.0.0"';
      final node = loadYamlNode(yaml);
      
      final dep = ExternalDependency.parse('test-crate', node);
      
      expect(dep.name, equals('test-crate'));
      expect(dep.version, equals('1.0.0'));
      expect(dep.git, isNull);
      expect(dep.features, isEmpty);
      expect(dep.isVersionDependency, isTrue);
      expect(dep.isGitDependency, isFalse);
    });

    test('should parse git dependency with revision', () {
      const yaml = '''
git: "https://github.com/test/repo.git"
rev: "abc123"
features: ["feature1", "feature2"]
''';
      final node = loadYamlNode(yaml);
      
      final dep = ExternalDependency.parse('test-crate', node);
      
      expect(dep.name, equals('test-crate'));
      expect(dep.git, equals('https://github.com/test/repo.git'));
      expect(dep.rev, equals('abc123'));
      expect(dep.features, equals(['feature1', 'feature2']));
      expect(dep.gitRef, equals('abc123'));
      expect(dep.isGitDependency, isTrue);
    });

    test('should parse git dependency with branch', () {
      const yaml = '''
git: "https://github.com/test/repo.git"
branch: "main"
''';
      final node = loadYamlNode(yaml);
      
      final dep = ExternalDependency.parse('test-crate', node);
      
      expect(dep.branch, equals('main'));
      expect(dep.gitRef, equals('main'));
    });

    test('should parse git dependency with tag', () {
      const yaml = '''
git: "https://github.com/test/repo.git"
tag: "v1.0.0"
''';
      final node = loadYamlNode(yaml);
      
      final dep = ExternalDependency.parse('test-crate', node);
      
      expect(dep.tag, equals('v1.0.0'));
      expect(dep.gitRef, equals('v1.0.0'));
    });

    test('should parse single feature as string', () {
      const yaml = '''
git: "https://github.com/test/repo.git"
features: "single-feature"
''';
      final node = loadYamlNode(yaml);
      
      final dep = ExternalDependency.parse('test-crate', node);
      
      expect(dep.features, equals(['single-feature']));
    });

    test('should throw error for both version and git', () {
      const yaml = '''
version: "1.0.0"
git: "https://github.com/test/repo.git"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => ExternalDependency.parse('test-crate', node),
        throwsA(isA<ConfigException>()),
      );
    });

    test('should throw error for neither version nor git', () {
      const yaml = '''
features: ["feature1"]
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => ExternalDependency.parse('test-crate', node),
        throwsA(isA<ConfigException>()),
      );
    });

    test('should throw error for multiple git refs', () {
      const yaml = '''
git: "https://github.com/test/repo.git"
rev: "abc123"
branch: "main"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => ExternalDependency.parse('test-crate', node),
        throwsA(isA<ConfigException>()),
      );
    });

    test('should throw error for unknown property', () {
      const yaml = '''
git: "https://github.com/test/repo.git"
unknown_field: "value"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => ExternalDependency.parse('test-crate', node),
        throwsA(isA<ConfigException>()),
      );
    });
  });
}