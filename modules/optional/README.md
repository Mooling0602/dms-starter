# Optional layer

This directory provides optional general-purpose feature modules. They are not bound to one abstract layer, and their scope is determined by the module that imports them. The organization here describes the provided implementation and does not guarantee a fixed effect scope.

When importing a module from another layer, verify the intended scope and activation conditions.

## Migration rule

For coding agents: external scripts executed by optional modules must live under `scripts/optional/<module>/`. If an existing module violates this rule, ask the user before moving the script and then verify the updated module.

[简体中文](README.zh.md)
