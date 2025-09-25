# Workspace Selective Crates

This feature allows you to build only specific crates from a Rust workspace instead of building all crates. This is particularly useful for SDK scenarios where users might only need specific functionality.

## Configuration

Create a `cargokit_workspace.yaml` file in your Flutter app's root directory alongside `pubspec.yaml`:

```yaml
# cargokit_workspace.yaml
workspace:
  # Path to the workspace root (relative to this file)
  path: "../rust/ltbl_sdk"
  
  # Crates to include in the build
  # These will be automatically resolved with their dependencies
  include:
    - bdk
    # shared crate will be automatically included as dependency
    
  # Optional: Explicitly exclude crates (useful if you want most crates but not some)
  # exclude:
  #   - unused_crate
  
  # Optional: Always include these crates regardless of dependencies
  # This is useful for crates that provide shared functionality
  auto_include:
    - shared  # This crate will always be included
    
  # Optional: Dependency resolution strategy
  dependency_resolution:
    # How to handle workspace dependencies
    # "auto" - automatically include all workspace dependencies (default)
    # "explicit" - only include explicitly listed crates
    strategy: auto
    
    # Whether to include dev-dependencies when resolving
    include_dev_dependencies: false
```

## Example Scenarios

### Scenario 1: Minimal Build (only BDK)
```yaml
workspace:
  path: "../rust/ltbl_sdk"
  include:
    - bdk
  auto_include:
    - shared
```

### Scenario 2: Multiple Features
```yaml
workspace:
  path: "../rust/ltbl_sdk"
  include:
    - bdk
    - ldk_node
  auto_include:
    - shared
```

### Scenario 3: Everything Except Some
```yaml
workspace:
  path: "../rust/ltbl_sdk"
  exclude:
    - experimental_feature
    - deprecated_crate
  auto_include:
    - shared
```

## How It Works

1. CargoKit reads the `cargokit_workspace.yaml` configuration
2. Parses the workspace `Cargo.toml` to understand crate dependencies
3. Resolves which crates to include based on the configuration
4. Generates a temporary workspace with only the selected crates
5. Builds the filtered workspace

## Integration with Flutter Rust Bridge

The selective crate building works seamlessly with flutter_rust_bridge:

1. Only the selected crates' bindings are generated
2. The shared crate bindings are always available since it's auto-included
3. Unused crates don't contribute to the final binary size