shader_type canvas_item;
render_mode unshaded;
#include "res://fx/Distance.gdshaderinc"
// As a small preview gets smaller than the field, the coarsest mip can
// spread even single alpha units several pixels. Limit the footprint to
// the field filter. Geometry, sparkle amount and motion are unchanged.
uniform float limit_lod = -1.0;
varying vec4 page_tint;
void vertex(){
    page_tint=COLOR;
}
void fragment(){
    if(limit_lod>=0.0){
        COLOR=textureLod(TEXTURE,UV,limit_lod)*page_tint;
    }
    COLOR=distance_ink(COLOR);
}
