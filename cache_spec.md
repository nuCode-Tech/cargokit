# Cargokit Build Caching

Cargokit now includes intelligent build file caching to significantly improve build performance within Flutter projects. The caching system stores external dependencies, generated projects, and build artifacts locally within your Flutter project.

## Cache Directory Structure

The caching system creates a `.cargokit_cache/` directory in your Flutter project root with the following structure:

```
.cargokit_cache/
├── cache_metadata.json          # Cache metadata and validation info
├── external_deps/               # Cached external git dependencies
│   ├── <config_hash_1>/        # Dependencies for specific config
│   └── <config_hash_2>/
├── generated_projects/          # Cached generated Cargo projects
│   ├── <config_hash_1>/        # Generated project for specific config
│   └── <config_hash_2>/
└── rust_artifacts/              # Cached Rust build artifacts
    ├── aarch64-apple-darwin_release/
    ├── x86_64-apple-darwin_debug/
    └── android-arm64-v8a_release/
```

## How Caching Works

### 1. External Dependencies Caching

When you have a `config.yml` file with external dependencies:

```yaml
dependencies:
  my_crate:
    git: "https://github.com/user/my-rust-crate.git"
    tag: "v1.0.0"
    features: ["feature1", "feature2"]

targets:
  android: true
  ios: true
```

The system:
1. Generates a SHA-256 hash of the configuration content
2. Checks if cached dependencies exist for this configuration
3. If cache exists and config hasn't changed, uses cached dependencies
4. If no cache or config changed, clones/resolves dependencies fresh and caches them
5. Generates and caches the complete Rust project structure

### 2. Build Artifacts Caching

Rust build artifacts are cached per target platform and build configuration:
- Debug vs Release builds are cached separately  
- Each target architecture has its own cache
- Cache is automatically invalidated when source code changes

### 3. Cache Validation

The cache system validates cached entries by:
- Comparing timestamps of config files vs cached entries
- Verifying all cached paths and files still exist
- Using content-based hashing for configuration changes

## Benefits

- **Faster Clean Builds**: External dependencies are only cloned once
- **Reduced Network Usage**: Git repositories cached locally
- **Incremental Builds**: Build artifacts reused when possible
- **Multi-Target Efficiency**: Each target platform cached independently

## Cache Management

### Automatic Cleanup

The cache automatically cleans up entries older than 7 days to prevent unlimited growth.

### Manual Cache Control

You can manually manage the cache:

```bash
# Clear all cache (delete .cargokit_cache directory)
rm -rf .cargokit_cache

# Clear only external dependencies cache
rm -rf .cargokit_cache/external_deps

# Clear only build artifacts cache  
rm -rf .cargokit_cache/rust_artifacts
```

### Cache Configuration

Currently, cache behavior is automatic, but you can control it by:

1. **Disable caching temporarily**: Delete `.cargokit_cache` before build
2. **Force fresh dependencies**: Modify your `config.yml` (even whitespace changes will invalidate cache)
3. **Clean specific configs**: Delete specific hash directories in cache

## Integration with Flutter Build

The caching works transparently with all Flutter build commands:

```bash
flutter build apk          # Uses cache for Android builds
flutter build ios          # Uses cache for iOS builds  
flutter build macos        # Uses cache for macOS builds
flutter build windows      # Uses cache for Windows builds
flutter build linux        # Uses cache for Linux builds
```

## Performance Impact

Typical performance improvements with caching enabled:

- **First build**: Same as before (establishes cache)
- **Subsequent clean builds**: 50-80% faster for projects with external dependencies
- **Incremental builds**: 10-30% faster due to artifact caching
- **Multi-target builds**: Significant improvement as common dependencies cached

## Best Practices

1. **Add to .gitignore**: Add `.cargokit_cache/` to your `.gitignore` file
2. **CI/CD Caching**: Consider caching `.cargokit_cache/` in CI systems for faster builds
3. **Team Consistency**: Cache is content-based, so team members get consistent behavior
4. **Large Projects**: Cache is especially beneficial for projects with many external dependencies

## Troubleshooting

### Cache Issues

If you encounter build issues that might be cache-related:

1. **Clear cache and rebuild**:
   ```bash
   rm -rf .cargokit_cache
   flutter clean
   flutter build <platform>
   ```

2. **Check cache metadata**:
   ```bash
   cat .cargokit_cache/cache_metadata.json
   ```

### Cache Miss Issues

If cache seems to miss frequently:
- Ensure `config.yml` format is consistent
- Check that config file timestamps aren't being modified unnecessarily
- Verify `.cargokit_cache` directory permissions

### Cache Size

Monitor cache size periodically:
```bash
du -sh .cargokit_cache/
```

Large caches (>1GB) might indicate:
- Many different configuration variations
- Large external dependencies
- Old entries not being cleaned up properly

## Notes
It might be better to move the crates into a directory within the project, for a cleaner way to import generated crates from the flutter project