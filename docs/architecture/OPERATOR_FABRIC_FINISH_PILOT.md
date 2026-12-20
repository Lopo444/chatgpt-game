# Detailed operator fabric review

Optional `--operator-fabric-finish` uses two material finishes for the
existing detailed operator: softer highlights on cloth and a harder,
slightly brighter response on the helmet. Each recognized imported
material reuses its maps, texture filtering mode, transparency, mesh,
rig, and animation. Other surfaces and fallback models retain stock
handling. There are no new textures, shaders, or material passes; one
shared duplicate is cached per recognized source. No private art leaves
the workstation.

The isolated Windows A/B review uses the same map, model, weather, and
camera poses for stock and pilot. Tab switches from close-up to an
overhead angle. Dry verification checked 20 real detailed operators and
both materials, exact texture reuse, shared overrides, and stock isolation.
A visible review is still required for the look and a GPU test is still
required for a performance claim.