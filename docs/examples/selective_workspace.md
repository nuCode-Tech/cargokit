# Example: Selective Workspace Configuration

This directory contains examples for using CargoKit's workspace selective building feature.

## Example Workspace Structure

```
my_flutter_app/
├── pubspec.yaml
├── cargokit_workspace.yaml     # Workspace configuration
└── rust/
    └── ltbl_sdk/              # Rust workspace
        ├── Cargo.toml         # Workspace manifest
        ├── bdk/
        │   └── Cargo.toml
        ├── ldk_node/
        │   └── Cargo.toml
        ├── bark/
        │   └── Cargo.toml
        └── shared/
            └── Cargo.toml
```

## Example 1: Minimal Configuration (BDK only)

**cargokit_workspace.yaml**
```yaml
workspace:
  path: "rust/ltbl_sdk"
  include:
    - bdk
  auto_include:
    - shared
```

This configuration will:
- Include the `bdk` crate
- Automatically include the `shared` crate
- Automatically resolve any workspace dependencies of `bdk`

## Example 2: Multiple Features

**cargokit_workspace.yaml**
```yaml
workspace:
  path: "rust/ltbl_sdk"
  include:
    - bdk
    - ldk_node
  auto_include:
    - shared
  dependency_resolution:
    strategy: auto
    include_dev_dependencies: false
```

This configuration will:
- Include both `bdk` and `ldk_node` crates
- Automatically include the `shared` crate
- Resolve all workspace dependencies automatically
- Exclude dev-dependencies from resolution

## Example 3: Explicit Dependency Control

**cargokit_workspace.yaml**
```yaml
workspace:
  path: "rust/ltbl_sdk"
  include:
    - bdk
    - some_specific_utility_crate
  auto_include:
    - shared
  dependency_resolution:
    strategy: explicit
    include_dev_dependencies: false
```

This configuration will:
- Only include explicitly listed crates
- Not automatically resolve workspace dependencies
- Still auto-include the `shared` crate

## Example 4: Exclude Pattern

**cargokit_workspace.yaml**
```yaml
workspace:
  path: "rust/ltbl_sdk"
  exclude:
    - experimental_feature
    - deprecated_api
  auto_include:
    - shared
```

This configuration will:
- Include all workspace members except the excluded ones
- Automatically include the `shared` crate even if not used by others

## Workspace Cargo.toml Example

**rust/ltbl_sdk/Cargo.toml**
```toml
[workspace]
members = [
    "bdk",
    "ldk_node", 
    "bark",
    "shared",
    "experimental_feature",
    "deprecated_api"
]
resolver = "2"

[workspace.dependencies]
# Shared dependencies across workspace
bitcoin = "0.30"
secp256k1 = "0.27"
```

## Individual Crate Example

**rust/ltbl_sdk/bdk/Cargo.toml**
```toml
[package]
name = "bdk"
version = "0.1.0"
edition = "2021"

[lib]
crate-type = ["cdylib", "staticlib"]

[dependencies]
shared = { path = "../shared" }
bitcoin.workspace = true
secp256k1.workspace = true

[dev-dependencies]
tokio = { version = "1.0", features = ["full"] }
```

## Flutter Integration

The selective workspace building integrates seamlessly with flutter_rust_bridge:

1. Only the selected crates will have their bindings generated
2. The build process will only compile the selected crates
3. The resulting binary will only include the selected functionality
4. The `shared` crate will always be available for common types

## Troubleshooting

### Build Errors

If you encounter build errors:

1. Check that all crate names in the configuration exist in the workspace
2. Verify workspace dependencies are correctly specified 
3. Ensure the workspace path is correct relative to your Flutter app
4. Check CargoKit logs for detailed error messages

### Performance

- Selective building can significantly reduce build times for large workspaces
- Binary size will be smaller as unused crates are excluded
- Consider using `strategy: explicit` for maximum control over dependencies

### Debugging

Enable verbose logging in your `cargokit_options.yaml`:

```yaml
verbose_logging: true
```

This will show detailed information about which crates are being included and why.