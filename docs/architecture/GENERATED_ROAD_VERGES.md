# Generated road verges

Regional terrain used to paint the asphalt normal map up to the entire
visible road mask, even across dirt tracks and grass shoulders where asphalt
color weight was zero. The road-edge outline and terrain detail faded at
different edges, and the same asphalt texture could shift in forested ground
because its UV origin included the local forest signal.

The rendered ground uses one disturbed verge coverage to coordinate the
road edge, the existing terrain-detail fade and wet shoulder band. Fine
coverage grain fades with projected footprint. Asphalt normal and AO use
the actual paved weight and are not sampled on pure dirt or unpaved verges.
Both asphalt and shoulder retain their existing metres-per-repeat, with
asphalt's origin fixed in world space. No new textures or samples; pavement
detail is skipped earlier where mathematically invisible. Performance still
does not sample the asphalt normal map. Rendering parity with the former
shader is available by setting the terrain material's coherent_verge
parameter to false.

The road/crop/grass/shore routing raster, placement, physical geometry and
saved generation are unchanged. The headless generated_road_verge_test uses
normal temperate and urban Quick region layouts with paved cores, lane
shoulders, and nonroad controls. It enumerates genuine generated atlas pixels
and checks the CPU-equivalent relief weights plus terrain/route/save parity.
This is not a rendered image or GPU-time benchmark.
