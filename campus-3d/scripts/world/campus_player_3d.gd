extends CharacterBody3D
## Shared runtime player node for the Blender campus preview.
## input_locked mirrors the legacy 2D player contract so interaction tests and
## panels can inspect one consistent lock state across both map renderers.
var input_locked: bool = false
