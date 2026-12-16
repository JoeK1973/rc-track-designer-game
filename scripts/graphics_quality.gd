## Options → Graphics: how much the picture costs the graphics card. "high" is
## how the sim always looked; the others trade shadows, contact shading (SSAO)
## and distant detail against speed. Also upscaling (monitor only) and foveated
## rendering (VR only).
extends RefCounted

const LEVELS := ["low", "medium", "high", "ultra"]

## shadow: shadow map size in pixels; splits: how many maps share it (near to
## far); soft: shadow edge filter (RenderingServer.ShadowQuality); ssao: its
## quality (RenderingServer.EnvironmentSSAOQuality), -1 off; lod: pixels a
## simplified mesh may be out by; contact: small shadows right where things
## touch (on the monitor only: hard to see from the rostrum, so ultra only).
const DETAIL := {
	"low": {"shadow": 2048, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "ssao": -1, "lod": 3.0, "glow": false, "contact": false},
	"medium": {"shadow": 4096, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "ssao": RenderingServer.ENV_SSAO_QUALITY_LOW, "lod": 2.0, "glow": true, "contact": false},
	"high": {"shadow": 8192, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"soft": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "ssao": RenderingServer.ENV_SSAO_QUALITY_MEDIUM, "lod": 1.0, "glow": true, "contact": false},
	"ultra": {"shadow": 8192, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"soft": RenderingServer.SHADOW_QUALITY_SOFT_ULTRA, "ssao": RenderingServer.ENV_SSAO_QUALITY_HIGH, "lod": 0.5, "glow": true, "contact": true},
}

## Upscaling: the share of the window's width and height that's drawn, before
## AMD's FSR 1 fills in the rest.
const UPSCALING := {"off": 1.0, "quality": 0.77, "balanced": 0.67, "performance": 0.5}

## Foveated rendering: [radius kept at full detail (% of the picture), how fast
## it falls off outside that].
const FOVEATION := {"off": [], "low": [30.0, 1.0], "high": [15.0, 2.0]}


## For someone who hasn't chosen yet: easier on graphics built into the processor.
static func defaults() -> Dictionary:
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return {"quality": "medium", "upscaling": "quality"}
	return {"quality": "high", "upscaling": "off"}


static func apply_detail(level: String, in_vr: bool, env: Environment, sun: DirectionalLight3D, views: Array) -> void:
	var d: Dictionary = DETAIL[level]
	RenderingServer.directional_shadow_atlas_set_size(d.shadow, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(d.soft)
	sun.directional_shadow_mode = d.splits
	sun.shadow_contact_shadows_allow = d.contact and not in_vr
	env.glow_enabled = d.glow
	# The headset draws everything twice, at a higher resolution: one step
	# lighter there, with less smoothing.
	var ssao: int = d.ssao
	if in_vr and ssao >= 0:
		ssao -= 1
	env.ssao_enabled = ssao >= 0
	if ssao >= 0:
		RenderingServer.environment_set_ssao_quality(ssao, in_vr or level != "ultra", 0.5, 1 if in_vr else 2, 50.0, 300.0)
	for v: Viewport in views:
		v.mesh_lod_threshold = d.lod


## Never in VR: the headset has its own resolution setting.
static func apply_upscaling(mode: String, in_vr: bool, views: Array) -> void:
	var scale: float = 1.0 if in_vr else UPSCALING[mode]
	for v: Viewport in views:
		v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		v.scaling_3d_scale = scale


## Less shading work towards the edges of the view, where the lens blurs
## anyway. Graphics cards that can't do it draw everything in full.
static func apply_foveation(mode: String, in_vr: bool, view: Viewport, xr: XRInterface) -> void:
	var f: Array = FOVEATION[mode]
	if in_vr and not f.is_empty() and xr != null and "vrs_strength" in xr:
		xr.set("vrs_min_radius", f[0])
		xr.set("vrs_strength", f[1])
		view.vrs_mode = Viewport.VRS_XR
	else:
		view.vrs_mode = Viewport.VRS_DISABLED
