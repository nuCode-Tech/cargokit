import 'package:build_tool/src/external_config.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('ExternalConfig integration', () {
    test('should parse full external config with all sections', () {
      const yaml = '''
dependencies:
  ltbtl-ffi:
    git: "https://github.com/test/ltbtl-ffi.git"
    rev: "abc123"
    features: ["bdk", "bark"]
  serde:
    version: "1.0"
    features: ["derive"]

targets:
  android: true
  ios:
    enabled: true
    architectures: ["arm64", "x86_64"]
  macos: false

build:
  toolchain: "nightly"
  extra_flags: ["-Z", "build-std"]
''';
      
      final yamlNode = loadYamlNode(yaml);
      final config = ExternalConfig.parse(yamlNode);
      
      // Check dependencies
      expect(config.dependencies, hasLength(2));
      
      final ltbtl = config.dependencies['ltbtl-ffi']!;
      expect(ltbtl.git, equals('https://github.com/test/ltbtl-ffi.git'));
      expect(ltbtl.rev, equals('abc123'));
      expect(ltbtl.features, equals(['bdk', 'bark']));
      
      final serde = config.dependencies['serde']!;
      expect(serde.version, equals('1.0'));
      expect(serde.features, equals(['derive']));
      
      // Check targets
      expect(config.targets['android']!.enabled, isTrue);
      expect(config.targets['ios']!.enabled, isTrue);
      expect(config.targets['ios']!.architectures, equals(['arm64', 'x86_64']));
      expect(config.targets['macos']!.enabled, isFalse);
      
      // Check build config
      expect(config.build!.toolchain, equals('nightly'));
      expect(config.build!.extraFlags, equals(['-Z', 'build-std']));
    });

    test('should parse minimal external config', () {
      const yaml = '''
dependencies:
  test-crate: "1.0.0"
''';
      
      final yamlNode = loadYamlNode(yaml);
      final config = ExternalConfig.parse(yamlNode);
      
      expect(config.dependencies, hasLength(1));
      final dep = config.dependencies['test-crate']!;
      expect(dep.version, equals('1.0.0'));
      expect(dep.git, isNull);
      expect(dep.features, isEmpty);
      
      expect(config.targets, isEmpty);
      expect(config.build, isNull);
    });

    test('should throw error for invalid YAML', () {
      const yaml = '''
dependencies:
  test-crate: [invalid yaml structure
''';
      
      expect(() => loadYamlNode(yaml), throwsException);
    });

    test('should throw error for missing dependencies', () {
      const yaml = '''
targets:
  android: true
''';
      
      final yamlNode = loadYamlNode(yaml);
      expect(
        () => ExternalConfig.parse(yamlNode),
        throwsA(isA<ConfigException>()),
      );
    });
  });
}