# Watershed: coherent road and riverbank materials

Watershed is a presentation-only change on the Rally baseline. Dirt tracks and shoulders no longer borrow asphalt's lighting relief, and wet shoulders use the same continuous boundary as the road blend. Paving and shoulder texture repeat rates stay unchanged. The forest boundary no longer shifts the asphalt texture phase. Shallow-water color now uses the existing bank-distance atlas, so reducing ripple detail cannot switch the same bank into deep-water coloring. Flow animation budgets and deep/dry controls are unchanged.

Verification uses normal generated battles with local temperate and urban road witnesses, and the installed native Bavaria and Ukraine extracts for bank witnesses. The optional extracts are ignored local inputs, not included here. The road balance/performance pair and the water balance/performance pair sample real map data and evaluate the shader inputs. These are not framebuffer comparisons or GPU performance measurements.

The four-region parity probe prints comparable signatures of terrain vertices, district raster, road and water lines, crop selection, sample routes and the terrain save snapshot. Compare its output on Rally and Watershed using the same engine version and inputs. No navigation, physical terrain, material slots, asset binaries, saved data schema, or map generator changes are included.
