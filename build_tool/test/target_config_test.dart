import 'package:build_tool/src/external_config.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('TargetConfig parsing', () {
    test('should parse simple boolean target', () {
      const yaml = 'true';
      final node = loadYamlNode(yaml);
      
      final target = TargetConfig.parse(node);
      
      expect(target.enabled, isTrue);
      expect(target.architectures, isEmpty);
    });

    test('should parse false boolean target', () {
      const yaml = 'false';
      final node = loadYamlNode(yaml);
      
      final target = TargetConfig.parse(node);
      
      expect(target.enabled, isFalse);
      expect(target.architectures, isEmpty);
    });

    test('should parse detailed target config', () {
      const yaml = '''
enabled: true
architectures: ["arm64-v8a", "armeabi-v7a", "x86_64"]
''';
      final node = loadYamlNode(yaml);
      
      final target = TargetConfig.parse(node);
      
      expect(target.enabled, isTrue);
      expect(target.architectures, equals(['arm64-v8a', 'armeabi-v7a', 'x86_64']));
    });

    test('should parse disabled target with architectures', () {
      const yaml = '''
enabled: false
architectures: ["arm64"]
''';
      final node = loadYamlNode(yaml);
      
      final target = TargetConfig.parse(node);
      
      expect(target.enabled, isFalse);
      expect(target.architectures, equals(['arm64']));
    });

    test('should default to enabled true', () {
      const yaml = '''
architectures: ["arm64"]
''';
      final node = loadYamlNode(yaml);
      
      final target = TargetConfig.parse(node);
      
      expect(target.enabled, isTrue);
      expect(target.architectures, equals(['arm64']));
    });

    test('should throw error for invalid enabled value', () {
      const yaml = '''
enabled: "not a boolean"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => TargetConfig.parse(node),
        throwsA(isA<ConfigException>()),
      );
    });

    test('should throw error for invalid architectures type', () {
      const yaml = '''
enabled: true
architectures: "not a list"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => TargetConfig.parse(node),
        throwsA(isA<ConfigException>()),
      );
    });

    test('should throw error for unknown property', () {
      const yaml = '''
enabled: true
unknown_field: "value"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => TargetConfig.parse(node),
        throwsA(isA<ConfigException>()),
      );
    });
  });
}