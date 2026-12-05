-- Palette offered to Neovim, read by NvCfg's lua/extraConfig.lua.
--
-- Every value is a straight substitution of a Material 3 role, so the file
-- contains no logic. Only `surface` is consumed today: NvCfg hands it to
-- base46's theme_set_bg, which re-derives black, black2 and the one_bg ramp
-- from it, so the editor's panels match the shell's while the bundled theme
-- keeps its syntax colours. The remaining roles are here for a future step that
-- replaces the whole palette; nothing reads them yet.
return {
  surface = "{{colors.surface.default.hex}}",
  surface_container = "{{colors.surface_container.default.hex}}",
  surface_container_high = "{{colors.surface_container_high.default.hex}}",
  surface_container_lowest = "{{colors.surface_container_lowest.default.hex}}",
  on_surface = "{{colors.on_surface.default.hex}}",
  on_surface_variant = "{{colors.on_surface_variant.default.hex}}",
  outline = "{{colors.outline.default.hex}}",
  primary = "{{colors.primary.default.hex}}",
  secondary = "{{colors.secondary.default.hex}}",
  tertiary = "{{colors.tertiary.default.hex}}",
  error = "{{colors.error.default.hex}}",
}
