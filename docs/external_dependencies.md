# External Dependencies System

Cargokit now supports an external dependencies system that allows you to specify external Rust crates in a `config.yml` file. This system automatically fetches, validates, and integrates external dependencies into your Flutter project build.

## Overview

The external dependencies system works by:

1. **Reading** a `config.yml` file from your project's manifest directory
2. **Fetching** external dependencies from git repositories or cargo registry
3. **Validating** that dependencies are compatible with Flutter Rust Bridge
4. **Generating** a unified Rust project with all dependencies
5. **Building** the generated project using the standard Cargokit pipeline

## Configuration File Format

The configuration file (`config.yml`) should be placed in the same directory as your `Cargo.toml` file. Here's the structure:

```yaml
dependencies:
  dependency-name:
    git: "https://github.com/owner/repo.git"
    rev: "commit-hash-or-tag"  # Optional: can use 'branch' or 'tag' instead
    features: ["feature1", "feature2"]  # Optional

targets:
  android:
    enabled: true
    architectures: ["arm64-v8a", "armeabi-v7a"]
  ios:
    enabled: true
  # ... other targets

build:  # Optional
  toolchain: "stable"
  extra_flags: ["--verbose"]
```

## Dependency Specification

### Git Dependencies

```yaml
dependencies:
  ltbtl-ffi:
    git: "https://github.com/your-org/ltbtl-ffi.git"
    rev: "v1.0.0"  # Specific commit, tag, or branch
    features: ["bdk-feature", "bark-feature"]
```

You can use one of:
- `rev: "commit-hash"` - Specific commit
- `branch: "branch-name"` - Latest commit of a branch  
- `tag: "tag-name"` - Specific tag

### Version Dependencies (Future)

Version-based dependencies from the Cargo registry are planned but not yet implemented:

```yaml
dependencies:
  some-crate:
    version: "1.0.0"
    features: ["feature1"]
```

## Flutter Rust Bridge Compatibility

All external dependencies **must** have one of the following in their `Cargo.toml`:

- `flutter_rust_bridge` dependency
- `frb_expose` dependency

The system automatically validates this requirement and will reject incompatible dependencies.

## Target Configuration

You can specify which platforms to build for and their architectures:

```yaml
targets:
  android:
    enabled: true
    architectures: 
      - arm64-v8a     # 64-bit ARM
      - armeabi-v7a   # 32-bit ARM  
      - x86_64        # 64-bit Intel
  
  ios:
    enabled: true
    architectures:
      - arm64   # Physical devices
      - x86_64  # Simulator
```

## Build Configuration

Global build settings can be specified:

```yaml
build:
  toolchain: "stable"  # stable, beta, or nightly
  extra_flags:
    - "--verbose"
    - "--features"
    - "extra-feature"
```

## Generated Project Structure

The system generates a temporary Rust project with:

```
generated_project/
├── Cargo.toml          # Generated manifest with all dependencies
├── src/
│   └── lib.rs         # Generated library that re-exports dependencies
├── build.rs           # Flutter Rust Bridge build script
└── external_deps/     # Cached external dependencies
    ├── ltbtl-ffi/
    └── other-dep/
```

## Error Handling

The system provides clear error messages for common issues:

- **Missing frb_expose**: Dependencies without Flutter Rust Bridge support are rejected
- **Invalid git references**: Invalid commits, branches, or tags are reported
- **Configuration errors**: YAML syntax and structure errors are highlighted
- **Git errors**: Network and repository access issues are reported

## Caching

External dependencies are cached in the build temporary directory to avoid repeated fetches:

- Git repositories are cloned once and updated as needed
- The system checks for changes in git references and updates accordingly
- Build artifacts are cached using Cargokit's standard caching mechanisms

## Integration with Existing Cargokit Features

The external dependencies system is fully compatible with:

- **Precompiled binaries**: Works with the existing binary caching system
- **Workspace selective builds**: Can be combined with workspace selection
- **Multiple targets**: Supports all Cargokit target platforms
- **Build configurations**: Respects debug/release build modes

## Example Usage

1. Create a `config.yml` file in your Rust project directory:

```yaml
dependencies:
  ltbtl-ffi:
    git: "https://github.com/your-org/ltbtl-ffi.git"
    rev: "v0.2.1"
    features: ["bdk-feature", "bark-feature"]

targets:
  android:
    enabled: true
    architectures: ["arm64-v8a", "armeabi-v7a"]
  ios:
    enabled: true
```

2. Build your Flutter project normally:

```bash
flutter build android
# or
flutter build ios
```

The external dependencies will be automatically resolved and integrated into the build process.

## Troubleshooting

### Common Issues

1. **"Dependency does not have frb_expose"**
   - The external dependency is not compatible with Flutter Rust Bridge
   - Ensure the dependency includes `flutter_rust_bridge` or `frb_expose` in its `Cargo.toml`

2. **"Failed to clone repository"**
   - Check network connectivity
   - Verify the git URL is correct and accessible
   - Ensure you have proper authentication for private repositories

3. **"Invalid git reference"**
   - Verify the commit hash, branch name, or tag exists
   - Check that the reference is spelled correctly

4. **"Config parsing error"**
   - Validate YAML syntax using an online YAML validator
   - Check for proper indentation and structure

### Debug Mode

Enable verbose logging to see detailed information about the dependency resolution process:

```bash
export CARGOKIT_VERBOSE=1
flutter build android
```

This will show:
- Dependency fetching progress
- Validation steps
- Generated project structure
- Build command details