import 'package:build_tool/src/external_config.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('FRB Projects', () {
    test('should parse simple crate specification', () {
      const yaml = 'ltbtl-ffi';
      final node = loadYamlNode(yaml);
      
      final project = FrbProject.parse('my-project', node);
      
      expect(project.name, equals('my-project'));
      expect(project.crate, equals('ltbtl-ffi'));
      expect(project.features, isEmpty);
    });

    test('should parse detailed crate specification with features', () {
      const yaml = '''
crate: ltbtl-ffi
features: ["bdk", "bark"]
''';
      final node = loadYamlNode(yaml);
      
      final project = FrbProject.parse('my-project', node);
      
      expect(project.name, equals('my-project'));
      expect(project.crate, equals('ltbtl-ffi'));
      expect(project.features, equals(['bdk', 'bark']));
    });

    test('should parse single feature as string', () {
      const yaml = '''
crate: ltbtl-ffi
features: "single-feature"
''';
      final node = loadYamlNode(yaml);
      
      final project = FrbProject.parse('my-project', node);
      
      expect(project.crate, equals('ltbtl-ffi'));
      expect(project.features, equals(['single-feature']));
    });

    test('should throw error for missing crate', () {
      const yaml = '''
features: ["feature1"]
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => FrbProject.parse('my-project', node),
        throwsA(isA<ConfigException>()),
      );
    });

    test('should throw error for unknown property', () {
      const yaml = '''
crate: ltbtl-ffi
unknown_field: "value"
''';
      final node = loadYamlNode(yaml);
      
      expect(
        () => FrbProject.parse('my-project', node),
        throwsA(isA<ConfigException>()),
      );
    });
  });

  group('ExternalConfig with FRB projects', () {
    test('should parse config with both dependencies and frb_projects', () {
      const yaml = '''
dependencies:
  serde:
    git: "https://github.com/serde-rs/serde.git"
    tag: "v1.0.190"
    features: ["derive"]

frb_projects:
  ltbtl-bindings:
    crate: ltbtl-ffi
    features: ["bdk", "bark"]
  simple-bindings: simple-crate

targets:
  android: true
''';
      
      final yamlNode = loadYamlNode(yaml);
      final config = ExternalConfig.parse(yamlNode);
      
      // Check dependencies
      expect(config.dependencies, hasLength(1));
      final serde = config.dependencies['serde']!;
      expect(serde.git, equals('https://github.com/serde-rs/serde.git'));
      expect(serde.features, equals(['derive']));
      
      // Check FRB projects
      expect(config.frbProjects, hasLength(2));
      
      final ltbtlBindings = config.frbProjects['ltbtl-bindings']!;
      expect(ltbtlBindings.crate, equals('ltbtl-ffi'));
      expect(ltbtlBindings.features, equals(['bdk', 'bark']));
      
      final simpleBindings = config.frbProjects['simple-bindings']!;
      expect(simpleBindings.crate, equals('simple-crate'));
      expect(simpleBindings.features, isEmpty);
      
      // Check targets
      expect(config.targets['android']!.enabled, isTrue);
    });

    test('should parse config with only frb_projects', () {
      const yaml = '''
frb_projects:
  my-bindings: my-crate
''';
      
      final yamlNode = loadYamlNode(yaml);
      final config = ExternalConfig.parse(yamlNode);
      
      expect(config.dependencies, isEmpty);
      expect(config.frbProjects, hasLength(1));
      expect(config.frbProjects['my-bindings']!.crate, equals('my-crate'));
    });

    test('should throw error for config without dependencies or frb_projects', () {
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