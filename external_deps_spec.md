# Cargokit External Dependencies System

This system extends Cargokit to support external Rust dependencies that can be specified in a `config.yml` file and automatically integrated into your Flutter project build.

## 🚀 Features

- **Git Dependencies**: Fetch Rust crates from any git repository
- **Flutter Rust Bridge Validation**: Automatically validates compatibility with Flutter Rust Bridge
- **Feature Configuration**: Specify which features to enable for each dependency
- **Multi-Platform Support**: Works with all Cargokit-supported platforms (Android, iOS, Linux, Windows, macOS)
- **Caching**: Intelligent caching of dependencies to speed up subsequent builds
- **Error Handling**: Clear error messages for common configuration issues

## 📋 Prerequisites

- Git must be available in your PATH (for git dependencies)
- All external dependencies must include `flutter_rust_bridge` or `frb_expose` in their `Cargo.toml`

## 🛠️ Configuration

Create a `config.yml` file in the same directory as your `Cargo.toml`:

```yaml
dependencies:
  ltbtl-ffi:
    git: "https://github.com/your-org/ltbtl-ffi.git"
    rev: "v1.0.0"  # Can use 'branch' or 'tag' instead
    features: ["bdk-feature", "bark-feature"]

  wallet-core:
    git: "https://github.com/another-org/wallet-core.git"  
    branch: "main"
    features: ["wallet-api"]

targets:
  android:
    enabled: true
    architectures: ["arm64-v8a", "armeabi-v7a", "x86_64"]
  ios:
    enabled: true
    architectures: ["arm64", "x86_64"]
  linux:
    enabled: false

build:
  toolchain: "stable"
  extra_flags: ["--verbose"]
```

## 📖 Configuration Reference

### Dependencies Section

Each dependency can be specified with:

#### Git Dependencies
```yaml
dependency-name:
  git: "https://github.com/owner/repo.git"
  rev: "commit-hash"     # Specific commit hash
  # OR
  branch: "branch-name"  # Latest commit of branch  
  # OR  
  tag: "tag-name"        # Specific tag
  features: ["feature1", "feature2"]  # Optional
```

#### Version Dependencies (Future)
```yaml
dependency-name:
  version: "1.0.0"  # Not yet implemented
  features: ["feature1"]
```

### Targets Section

Configure which platforms to build for:

```yaml
targets:
  android:
    enabled: true
    architectures: 
      - arm64-v8a     # 64-bit ARM
      - armeabi-v7a   # 32-bit ARM
      - x86_64        # 64-bit Intel (emulator)
  
  ios:
    enabled: true
    architectures:
      - arm64   # Physical devices
      - x86_64  # Simulator
  
  linux:
    enabled: false    # Can be true/false or detailed config
  
  windows:
    enabled: false
  
  macos: 
    enabled: false
```

### Build Section (Optional)

Global build configuration:

```yaml
build:
  toolchain: "stable"  # "stable", "beta", or "nightly"
  extra_flags:
    - "--verbose"
    - "--features"
    - "global-feature"
```

## 🏗️ How It Works

1. **Detection**: Cargokit automatically detects `config.yml` in your manifest directory
2. **Resolution**: Downloads/clones external dependencies to a temporary directory
3. **Validation**: Checks each dependency for Flutter Rust Bridge compatibility
4. **Generation**: Creates a unified Rust project with all dependencies
5. **Building**: Uses standard Cargokit pipeline to build the generated project

## 📁 Generated Structure

The system creates a temporary project structure:

```
<build_temp>/generated_project/
├── Cargo.toml          # Generated manifest with all dependencies
├── src/
│   └── lib.rs         # Re-exports all dependencies
├── build.rs           # Flutter Rust Bridge build script
└── external_deps/     # Cached dependencies
    ├── ltbtl-ffi/     # Cloned git repository
    └── wallet-core/   # Another dependency
```

## 🚨 Error Handling

Common errors and solutions:

### "Dependency does not have frb_expose"
**Cause**: The dependency is not compatible with Flutter Rust Bridge  
**Solution**: Ensure the dependency's `Cargo.toml` includes `flutter_rust_bridge` or `frb_expose`

### "Failed to clone repository"
**Cause**: Network issues or invalid git URL  
**Solution**: Check network connectivity and verify the git URL is correct

### "Invalid git reference"
**Cause**: Specified commit/branch/tag doesn't exist  
**Solution**: Verify the reference exists in the repository

### "Config parsing error"
**Cause**: Invalid YAML syntax  
**Solution**: Validate YAML syntax and check indentation

## 🔧 Debugging

Enable verbose logging:

```bash
export CARGOKIT_VERBOSE=1
flutter build android
```

This shows:
- Dependency resolution progress
- Validation steps
- Generated project details
- Build command information

## 📚 Examples

### Basic Bitcoin/Lightning Setup

```yaml
dependencies:
  ltbtl-ffi:
    git: "https://github.com/your-org/ltbtl-ffi.git"
    tag: "v0.2.1"
    features: ["bdk-feature", "ldk-feature"]

targets:
  android:
    enabled: true
    architectures: ["arm64-v8a", "armeabi-v7a"]
  ios: 
    enabled: true

build:
  toolchain: "stable"
```

### Multi-Library Setup

```yaml
dependencies:
  core-wallet:
    git: "https://github.com/wallet/core.git"
    branch: "stable"
    features: ["secure-storage", "backup"]
    
  lightning-node:
    git: "https://github.com/lightning/node.git"
    rev: "abc123def"
    features: ["payments", "routing"]
    
  bitcoin-utils:
    git: "https://github.com/bitcoin/utils.git"
    tag: "v2.1.0"

targets:
  android:
    enabled: true
  ios:
    enabled: true
  linux:
    enabled: true
  windows:
    enabled: true
```

## 🔄 Integration with Existing Features

This system works seamlessly with:

- ✅ **Precompiled binaries**: Full compatibility with binary caching
- ✅ **Workspace selective builds**: Can combine with workspace selection
- ✅ **Multiple platforms**: All Cargokit targets supported
- ✅ **Build configurations**: Respects debug/release modes
- ✅ **Custom cargo flags**: Works with existing cargo customizations

## 🧪 Testing

To test your configuration without a full build:

1. Create your `config.yml`
2. Run with verbose logging: `CARGOKIT_VERBOSE=1 flutter build <platform>`
3. Check the logs for dependency resolution success

## 🤝 Contributing

When contributing external dependencies:

1. Ensure your crate includes `flutter_rust_bridge` or `frb_expose`
2. Use semantic versioning for tags
3. Document your crate's available features
4. Test with multiple platforms

## ⚡ Performance Tips

- Use specific tags/commits instead of branches for reproducible builds
- Enable only required features to reduce compile time
- Use precompiled binaries when available for faster development builds

## 🔗 Related Documentation

- [Cargokit Architecture](architecture.md)
- [Selective Workspace Configuration](workspace_selective_crates.md)
- [Precompiled Binaries](precompiled_binaries.md)
- [Flutter Rust Bridge Documentation](https://cjycode.com/flutter_rust_bridge/)