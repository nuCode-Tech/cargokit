import 'package:build_tool/src/external_config.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('BuildConfig parsing', () {
    test('should parse build config with toolchain and flags', () {
      const yaml = '''
toolchain: "nightly"
extra_flags: ["-Z", "build-std", "--verbose"]
''';
      final node = loadYamlNode(yaml);
      
      final build = BuildConfig.parse(node);
      
      expect(build.toolchain, equals('nightly'));
      expect(build.extraFlags, equals(['-Z', 'build-std', '--verbose']));
    });

    test('should parse build config with only toolchain', () {
      const yaml = '''
toolchain: "stable"
''';
      final node = loadYamlNode(yaml);
      
      final build = BuildConfig.parse(node);
      
      expect(build.toolchain, equals('stable'));
      expect(build.extraFlags, isEmpty);
    });

    test('should parse build config with only flags', () {
      const yaml = '''
extra_flags: ["--release"]
''';
      final node = loadYamlNode(yaml);
      
      final build = BuildConfig.parse(node);
      
      expect(build.toolchain, isNull);
      expect(build.extraFlags, equals(['--release']));
    });

    test('should parse empty build config', () {
      const yaml = '{}';
      final node = loadYamlNode(yaml);
      
      final build = BuildConfig.parse(node);
      
      expect(build.toolchain, isNull);
      expect(build.extraFlags, isEmpty);
    });

    test('should parse non-string toolchain as string', () {
      const yaml = '''
toolchain: 123
''';
      final node = loadYamlNode(yaml);
      
      final config = BuildConfig.parse(node);
      
      // The implementation actually converts numbers to strings
      expect(config.toolchain, equals('123'));
    });

    test('should throw error for invalid extra_flags type', () {
      const yaml = '''
extra_flags: "not a list"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => BuildConfig.parse(node),
        throwsA(isA<ConfigException>()),
      );
    });

    test('should parse non-string flags as strings', () {
      const yaml = '''
extra_flags: [123, "valid-flag"]
''';
      final node = loadYamlNode(yaml);
      
      final config = BuildConfig.parse(node);
      
      // The implementation actually converts numbers to strings
      expect(config.extraFlags, equals(['123', 'valid-flag']));
    });

    test('should throw error for unknown property', () {
      const yaml = '''
toolchain: "stable"
unknown_field: "value"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => BuildConfig.parse(node),
        throwsA(isA<ConfigException>()),
      );
    });
  });
}